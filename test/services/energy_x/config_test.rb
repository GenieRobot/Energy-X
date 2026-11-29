require "test_helper"

class EnergyX::ConfigTest < ActiveSupport::TestCase
  setup { @saved = ENV.to_h.slice("ENERGY_X_BOC_MODE", "ENERGY_X_CHAIN_MODE", "ENERGY_X_CONFIG_TEST_A", "ENERGY_X_CONFIG_TEST_B") }
  teardown do
    %w[ENERGY_X_BOC_MODE ENERGY_X_CHAIN_MODE ENERGY_X_CONFIG_TEST_A ENERGY_X_CONFIG_TEST_B].each { |key| ENV.delete(key) }
    @saved.each { |key, value| ENV[key] = value }
  end

  test "mode is simulated by default and live with the variable set" do
    ENV.delete("ENERGY_X_BOC_MODE")
    assert_equal :simulated, EnergyX::Config.mode(:boc)

    ENV["ENERGY_X_BOC_MODE"] = "live"
    assert_equal :live, EnergyX::Config.mode(:boc)

    ENV["ENERGY_X_BOC_MODE"] = "sandbox"
    assert_equal :simulated, EnergyX::Config.mode(:boc)
  end

  test "chain is live only with ENERGY_X_CHAIN_MODE=live" do
    ENV.delete("ENERGY_X_CHAIN_MODE")
    assert_not EnergyX::Config.chain_live?
    ENV["ENERGY_X_CHAIN_MODE"] = "live"
    assert EnergyX::Config.chain_live?
  end

  test "load_env_file! does not override an existing variable" do
    ENV["ENERGY_X_CONFIG_TEST_A"] = "existing"
    ENV.delete("ENERGY_X_CONFIG_TEST_B")
    Tempfile.create("env") do |file|
      file.write("# comment\nENERGY_X_CONFIG_TEST_A=from-file\n\nENERGY_X_CONFIG_TEST_B=\"quoted value\"\n")
      file.flush
      EnergyX::Config.load_env_file!(file.path)
    end

    assert_equal "existing", ENV["ENERGY_X_CONFIG_TEST_A"]
    assert_equal "quoted value", EnergyX::Config.fetch("ENERGY_X_CONFIG_TEST_B")
  end

  test "load_env_file! ignores a missing file" do
    assert_nothing_raised { EnergyX::Config.load_env_file!(Rails.root.join("tmp/no-such-env-file")) }
  end

  test "fetch raises for a missing variable" do
    ENV.delete("ENERGY_X_CONFIG_TEST_A")
    assert_raises(KeyError) { EnergyX::Config.fetch("ENERGY_X_CONFIG_TEST_A") }
  end
end
