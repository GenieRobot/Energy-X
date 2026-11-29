require "minitest/autorun"
require_relative "../../../app/services/energy_x/scenario"

class ScenarioTest < Minitest::Test
  def setup
    @sc = EnergyX::Scenario.load
  end

  def test_tables_have_96_integers
    %i[gen_wh light_req_wh price_eur_mwh pack_weight].each do |t|
      table = @sc.public_send(t)
      assert_equal 96, table.size, t
      assert table.all?(Integer), t
    end
  end

  def test_constants
    assert_equal 360_000, @sc.grid_limit_wh_per_step
    assert_equal 30_000, @sc.light_full_wh_per_step
    assert_equal 5_000_000, @sc.unit_capacity_wh
    assert_equal [74, 90], @sc.export_window_steps
    assert_equal 24, @sc.start_step
    assert_equal 20_261_128, @sc.prng_seed
  end

  def test_frozen
    assert @sc.frozen?
    assert @sc.gen_wh.frozen?
    assert_raises(FrozenError) { @sc.gen_wh << 1 }
  end

  def test_matches_reference_scenario_copy
    ref = File.expand_path("../../../docs/reference/scenario.json", __dir__)
    cfg = File.expand_path("../../../config/energy_x/scenario.json", __dir__)
    assert_equal File.read(ref), File.read(cfg)
  end
end
