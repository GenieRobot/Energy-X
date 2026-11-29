require "test_helper"

class EnergyX::PacksTest < ActiveSupport::TestCase
  def demo_run(units: 0)
    Run.create!(
      slug: "demo",
      state: EnergyX::Tick.new_state.merge(
        "units" => units, "pack_customers" => 0, "pack_seeded" => false,
        "prng" => EnergyX::Scenario.load.prng_seed
      )
    )
  end

  test "offers are the three offers of the offers config" do
    ids = EnergyX::Packs.offers.map { |offer| offer["id"] }

    assert_equal %w[pkg-home-150kwh pkg-home-300kwh pkg-biz-1mwh], ids
  end

  test "ordering a home evening reserves 150 kWh with one audit record and lot 000001" do
    run = demo_run

    order = EnergyX::Packs.order!(run: run, offer_id: "pkg-home-150kwh")

    run.reload
    assert_equal 150_000, run.state["ert"]
    assert_equal 150_000, run.state["ert_issued"]
    assert_equal 150_000, run.state["pack_wh"]
    assert_equal 1, run.state["pack_customers"]
    assert_equal true, run.state["pack_seeded"]

    assert_equal "you", order.kind
    assert_equal "lot-000001", order.lot_ref
    assert_equal 150_000, order.wh_month
    assert_equal "pkg-home-150kwh", order.offer_id

    records = AuditRecord.where(kind: "Reservation")
    assert_equal 1, records.count
    text = "Ελένη · Home evening · +150 kWh a month · lot-000001"
    assert_equal text, records.first.text
    assert_equal text, LedgerEvent.where(kind: "Reservation").sole.text
    assert EnergyX::Audit.intact?
  end

  test "an unknown offer raises and writes nothing" do
    run = demo_run

    assert_raises(ArgumentError) { EnergyX::Packs.order!(run: run, offer_id: "pkg-unknown") }

    assert_equal 0, PackOrder.count
    assert_equal 0, AuditRecord.count
    assert_equal 0, LedgerEvent.count
    assert_equal 0, run.reload.state["pack_wh"]
  end

  test "crowd does nothing before an order or with zero units" do
    run = demo_run(units: 1)
    EnergyX::Packs.crowd_step!(run: run)
    assert_equal 0, PackOrder.count

    run.update!(state: run.state.merge("units" => 0))
    EnergyX::Packs.order!(run: run, offer_id: "pkg-home-150kwh")
    before = PackOrder.count
    EnergyX::Packs.crowd_step!(run: run.reload)
    assert_equal before, PackOrder.count
    assert_equal 150_000, run.reload.state["pack_wh"]
  end

  test "one unit of crowd reaches exactly 90 MWh within 12 calls and then stops" do
    run = demo_run(units: 1)
    EnergyX::Packs.order!(run: run, offer_id: "pkg-home-150kwh")

    calls = 0
    until run.reload.state["pack_wh"] == 90_000_000 || calls == 12
      EnergyX::Packs.crowd_step!(run: run)
      calls += 1
    end

    assert_equal 90_000_000, run.reload.state["pack_wh"]
    assert_operator calls, :<=, 12

    orders = PackOrder.where(kind: "crowd").count
    EnergyX::Packs.crowd_step!(run: run)
    assert_equal orders, PackOrder.where(kind: "crowd").count
    assert_equal 90_000_000, run.reload.state["pack_wh"]
  end

  test "each crowd call writes one crowd order and one ledger event with the exact text" do
    run = demo_run(units: 1)
    EnergyX::Packs.order!(run: run, offer_id: "pkg-home-150kwh")

    EnergyX::Packs.crowd_step!(run: run)

    crowd = PackOrder.where(kind: "crowd").sole
    assert_operator crowd.customers, :>=, 1
    assert_operator crowd.wh_month, :>, 0
    assert_equal run.reload.state["pack_wh"], 150_000 + crowd.wh_month
    assert_equal run.state["pack_customers"], 1 + crowd.customers

    tenths = (crowd.wh_month + 50_000) / 100_000
    expected = "#{crowd.customers} more customers · +#{tenths / 10}.#{tenths % 10} MWh a month via Jinius"
    assert_equal expected, LedgerEvent.where(kind: "Reservation").last.text
  end
end
