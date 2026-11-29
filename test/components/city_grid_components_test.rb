require "test_helper"

class CityGridComponentsTest < ViewComponent::TestCase
  def fixture_hash
    JSON.parse(file_fixture("energy_x/snapshot.json").read)
  end

  def snapshot(overrides = {})
    EnergyX::Snapshot.new(fixture_hash.merge(overrides))
  end

  def blackout(phase, support_wh: 0)
    { "phase" => phase, "support_wh" => support_wh }
  end

  test "city slide renders the fixture values" do
    fragment = render_inline(CitySlideComponent.new(snapshot: snapshot))

    city = fragment.at_css("#city")
    assert city
    assert_includes city.text, "BONUS"
    assert_includes city.text, "77%"
    assert_includes city.text, "93"
    assert_includes city.text, "505"
    assert_includes city.text, "239"
    assert_includes city.text, "€43,769"
    assert_includes city.text, "155"
    assert_includes city.text, "Presence profile is modelled"
    assert_includes city.text, "Modelled district of 120 kW streetlights"
  end

  test "city slide shows the Nicosia sensor reading with its mode when the reading is present" do
    nokia = { "mode" => "live", "detail" => "traffic count 12", "status" => "completed" }
    fragment = render_inline(CitySlideComponent.new(snapshot: snapshot("api" => fixture_hash["api"].merge("nokia" => nokia))))

    text = fragment.at_css("#city").text
    assert_includes text, "Nicosia sensor · traffic count 12"
    assert_includes text, "LIVE SANDBOX"
    refute_includes text, "Presence profile is modelled"
  end

  test "grid slide in phase none shows GRID NORMAL and an enabled button posting to /run/blackout" do
    fragment = render_inline(GridSlideComponent.new(snapshot: snapshot))

    grid = fragment.at_css("#grid")
    assert_equal "none", grid["data-blackout-phase"]
    assert_includes grid.text, "GRID NORMAL"
    assert_includes grid.text, "Simulate grid failure"

    form = grid.at_css("form")
    assert_equal "/run/blackout", form["action"]
    button = grid.at_css("button")
    assert_equal "Simulate grid failure", button.text.strip
    assert_nil button["disabled"]
  end

  test "grid slide in phase fault shows GRID FAULT and a disabled button" do
    fragment = render_inline(GridSlideComponent.new(snapshot: snapshot("blackout" => blackout("fault"))))

    grid = fragment.at_css("#grid")
    assert_equal "fault", grid["data-blackout-phase"]
    assert_includes grid.text, "GRID FAULT"
    assert_includes grid.text, "line failure · supply lost"
    button = grid.at_css("button")
    assert_equal "Fault in progress", button.text.strip
    assert button.has_attribute?("disabled")
  end

  test "grid slide in phase restore shows restoring and a disabled button" do
    snap = snapshot("blackout" => blackout("restore", support_wh: 136_140), "now" => fixture_hash["now"].merge("support_wh" => 90_000))
    fragment = render_inline(GridSlideComponent.new(snapshot: snap))

    grid = fragment.at_css("#grid")
    assert_includes grid.text, "BATTERIES RESTORING"
    assert_includes grid.text, "0.36 MW to the grid"
    assert_includes grid.text, "136 kWh so far"
    button = grid.at_css("button")
    assert_equal "Restoring…", button.text.strip
    assert button.has_attribute?("disabled")
  end

  test "grid slide in phase done shows SUPPLY RESTORED with kWh delivered" do
    fragment = render_inline(GridSlideComponent.new(snapshot: snapshot("blackout" => blackout("done", support_wh: 136_140))))

    grid = fragment.at_css("#grid")
    assert_equal "done", grid["data-blackout-phase"]
    assert_includes grid.text, "SUPPLY RESTORED"
    assert_includes grid.text, "136 kWh delivered from storage"
    button = grid.at_css("button")
    assert_equal "Simulate grid failure", button.text.strip
    assert_nil button["disabled"]
  end
end
