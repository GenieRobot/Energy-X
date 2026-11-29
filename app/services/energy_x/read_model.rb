require_relative "scenario"
require_relative "tick"

module EnergyX
  # Builds the snapshot Hash (string keys, integers only) every component renders from.
  module ReadModel
    HISTORY_STEPS = 96
    FEED_ROWS = 8
    AUDIT_ROWS = 5
    EVENT_ROWS = 10
    YEAR_SAVED_WH = 239_175_375
    YEAR_SAVED_CENTS = 4_376_909
    YEAR_CO2_KG = 155_463
    NOW_KEYS = %w[gen_wh excess_wh charge_in_wh gain_wh lights_wh packs_wh export_wh support_wh unmet_wh price_eur_mwh].freeze
    HISTORY_KEYS = %w[gen_wh excess_wh charge_in_wh lights_wh packs_wh export_wh support_wh unmet_wh soc_pct price_eur_mwh].freeze
    API_KEYS = %w[mode route http_status status reference amount_cents latency_ms error].freeze
    OPEN_METEO_KEYS = %w[temperature_c cloud_pct irradiance_wm2 is_day observed_at].freeze
    PROVIDERS = [
      ["Bank of Cyprus", "custody payments", :boc],
      ["Jinius", "pack orders", :jinius],
      ["Nokia IOC", "streetlight reading", :nokia]
    ].freeze

    module_function

    def call
      Run.transaction(isolation: Run.connection.transaction_open? ? nil : :repeatable_read) do
        build(Run.find_by!(slug: "demo"), Scenario.load)
      end
    end

    def build(run, sc)
      state = run.state
      ticks = ::Tick.where(run_id: run.id).order(step: :desc).limit(HISTORY_STEPS).to_a.reverse
      last = ticks.last
      events = LedgerEvent.order(id: :desc).limit(EVENT_ROWS).to_a
      {
        "run" => run_section(run, state, last),
        "now" => now_section(last, run, sc),
        "pool" => pool_section(state, last),
        "today" => today_section(state),
        "history" => ticks.map { |t| history_row(t) },
        "curtailed_24h_wh" => ticks.sum { |t| t.excess_wh - t.charge_in_wh },
        "grid_limit_wh_per_step" => sc.grid_limit_wh_per_step,
        "projects" => { "live" => Project.where(status: "live").count, "funding" => Project.where(status: "funding").count },
        "project" => project_section(state),
        "eleni" => { "tokens" => state["eleni_tokens"].to_i, "ert_wh" => state["ert"], "ert_issued_wh" => state["ert_issued"] },
        "packs" => {
          "customers" => PackOrder.sum(:customers).to_i, "reserved_wh_month" => PackOrder.sum(:wh_month).to_i,
          "mine" => PackOrder.where(kind: "you").order(:id).map { |o| { "offer_id" => o.offer_id, "lot_ref" => o.lot_ref, "wh_month" => o.wh_month } }
        },
        "api" => (PROVIDERS.map(&:last) + [:open_meteo]).to_h { |key| [key.to_s, api_section(key.to_s)] },
        "blackout" => { "phase" => state.dig("blackout", "phase") || "none", "support_wh" => state["support_wh"] },
        "income" => income_section(state),
        "city" => city_section(state, last, sc),
        "audit" => AuditRecord.order(seq: :desc).limit(AUDIT_ROWS).map { |r| { "seq" => r.seq, "kind" => r.kind, "text" => r.text, "hash" => r[:hash] } },
        "events" => events.map { |e| { "clock" => Audit.clock(e.step), "kind" => e.kind, "text" => e.text } },
        "checks" => checks_section(state),
        "providers" => providers_section,
        "last_event" => events.first ? "#{Audit.clock(events.first.step)} · #{events.first.kind} · #{events.first.text}" : ""
      }
    end

    def run_section(run, state, last)
      {
        "step_index" => run.step_index, "day" => state["day"].to_i,
        "clock" => Audit.clock(run.step_index), "phase" => phase(state, last)
      }
    end

    def phase(state, last)
      return "grid fault" if state.dig("blackout", "phase") == "fault"
      return "idle" unless last
      return "grid support" if last.support_wh > 0
      return "charging" if last.gain_wh > 0
      return "discharging" if discharged(last) > 0

      last.excess_wh > 0 ? "full · curtailing" : "idle"
    end

    def discharged(last) = last.lights_wh + last.packs_wh + last.export_wh

    def pool_mode(last)
      return "IDLE" unless last
      return "GRID SUPPORT" if last.support_wh > 0
      return "CHARGING" if last.gain_wh > 0

      discharged(last) > 0 ? "DISCHARGING" : "IDLE"
    end

    def now_section(last, run, sc)
      return NOW_KEYS.to_h { |k| [k, 0] }.merge("price_eur_mwh" => sc.price_eur_mwh[run.step_index % 96]) unless last

      NOW_KEYS.to_h { |k| [k, last[k]] }
    end

    def pool_section(state, last)
      units = state["units"].to_i
      n = units * Tick::UNIT_WH
      stored = state["stored"].to_i
      {
        "units" => units, "capacity_wh" => n - n / 10, "power_w" => n / 2, "floor_wh" => n / 10,
        "stored_wh" => stored, "soc_pct" => n > 0 ? (n / 10 + stored) * 100 / n : 0,
        "mode" => pool_mode(last), "pv_label" => "plant 1 only"
      }
    end

    def today_section(state)
      {
        "charge_in_wh" => state["d_charge_in"], "curtailed_wh" => state["d_curtailed"], "unmet_wh" => state["d_unmet"],
        "lights_wh" => state["d_lights"], "packs_wh" => state["d_packs"], "grid_wh" => state["d_grid"],
        "delivered_wh" => state["d_delivered"]
      }
    end

    def history_row(tick)
      { "step" => tick.step }.merge(HISTORY_KEYS.to_h { |k| [k, tick[k]] })
    end

    def project_section(state)
      project = Project.find_by(id: state["focus_project_id"]) || Project.order(:id).last
      return empty_project unless project

      feed = project.contributions.order(id: :desc).limit(FEED_ROWS).map do |c|
        record = c.audit_seq && AuditRecord.find_by(seq: c.audit_seq)
        { "who" => c.who, "kind" => c.kind, "amount_cents" => c.amount_cents, "audit_seq" => c.audit_seq,
          "hash8" => record ? record[:hash][0, 8] : nil }
      end
      {
        "slug" => project.slug, "code" => project.code, "name" => project.name, "category" => project.category,
        "site" => project.site, "capacity_wh" => project.capacity_wh, "goal_cents" => project.goal_cents,
        "raised_cents" => project.raised_cents, "holders" => project.holders_count, "status" => project.status,
        "seeded" => project.seeded, "pct" => project.goal_cents > 0 ? project.raised_cents * 100 / project.goal_cents : 0,
        "feed" => feed
      }
    end

    def empty_project
      {
        "slug" => "none", "code" => "—", "name" => "No project yet", "category" => "B", "site" => "—",
        "capacity_wh" => 0, "goal_cents" => 0, "raised_cents" => 0, "holders" => 0, "status" => "none",
        "seeded" => false, "pct" => 0, "feed" => []
      }
    end

    def api_section(provider)
      op = ProviderOperation.where(provider: provider).order(:id).last
      return nil unless op

      section = API_KEYS.to_h { |k| [k, op[k]] }
      section["detail"] = op.detail if op.detail
      section["stale"] = op.status != "completed" || op.response["stale"] == true if provider == "nokia"
      section["reading"] = op.response.slice(*OPEN_METEO_KEYS) if provider == "open_meteo" && op.status == "completed"
      section
    end

    def income_section(state)
      income = Income.call(
        revenue_ueur: state["revenue_ueur"], container_steps: state["container_steps"],
        units: state["units"], eleni_tokens: state["eleni_tokens"].to_i
      ).transform_keys(&:to_s)
      income.merge("container_days_x10" => state["container_steps"] * 10 / 96, "delivered_wh" => state["delivered_total"])
    end

    def city_section(state, last, sc)
      slot = last ? last.step % 96 : 0
      lights_on = last && (slot >= 74 || slot < 24) && state.dig("blackout", "phase") != "fault"
      {
        "lights_on_pct" => lights_on ? sc.light_req_wh[slot] * 100 / sc.light_full_wh_per_step : 0,
        "load_w" => last ? last.lights_wh * 4 : 0,
        "saved_today_wh" => state["d_light_saved"],
        "year_saved_wh" => YEAR_SAVED_WH, "year_saved_cents" => YEAR_SAVED_CENTS, "year_co2_kg" => YEAR_CO2_KG
      }
    end

    def checks_section(state)
      [
        ["Stored energy conserved", "S = Σgain − Σdelivered", state["stored"] == state["gain_total"] - state["delivered_total"]],
        ["Ελένη’s entitlement reconciles", "issued = free + used", state["ert_issued"] == state["ert"] + state["ert_used"]],
        ["Hash chain intact", "each record hashes the previous hash", Audit.intact?]
      ].map { |label, rule, ok| { "label" => label, "rule" => rule, "ok" => ok } }
    end

    def providers_section
      rows = PROVIDERS.map { |name, role, key| { "name" => name, "role" => role, "mode" => Config.mode(key).to_s } }
      rows << { "name" => "EVM (Anvil)", "role" => "ERC-1155 + anchor", "mode" => Config.chain_live? ? "live" : "simulated" }
    end
  end
end
