module EnergyX
  # Blackout state machine kept in runs.state["blackout"] as {phase, n}.
  # none -> fault (6 beats, no steps) -> restore (up to 4 beats, one step each,
  # with grid support) -> done (12 beats) -> none.
  module Blackout
    FAULT_BEATS = 6
    RESTORE_BEATS = 4
    DONE_BEATS = 12
    IDLE = { fault: false, support: false, forced_steps: nil }.freeze

    module_function

    # Starts a blackout unless one is already running. Returns true when started.
    def trigger!(run)
      state = run.state
      return false if running?(state)

      state["blackout"] = { "phase" => "fault", "n" => 0, "support_base" => state["support_wh"].to_i }
      run.save!
      LedgerEvent.create!(step: run.step_index, kind: "Grid fault",
                          text: "line failure · supply lost · city dark")
      true
    end

    # Advances the machine once per beat. Mutates and saves run.state.
    def step!(run)
      state = run.state
      blackout = state["blackout"] ||= { "phase" => "none", "n" => 0 }
      result =
        case blackout["phase"]
        when "fault" then fault_beat(blackout)
        when "restore" then restore_beat(run, state, blackout)
        when "done" then done_beat(blackout)
        else IDLE
        end
      run.save!
      result
    end

    def running?(state)
      %w[fault restore].include?(state.dig("blackout", "phase"))
    end

    def fault_beat(blackout)
      blackout["n"] += 1
      blackout.merge!("phase" => "restore", "n" => 0) if blackout["n"] >= FAULT_BEATS
      { fault: true, support: false, forced_steps: 0 }
    end

    def restore_beat(run, state, blackout)
      if blackout["n"] >= RESTORE_BEATS || state["stored"].to_i <= 0
        kwh = (state["support_wh"].to_i - blackout["support_base"].to_i + 500) / 1000
        Audit.record(kind: "Anchor", text: "Grid support event · #{kwh} kWh delivered to the grid operator",
                     step: run.step_index)
        blackout.replace("phase" => "done", "n" => 0)
        return done_beat(blackout)
      end

      blackout["n"] += 1
      { fault: false, support: true, forced_steps: 1 }
    end

    def done_beat(blackout)
      blackout["n"] += 1
      blackout.replace("phase" => "none", "n" => 0) if blackout["n"] >= DONE_BEATS
      IDLE
    end
  end
end
