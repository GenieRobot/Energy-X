require "minitest/autorun"
require "json"
require_relative "../../../app/services/energy_x/scenario"
require_relative "../../../app/services/energy_x/tick"

class TickTest < Minitest::Test
  VECTORS = JSON.parse(File.read(File.expand_path("../../fixtures/files/energy_x/vectors.json", __dir__)))
  DAY_KEYS = EnergyX::Tick::DAY_KEYS

  def run_steps(state, n, **kw)
    rows = []
    n.times do
      state, row = EnergyX::Tick.step(state, **kw)
      rows << row
    end
    [state, rows]
  end

  def seed
    @seed ||= run_steps(EnergyX::Tick.new_state, 168).first
  end

  def closed(rows)
    rows.filter_map { |r| r["day_closed"] }
  end

  def test_v1_seed_prerun
    v = VECTORS["v1_seed_prerun"]
    st, rows = run_steps(EnergyX::Tick.new_state, v["steps"])
    assert_equal v["end_step"], st["step"]
    assert_equal v["stored"], st["stored"]
    assert_equal v["first_day_closed"], closed(rows).first
    assert_equal v["curtailed_last_96"], rows.last(96).sum { |r| r["excess_wh"] - r["charge_in_wh"] }
  end

  def test_v2_battery_no_packs
    v = VECTORS["v2_battery_no_packs"]
    st, rows = run_steps(seed.merge("units" => 1), 192)
    assert_equal v["days"], closed(rows)
    v["rows_at"].each { |k, expected| assert_equal expected, rows[k.to_i - 192], "row #{k}" }
    e = v["end"]
    %w[stored gain_total delivered_total revenue_ueur container_steps].each { |k| assert_equal e[k], st[k], k }
  end

  def test_v3_battery_with_packs
    v = VECTORS["v3_battery_with_packs"]
    start = seed.merge("units" => 1, "pack_wh" => 90_000_000, "ert" => 150_000, "ert_issued" => 150_000)
    st, rows = run_steps(start, 288)
    assert_equal v["days"], closed(rows)
    v["rows_at"].each { |k, expected| assert_equal expected, rows[k.to_i - 192], "row #{k}" }
    v["end"].each { |k, expected| assert_equal expected, st[k], k }
    assert_equal 136_140, st["ert"]
  end

  def test_v4_blackout
    v = VECTORS["v4_blackout"]
    st, = run_steps(seed.merge("units" => 1), 80)
    st, fault = EnergyX::Tick.step(st, fault: true)
    assert_equal v["fault_row"], fault
    sup = Array.new(4) do
      st, r = EnergyX::Tick.step(st, support: true)
      r
    end
    assert_equal v["support_rows"], sup
    assert_equal [625_000] * 4, sup.map { |r| r["support_wh"] }
    assert_equal 2_500_000, st["support_wh"]
    assert_equal 414_400, st["stored"]
    assert_equal v["support_wh"], st["support_wh"]
    assert_equal v["stored"], st["stored"]
  end

  def test_v5_pack_req_90mwh
    assert_equal VECTORS["v5_pack_req_90mwh"], (0...96).map { |i| EnergyX::Tick.pack_req(90_000_000, i) }
  end

  def test_city_saved_per_day
    assert_equal 655_275, VECTORS["city_saved_per_day_wh"]
    _, rows = run_steps(seed.merge("units" => 1), 96)
    assert_equal 655_275, closed(rows).first["d_light_saved"]
  end

  def test_invariants_over_1000_steps
    st = seed.merge("units" => 1, "pack_wh" => 90_000_000, "ert" => 150_000, "ert_issued" => 150_000)
    1000.times do
      st, row = EnergyX::Tick.step(st)
      assert_equal st["gain_total"] - st["delivered_total"], st["stored"]
      assert_equal st["ert"] + st["ert_used"], st["ert_issued"]
      assert_operator row["charge_in_wh"], :<=, row["excess_wh"]
      assert_operator st["stored"], :>=, 0
      assert_operator st["stored"], :<=, 4_500_000 * st["units"]
    end
  end

  def test_purity_and_integers
    st = seed.merge("units" => 1, "pack_wh" => 90_000_000)
    before = Marshal.load(Marshal.dump(st))
    new_state, row = EnergyX::Tick.step(st)
    assert_equal before, st
    refute_same st, new_state
    (new_state.values + row.values.reject { |v| v.nil? || v.is_a?(String) || v.is_a?(Hash) }).each do |v|
      assert_kind_of Integer, v
    end
  end

  def test_event_kinds
    st = seed.merge("units" => 1)
    _, rows = run_steps(st, 192)
    assert_empty rows.map { |r| r["event"] }.uniq - ["charge", "delivery", "curtail", "unmet", nil]
  end
end
