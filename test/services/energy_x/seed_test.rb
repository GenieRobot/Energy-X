require "test_helper"

class EnergyX::SeedTest < ActiveSupport::TestCase
  test "seed leaves step 192 with 168 ticks, one audit record and the documented curtailment" do
    EnergyX::Seed.call
    run = Run.find_by!(slug: "demo")
    assert_equal 192, run.step_index
    assert_equal 168, ::Tick.where(run: run).count
    assert_equal 12_455_010, ::Tick.order(:step).last(96).sum { |t| t.excess_wh - t.charge_in_wh }
    assert_equal 1, AuditRecord.count
    assert_equal "Genesis", AuditRecord.first.kind
    assert_equal 20_261_128, run.state["prng"]
    assert_equal({ "phase" => "none", "n" => 0 }, run.state["blackout"])
    assert_equal [0, false, 0, nil], run.state.values_at("pack_customers", "pack_seeded", "eleni_tokens", "focus_project_id")
  end

  test "seed twice resets everything" do
    EnergyX::Seed.call
    LedgerEvent.create!(step: 1, kind: "Charge", text: "x")
    EnergyX::Seed.call
    assert_equal 1, Run.count
    assert_equal 168, ::Tick.count
    assert_equal 1, AuditRecord.count
    assert_empty LedgerEvent.where(text: "x")
  end
end
