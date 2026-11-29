module EnergyX
  # Crowd funding of storage projects: contributions, the crowd simulation and
  # the move to `live` when the goal is reached.
  module Funding
    class Refused < StandardError; end

    GOAL_CENTS_PER_MWH = 20_000_000
    DEMO_CODE_SITE = "Next to PV plant 1".freeze
    NAMES_PATH = Rails.root.join("config/energy_x/names.json")
    PURCHASES_PER_STEP = 3
    FINISH_LIMIT = 400
    NAME_PREFIX = { "B" => "Solar-side battery", "C" => "Grid-side battery" }.freeze

    module_function

    def focus_project
      id = demo_run.state["focus_project_id"]
      id && Project.find_by(id: id)
    end

    def create_project!(category:, capacity_wh:, site:)
      Project.transaction do
        run = demo_run.lock!
        sequence = (Project.maximum(:token_id) || 0) + 1
        code = format("EX-%02d-%s", sequence, category)
        project = Project.create!(
          code: code, slug: code.downcase, name: "#{NAME_PREFIX.fetch(category)} · #{site}",
          category: category, site: site, capacity_wh: capacity_wh,
          goal_cents: capacity_wh / 1_000_000 * GOAL_CENTS_PER_MWH,
          token_id: sequence
        )
        run.state = run.state.merge("focus_project_id" => project.id)
        run.save!
        Audit.record(kind: "ProjectCreated", text: "#{project.code} · #{project.name} · goal €#{delimit(project.goal_cents / 100)}", step: run.step_index)
        project
      end
    end

    def ensure_demo_project!
      focus_project || create_project!(category: "B", capacity_wh: 5_000_000, site: DEMO_CODE_SITE)
    end

    def contribute!(project:, who:, kind:, amount_cents:, provider_operation: nil)
      Project.transaction do
        run = demo_run.lock!
        purchase!(run, project.id, who: who, kind: kind, amount_cents: amount_cents, provider_operation: provider_operation)
      end
    end

    # Ελένη's payment no longer fits under the goal: the bank has taken the full amount,
    # so the part that does not fit is taken over from the crowd allocation.
    def take_over!(project:, who:, amount_cents:, provider_operation: nil)
      raise Refused, "amount must be positive" unless amount_cents.positive?

      Project.transaction do
        run = demo_run.lock!
        project = Project.lock.find(project.id)
        was_live = project.status == "live"
        excess = [ amount_cents - (project.goal_cents - project.raised_cents), 0 ].max
        released = release_crowd!(project, excess)
        raise Refused, "the crowd holds too little to take over" if released < excess

        euros = amount_cents / 100
        seq = Audit.record(
          kind: "Purchase", text: "#{who} · €#{delimit(euros)} · #{project.code} · allocation taken over from the crowd",
          step: run.step_index
        ).seq
        contribution = project.contributions.create!(
          who: who, kind: "you", amount_cents: amount_cents, wallet: wallet_for(who),
          provider_operation: provider_operation, audit_seq: seq
        )
        project.raised_cents += amount_cents - excess
        project.holders_count = project.contributions.count
        project.seeded = true
        state = run.state.dup
        state["eleni_tokens"] = state.fetch("eleni_tokens", 0) + euros
        LedgerEvent.create!(step: run.step_index, kind: "Contribution",
                            text: "#{who} · €#{delimit(euros)} · #{project.code} · allocation taken over from the crowd")
        go_live!(project, state, run.step_index) if project.status == "funding" && project.raised_cents >= project.goal_cents
        project.save!
        run.state = state
        run.save!
        if was_live
          ChainSync.create_op("mint", "mint:#{contribution.id}",
                              wallet: contribution.wallet, token_id: project.token_id, euros: euros)
        end
        contribution
      end
    end

    # Takes cents off crowd contributions, largest first; returns what was taken.
    def release_crowd!(project, cents)
      left = cents
      project.contributions.where.not(kind: "you").order(amount_cents: :desc, id: :asc).each do |c|
        break if left.zero?

        cut = [ c.amount_cents, left ].min
        cut == c.amount_cents ? c.destroy! : c.update!(amount_cents: c.amount_cents - cut)
        left -= cut
      end
      cents - left
    end

    def crowd_step!(run:)
      Project.transaction do
        run.lock!
        project = Project.find_by(id: run.state["focus_project_id"])
        next unless project&.status == "funding" && project.seeded

        PURCHASES_PER_STEP.times do
          break unless Project.find(project.id).status == "funding"

          crowd_purchase!(run, project.id)
        end
      end
    end

    def finish!(run:)
      Project.transaction do
        run.lock!
        project = ensure_demo_project_for(run)
        FINISH_LIMIT.times do
          break unless Project.find(project.id).status == "funding"

          crowd_purchase!(run, project.id)
        end
      end
    end

    def demo_run
      Run.find_by!(slug: "demo")
    end

    def ensure_demo_project_for(run)
      project = Project.find_by(id: run.state["focus_project_id"])
      return project if project

      project = ensure_demo_project!
      run.reload
      project
    end

    def crowd_purchase!(run, project_id)
      project = Project.find(project_id)
      investor = draw_investor(run, project.goal_cents / 100)
      amount = [ investor[:euros] * 100, project.goal_cents - project.raised_cents ].min
      purchase!(run, project_id, who: investor[:who], kind: investor[:kind], amount_cents: amount)
    end

    def purchase!(run, project_id, who:, kind:, amount_cents:, provider_operation: nil)
      project = Project.lock.find(project_id)
      raise Refused, "#{project.code} is not funding" unless project.status == "funding"
      raise Refused, "amount must be positive" unless amount_cents.positive?
      raise Refused, "amount exceeds the remaining #{project.goal_cents - project.raised_cents} cents" if amount_cents > project.goal_cents - project.raised_cents

      euros = amount_cents / 100
      seq = Audit.record(
        kind: "Purchase", text: "#{who} · #{delimit(euros)} #{project.code} · funds to BoC custody",
        step: run.step_index
      ).seq
      contribution = project.contributions.create!(
        who: who, kind: kind, amount_cents: amount_cents, wallet: wallet_for(who),
        provider_operation: provider_operation, audit_seq: seq
      )
      project.raised_cents += amount_cents
      project.holders_count += 1
      project.seeded = true if kind == "you"
      state = run.state.dup
      if kind == "you"
        state["eleni_tokens"] = state.fetch("eleni_tokens", 0) + euros
        LedgerEvent.create!(step: run.step_index, kind: "Contribution", text: "#{who} · €#{delimit(euros)} reserved · #{project.code}")
      end
      go_live!(project, state, run.step_index) if project.raised_cents >= project.goal_cents
      project.save!
      run.state = state
      run.save!
      contribution
    end

    def go_live!(project, state, step)
      project.status = "live"
      Audit.record(
        kind: "Mint", step: step,
        text: "ERC-1155 #{project.code} · #{delimit(project.goal_cents / 100)} tokens to #{project.holders_count} holders"
      )
      LedgerEvent.create!(step: step, kind: "Live", text: "#{project.name} goes live · +#{project.capacity_wh / 1_000_000} MWh")
      state["units"] = state.fetch("units", 0) + project.capacity_wh / 5_000_000
      ActiveSupport::Notifications.instrument("energy_x.project_live", project_id: project.id)
    end

    # Investor draw as the prototype does it; amounts in whole euros.
    def draw_investor(run, goal)
      prng = Prng.new(run.state["prng"] || Prng::SEED)
      x = prng.rand
      y = prng.rand
      names = JSON.parse(NAMES_PATH.read)
      pick = ->(list) { list[(prng.rand * list.size).floor] }
      investor =
        if x < 0.4
          who = "#{pick.(names['first'])} #{pick.(names['last'])}"
          { who: who, kind: "citizen", euros: [ 10, round_to(goal * (0.0002 + 0.0018 * y), 10) ].max }
        elsif x < 0.7
          { who: pick.(names["companies"]), kind: "company", euros: [ 100, round_to(goal * (0.02 + 0.03 * y), 100) ].max }
        else
          { who: pick.(names["institutions"]), kind: "institution", euros: [ 1000, round_to(goal * (0.08 + 0.06 * y), 1000) ].max }
        end
      run.state = run.state.merge("prng" => prng.state)
      investor
    end

    # JavaScript Math.round(value / unit) * unit for positive values.
    def round_to(value, unit)
      (value / unit + 0.5).floor * unit
    end

    def wallet_for(who)
      "0x#{Digest::SHA256.hexdigest("energy-x:#{who}")[0, 40]}"
    end

    def delimit(number)
      number.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
    end
  end
end
