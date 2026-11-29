require "test_helper"

class EnergyX::BlackoutTest < ActiveSupport::TestCase
  setup do
    EnergyX::Seed.call
    @run = Run.first
    @run.update!(state: @run.state.merge("units" => 1, "stored" => 4_000_000))
  end

  test "trigger sets the fault phase once and writes the ledger event" do
    assert EnergyX::Blackout.trigger!(@run)
    assert_equal "fault", @run.reload.state.dig("blackout", "phase")
    assert_not EnergyX::Blackout.trigger!(@run)
    assert_equal "line failure · supply lost · city dark", LedgerEvent.where(kind: "Grid fault").sole.text
  end

  test "six fault beats, four support beats, done, then none after twelve calls" do
    EnergyX::Blackout.trigger!(@run)
    6.times do
      assert_equal({ fault: true, support: false, forced_steps: 0 }, EnergyX::Blackout.step!(@run))
    end
    4.times do
      assert_equal({ fault: false, support: true, forced_steps: 1 }, EnergyX::Blackout.step!(@run))
      @run.state["support_wh"] += 100_000
    end
    assert_equal "restore", @run.state.dig("blackout", "phase")
    assert_equal EnergyX::Blackout::IDLE, EnergyX::Blackout.step!(@run)
    assert_equal "done", @run.state.dig("blackout", "phase")
    assert_equal "Grid support event · 400 kWh delivered to the grid operator", AuditRecord.where(kind: "Anchor").sole.text
    11.times { EnergyX::Blackout.step!(@run) }
    assert_equal "none", @run.state.dig("blackout", "phase")
  end

  test "an empty battery ends the restore phase early" do
    EnergyX::Blackout.trigger!(@run)
    6.times { EnergyX::Blackout.step!(@run) }
    assert EnergyX::Blackout.step!(@run)[:support]
    @run.state["stored"] = 0
    assert_not EnergyX::Blackout.step!(@run)[:support]
    assert_equal "done", @run.state.dig("blackout", "phase")
  end

  test "through Advance: no step during fault, one step per restore beat" do
    defined = %i[Funding Packs].reject { |n| EnergyX.const_defined?(n) }
    defined.each { |n| EnergyX.const_set(n, Module.new { def self.crowd_step!(run:) = nil }) }
    EnergyX::Blackout.trigger!(@run)
    index = 192
    6.times do
      EnergyX::Advance.call(steps: 4, expected_index: index)
      assert_equal index, Run.first.step_index
    end
    4.times do
      EnergyX::Advance.call(steps: 4, expected_index: index)
      index += 1
      assert_equal index, Run.first.step_index
    end
    assert_operator Run.first.state["support_wh"], :>, 0
    assert_operator ::Tick.where("support_wh > 0").count, :>=, 1
  ensure
    defined.each { |n| EnergyX.send(:remove_const, n) }
  end
end
