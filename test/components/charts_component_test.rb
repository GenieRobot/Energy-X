require "test_helper"

class ChartsComponentTest < ViewComponent::TestCase
  def snapshot(overrides = {})
    EnergyX::Snapshot.new(JSON.parse(file_fixture("energy_x/snapshot.json").read).merge(overrides))
  end

  test "renders four labelled charts with their legends and the limit line" do
    render_inline(ChartsComponent.new(snapshot: snapshot))

    assert_selector "div#charts"
    assert_text "LAST 24 H"
    assert_selector "svg[role=img]", count: 4
    assert_selector "path[d='M0 40.0H404']"
    ["to grid", "battery charging", "curtailed", "┄ grid limit", "streetlights", "EnergyPass packs", "grid export", "unmet (hatched)",
     "Solar output · MW", "Energy distribution from storage · MW", "Pool state of charge",
     "Energy price index · modelled, not market data"].each { |text| assert_text text }
  end

  test "renders with an empty history" do
    render_inline(ChartsComponent.new(snapshot: snapshot("history" => [])))

    assert_selector "svg[role=img]", count: 4
  end
end
