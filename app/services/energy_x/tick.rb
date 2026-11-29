require_relative "scenario"

module EnergyX
  module Tick
    UNIT_WH = 5_000_000
    DAY_KEYS = %w[d_charge_in d_curtailed d_delivered d_unmet d_lights d_packs d_grid d_light_saved].freeze

    module_function

    def new_state
      {
        "step" => 24, "day" => 0, "stored" => 0, "units" => 0,
        "pack_wh" => 0, "ert" => 0, "ert_issued" => 0, "ert_used" => 0,
        "d_charge_in" => 0, "d_curtailed" => 0, "d_delivered" => 0, "d_unmet" => 0,
        "d_lights" => 0, "d_packs" => 0, "d_grid" => 0, "d_light_saved" => 0,
        "gain_total" => 0, "delivered_total" => 0, "revenue_ueur" => 0,
        "container_steps" => 0, "support_wh" => 0
      }
    end

    # Reserved monthly Wh -> request in slot i, rounded half up.
    def pack_req(pack_wh, slot, sc = Scenario.load)
      (pack_wh * sc.pack_weight[slot] + 1620) / 3240
    end

    def step(state, fault: false, support: false, sc: Scenario.load)
      s = state.dup
      i = s["step"] % 96
      n = s["units"] * UNIT_WH
      cap = n - n / 10
      p = n / 8
      live = s["units"] > 0
      g = sc.gen_wh[i]
      a = [0, g - sc.grid_limit_wh_per_step].max
      lights_on = i >= 74 || i < 24
      req_l = live ? sc.light_req_wh[i] : 0
      req_p = live ? pack_req(s["pack_wh"], i, sc) : 0
      s["d_light_saved"] += sc.light_full_wh_per_step - sc.light_req_wh[i] if lights_on && !fault

      k = fault ? 0 : [s["stored"], p].min
      d_g = support ? k : 0
      k -= d_g
      d_l = [req_l, k].min
      k -= d_l
      d_p = [req_p, k].min
      k -= d_p
      d_x = 0
      export_from, export_to = sc.export_window_steps
      if !fault && !support && i >= export_from && i < export_to
        need = 0
        j = i + 1
        until (24...72).cover?(j % 96)
          need += pack_req(s["pack_wh"], j % 96, sc) + sc.light_req_wh[j % 96]
          j += 1
        end
        spare = s["stored"] - d_l - d_p - need
        d_x = spare > 0 ? [0, [k, spare / [1, export_to - i].max].min].max : 0
      end
      delivered = d_g + d_l + d_p + d_x
      unmet = (req_l - d_l) + (req_p - d_p)
      s["stored"] -= delivered

      charge_in = gain = 0
      if delivered == 0 && a > 0 && !fault
        need_in = -(-([0, cap - s["stored"]].max * 10) / 9)
        charge_in = [a, p, need_in].min
        gain = charge_in * 9 / 10
        charge_in = 0 if gain == 0
        s["stored"] += gain
        s["d_curtailed"] += a - charge_in
        s["d_charge_in"] += charge_in
        s["gain_total"] += gain
      end

      if d_p > 0 && s["pack_wh"] > 0
        e = [s["ert"], d_p * s["ert_issued"] / s["pack_wh"]].min
        s["ert"] -= e
        s["ert_used"] += e
      end
      s["support_wh"] += d_g if support

      price = sc.price_eur_mwh[i]
      s["revenue_ueur"] += delivered * price
      s["container_steps"] += s["units"]
      s["d_delivered"] += delivered
      s["d_unmet"] += unmet
      s["d_lights"] += d_l
      s["d_packs"] += d_p
      s["d_grid"] += d_x + d_g
      s["delivered_total"] += delivered

      kind =
        if fault then "grid_fault"
        elsif d_g > 0 then "grid_support"
        elsif gain > 0 then "charge"
        elsif delivered > 0 then "delivery"
        elsif a > 0 then "curtail"
        end
      kind = "unmet" if unmet > 0 && !fault

      soc_pct = n > 0 ? (n / 10 + s["stored"]) * 100 / n : 0
      row = {
        "step" => s["step"], "gen_wh" => g, "excess_wh" => a, "charge_in_wh" => charge_in,
        "gain_wh" => gain, "lights_wh" => d_l, "packs_wh" => d_p, "export_wh" => d_x,
        "support_wh" => d_g, "unmet_wh" => unmet, "stored_wh" => s["stored"],
        "soc_pct" => soc_pct, "price_eur_mwh" => price, "event" => kind
      }
      s["step"] += 1
      if (s["step"] % 96).zero?
        row["day_closed"] = s.slice(*DAY_KEYS)
        s["day"] += 1
        DAY_KEYS.each { |key| s[key] = 0 }
      end
      [s, row]
    end
  end
end
