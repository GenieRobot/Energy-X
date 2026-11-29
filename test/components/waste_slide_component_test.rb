require "test_helper"

class WasteSlideComponentTest < ViewComponent::TestCase
  def snapshot(overrides = {})
    EnergyX::Snapshot.new(JSON.parse(file_fixture("energy_x/snapshot.json").read).merge(overrides))
  end

  test "bars show five years with their shares, heights and labels" do
    render_inline(WasteBarsComponent.new)

    assert_text "Cyprus throws away almost half of its distributed solar."
    %w[3.3% 13.4% 29% 47% 65%].each { |value| assert_text value }
    ["2022", "2023", "2024", "2025", "Jan–May 2026"].each { |label| assert_text label }
    assert_selector "div[style*='height:8px']"
    assert_selector "div[style*='height:33px']"
    assert_selector "div[style*='height:71px']"
    assert_selector "div[style*='height:116px']"
    assert_selector "div[style*='height:160px']"
    assert_selector "div[style*='background:#FF8A6B']", count: 1
    assert_text "2025: 306 GWh ≈ 51,000 homes for a year"
  end

  test "live box shows the four numbers for the last 24 hours" do
    render_inline(WasteSlideComponent.new(snapshot: snapshot("curtailed_24h_wh" => 12_455_010)))

    assert_selector "div#waste-live"
    assert_text "Curtailment right now"
    assert_text "one 3.6 MW solar park · grid takes at most 1.44 MW · simulated"
    assert_text "12.46 MWh"
    assert_text "€2,279"
    assert_text "€610"
    assert_text "8.1 t"
    assert_text "Lost value at the €183/MWh average evening price"
    assert_text "fed into the grid"
    assert_text "curtailed above the grid limit"
    assert_text "grid limit 1.44 MW"
  end

  test "solar chart draws the three bands and the grid limit line" do
    render_inline(WasteSlideComponent.new(snapshot: snapshot))

    assert_selector "svg[width='572'][height='90']"
    assert_selector "path[fill='#4CC38A']"
    assert_selector "path[fill='#4FC3F7']"
    assert_selector "path[fill='#E0603F']"
    assert_selector "path[d='M0 56.0H404'][stroke-dasharray='5 4']"
  end
end
