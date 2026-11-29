module EnergyX
  # Resets the demo to step 24 and runs 168 steps (one week of history).
  module Seed
    TABLES = [::Tick, Contribution, PackOrder, ChainOp, AuditRecord, LedgerEvent, ProviderOperation,
              Project, Run].freeze
    HISTORY_STEPS = 168
    PRNG_SEED = 20_261_128

    module_function

    def call
      ActiveRecord::Base.transaction do
        # Take the same lock as an advance, so no beat writes ticks while the tables are cleared.
        Run.lock.find_by(slug: "demo")
        TABLES.each(&:delete_all)
        state = Tick.new_state.merge(
          "prng" => PRNG_SEED, "blackout" => { "phase" => "none", "n" => 0 }, "pack_customers" => 0,
          "pack_seeded" => false, "eleni_tokens" => 0, "focus_project_id" => nil
        )
        run = Run.create!(slug: "demo", step_index: state["step"], state: state)
        Audit.record(kind: "Genesis", text: "Energy X audit chain started", step: run.step_index)
        Advance.run_steps!(run, HISTORY_STEPS, anchor: false)
        run
      end
    end
  end
end
