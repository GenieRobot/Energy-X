module EnergyX
  # One advance request: lock the run, decide blackout flags, step the engine,
  # write ticks, ledger events and hour anchors, then the crowd beats.
  module Advance
    MAX_STEPS = 16
    DELIVERY_EVENTS = {
      "grid_fault" => ["Grid fault", ->(_row) { "supply lost · all loads unserved" }],
      "grid_support" => ["Grid support", ->(row) { "#{kwh(row['support_wh'])} kWh to the grid operator · restoring supply" }],
      "charge" => ["Charge", ->(row) {
        "+#{delimited(row['gain_wh'])} EAT minted · #{kwh(row['charge_in_wh'] - row['gain_wh'])} kWh conversion loss"
      }],
      "delivery" => ["Delivery", ->(row) {
        "#{kwh(row['lights_wh'])} kWh streetlights · #{kwh(row['packs_wh'])} kWh EnergyPass · #{kwh(row['export_wh'])} kWh grid export"
      }],
      "curtail" => ["Curtail", ->(row) { "#{kwh(row['excess_wh'] - row['charge_in_wh'])} kWh above the grid limit curtailed" }],
      "unmet" => ["Unmet", ->(row) { "#{kwh(row['unmet_wh'])} kWh requested without stored energy" }]
    }.freeze
    TICK_COLUMNS = %w[step gen_wh excess_wh charge_in_wh gain_wh lights_wh packs_wh export_wh support_wh
                      unmet_wh stored_wh soc_pct price_eur_mwh event].freeze

    module_function

    # Returns :ok, or :stale when expected_index is not the run's step_index.
    def call(steps:, expected_index:)
      ActiveRecord::Base.transaction do
        # A reset running at the same time replaces the run row: that beat is stale.
        run = Run.lock.find_by(slug: "demo")
        next :stale unless run && run.step_index == expected_index

        flags = Blackout.step!(run)
        count = flags[:forced_steps] || steps.to_i.clamp(0, MAX_STEPS)
        run_steps!(run, count, fault: flags[:fault], support: flags[:support], anchor: true)
        Funding.crowd_step!(run: run)
        Packs.crowd_step!(run: run)
        :ok
      end
    end

    # Steps the engine `count` times, persisting ticks and ledger events.
    def run_steps!(run, count, fault: false, support: false, anchor: true)
      state = run.state
      count.times do
        state, row = Tick.step(state, fault: fault, support: support)
        ::Tick.create!(row.slice(*TICK_COLUMNS).merge("run_id" => run.id))
        write_event(row)
        run.step_index = state["step"]
        run.state = state
        Audit.anchor_hour(step: state["step"]) if anchor && (state["step"] % 4).zero?
      end
      run.save!
    end

    def write_event(row)
      kind, text = DELIVERY_EVENTS[row["event"]]
      return unless kind

      LedgerEvent.create!(step: row["step"], kind: kind, text: text.call(row))
    end

    def kwh(wh)
      (wh + 500) / 1000
    end

    def delimited(number)
      ActiveSupport::NumberHelper.number_to_delimited(number)
    end
  end
end
