require "test_helper"

class EnergyX::AdvanceTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @defined = %i[Funding Packs].reject { |name| EnergyX.const_defined?(name) }
    @defined.each { |name| EnergyX.const_set(name, Module.new { def self.crowd_step!(run:) = nil }) }
    @funding = EnergyX::Funding.method(:crowd_step!)
    @packs = EnergyX::Packs.method(:crowd_step!)
    @crowd = crowd = []
    EnergyX::Funding.define_singleton_method(:crowd_step!) { |run:| crowd << [:funding, run.step_index] }
    EnergyX::Packs.define_singleton_method(:crowd_step!) { |run:| crowd << [:packs, run.step_index] }
    EnergyX::Seed.call
  end

  teardown do
    EnergyX::Funding.define_singleton_method(:crowd_step!, @funding)
    EnergyX::Packs.define_singleton_method(:crowd_step!, @packs)
    @defined.each { |name| EnergyX.send(:remove_const, name) }
    EnergyX::Seed::TABLES.each(&:delete_all)
  end

  test "96 steps in calls of four are contiguous and equal Tick run directly" do
    state = Run.first.state
    24.times do
      assert_equal :ok, EnergyX::Advance.call(steps: 4, expected_index: Run.first.step_index)
    end
    run = Run.first
    assert_equal 288, run.step_index
    steps = ::Tick.order(:step).pluck(:step)
    assert_equal (24...288).to_a, steps

    96.times { state, _row = EnergyX::Tick.step(state) }
    assert_equal state, run.state
    assert_equal state["stored"], ::Tick.order(:step).last.stored_wh
  end

  test "stale index returns :stale and writes nothing" do
    before = [::Tick.count, LedgerEvent.count, AuditRecord.count]
    assert_equal :stale, EnergyX::Advance.call(steps: 4, expected_index: 191)
    assert_equal before, [::Tick.count, LedgerEvent.count, AuditRecord.count]
    assert_equal 192, Run.first.step_index
    assert_empty @crowd
  end

  test "two threads with the same expected_index: exactly one is ok" do
    results = 2.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection { EnergyX::Advance.call(steps: 4, expected_index: 192) }
      end
    end.map(&:value)
    assert_equal %i[ok stale], results.sort_by { |r| r == :ok ? 0 : 1 }
    assert_equal 196, Run.first.step_index
  end

  test "steps are clamped to 0..16 and crowd beats run once per call, even with zero steps" do
    EnergyX::Advance.call(steps: 99, expected_index: 192)
    assert_equal 208, Run.first.step_index
    EnergyX::Advance.call(steps: 0, expected_index: 208)
    EnergyX::Advance.call(steps: -3, expected_index: 208)
    assert_equal 208, Run.first.step_index
    assert_equal [[:funding, 208], [:packs, 208]], @crowd.last(2)
    assert_equal 6, @crowd.size
  end

  test "a charging step writes the Charge event and an hour with events writes one Anchor" do
    run = Run.first
    ::Tick.delete_all
    LedgerEvent.delete_all
    run.update!(step_index: 48, state: run.state.merge("units" => 1, "step" => 48))
    EnergyX::Advance.call(steps: 16, expected_index: 48)
    charge = LedgerEvent.where(kind: "Charge").order(:id).first
    tick = ::Tick.find_by!(step: charge.step)
    assert_equal "+#{ActiveSupport::NumberHelper.number_to_delimited(tick.gain_wh)} EAT minted · " \
                 "#{(tick.charge_in_wh - tick.gain_wh + 500) / 1000} kWh conversion loss", charge.text
    assert_equal 4, AuditRecord.where(kind: "Anchor").count
    assert EnergyX::Audit.intact?
  end

  test "ledger event texts" do
    row = { "support_wh" => 12_000, "gain_wh" => 562_500, "charge_in_wh" => 625_000, "lights_wh" => 1_000,
            "packs_wh" => 2_000, "export_wh" => 3_000, "excess_wh" => 700_000, "unmet_wh" => 4_000 }
    texts = EnergyX::Advance::DELIVERY_EVENTS.transform_values { |(kind, text)| [kind, text.call(row)] }
    assert_equal ["Grid fault", "supply lost · all loads unserved"], texts["grid_fault"]
    assert_equal ["Grid support", "12 kWh to the grid operator · restoring supply"], texts["grid_support"]
    assert_equal ["Charge", "+562,500 EAT minted · 63 kWh conversion loss"], texts["charge"]
    assert_equal ["Delivery", "1 kWh streetlights · 2 kWh EnergyPass · 3 kWh grid export"], texts["delivery"]
    assert_equal ["Curtail", "75 kWh above the grid limit curtailed"], texts["curtail"]
    assert_equal ["Unmet", "4 kWh requested without stored energy"], texts["unmet"]
  end
end
