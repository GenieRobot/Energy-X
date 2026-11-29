require "test_helper"

class EnergyX::ChartPathTest < ActiveSupport::TestCase
  ROWS = [{ "v" => 0 }, { "v" => 50 }, { "v" => 100 }].freeze

  setup { @path = EnergyX::ChartPath.new(ROWS, height: 10, max: 100) }

  test "area runs the upper edge forward and the lower edge back" do
    assert_equal "M0.0 9.0L0.0 9.0L4.3 6.0L8.5 3.0L8.5 9.0L4.3 9.0L0.0 9.0Z",
                 @path.area(->(_r) { 0 }, ->(r) { r["v"] })
  end

  test "area is empty without rows or an upper edge" do
    assert_equal "", EnergyX::ChartPath.new([], height: 10, max: 100).area(->(_r) { 0 }, ->(_r) { 1 })
    assert_equal "", @path.area(->(_r) { 0 }, nil)
  end

  test "line, hline and grid" do
    assert_equal "M0.0 9.0L4.3 6.0L8.5 3.0", @path.line(->(r) { r["v"] })
    assert_equal "M0 6.0H404", @path.hline(50)
    assert_equal "M0 9.5H404M0 5.0H404", @path.grid
  end

  test "values above max are clamped" do
    assert_equal "M0 3.0H404", @path.hline(500)
  end
end
