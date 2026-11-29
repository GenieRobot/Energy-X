require "test_helper"

class HudComponentTest < ViewComponent::TestCase
  SNAPSHOT_PATH = Rails.root.join("test/fixtures/files/energy_x/snapshot.json")

  setup do
    @snapshot = EnergyX::Snapshot.new(JSON.parse(File.read(SNAPSHOT_PATH)))
  end

  test "renders the hud root with step index, minute and units from the snapshot" do
    render_inline(HudComponent.new(snapshot: @snapshot))

    assert_selector "div#hud[style='display:contents']"
    assert_selector "div#hud[data-step-index='373']"
    assert_selector "div#hud[data-minute='1275']"
    assert_selector "div#hud[data-units='1']"
  end

  test "shows the five tile labels and the fixture values" do
    render_inline(HudComponent.new(snapshot: @snapshot))

    assert_text "SOLAR NOW"
    assert_text "STORED TODAY"
    assert_text "CURTAILED TODAY"
    assert_text "DEMAND SERVED"
    assert_text "PRICE INDEX"

    assert_text "0.00 MW"
    assert_text "5.00 MWh"
    assert_text "7.46 MWh"
    assert_text "0.73 MW"
    assert_text "156 modelled"
  end

  test "shows the logo with live and funding counts, the simulation badge and the clock" do
    render_inline(HudComponent.new(snapshot: @snapshot))

    assert_selector "img[aria-label='Energy X']"
    assert_text "#{@snapshot.dig("projects", "live")} live · #{@snapshot.dig("projects", "funding")} funding"
    assert_text "SIMULATION"
    assert_text "21:15"
    assert_text "Day 4 · discharging"
  end
end
