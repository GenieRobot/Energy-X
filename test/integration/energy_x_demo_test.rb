require "test_helper"

# The nine automated steps of docs/validation/demo.md, as run by `bin/rails energy_x:demo`.
class EnergyXDemoTest < ActionDispatch::IntegrationTest
  setup do
    Rails.application.load_tasks unless defined?(EnergyXDemoScript)
    @modes = %w[BOC JINIUS NOKIA CHAIN].to_h { |name| ["ENERGY_X_#{name}_MODE", ENV["ENERGY_X_#{name}_MODE"]] }
    EnergyXDemoScript.forced_simulated!
  end

  teardown { @modes.each { |key, value| ENV[key] = value } }

  test "the nine runbook steps pass in order" do
    seen = []
    passed = EnergyXDemoScript.new.call do |number, label, checks|
      seen << number
      assert_not_empty checks, "step #{number} #{label} has no checks"
      checks.each { |check| assert check.ok?, "step #{number} #{label} · #{check}" }
    end

    assert passed
    assert_equal (1..9).to_a, seen
  end
end
