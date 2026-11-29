require "test_helper"

class ApplicationComponentTest < ActiveSupport::TestCase
  def component = ApplicationComponent.new

  test "display helpers" do
    assert_equal "4.25", component.mwh(4_250_000)
    assert_equal "2.50", component.mw(625_000)
    assert_equal "136", component.kwh(136_140)
    assert_equal "1,500", component.kwh(1_499_600)
    assert_equal "−€124", component.eur(-12_397)
    assert_equal "€1,000,000", component.eur(100_000_000)
    assert_equal "€0", component.eur(0)
    assert_equal "LIVE SANDBOX", component.mode_badge("live")
    assert_equal "SIMULATED", component.mode_badge("simulated")
    assert_equal "LIVE SANDBOX", component.mode_badge(:live)
  end
end
