require "test_helper"

class PoolComponentTest < ViewComponent::TestCase
  def snapshot_hash
    JSON.parse(file_fixture("energy_x/snapshot.json").read)
  end

  def render_pool(hash = snapshot_hash)
    render_inline(PoolComponent.new(snapshot: EnergyX::Snapshot.new(hash)))
  end

  test "renders the root element with id pool" do
    rendered = render_pool
    assert_equal 1, rendered.css("#pool").size
  end

  test "lists the six today tiles in order with fixture values" do
    rendered = render_pool
    tiles = rendered.css("div").select { |d| d["style"].to_s.include?("padding:8px;border-radius:6px") }
    assert_equal [
      "Stored 5.00",
      "Curtailed 7.46",
      "Unmet 0.00",
      "Streetlights 0.54",
      "EnergyPass 2.11",
      "To grid 0.53"
    ], tiles.map { |t| t.text.squish }
  end

  test "ring dash is stored over capacity above floor times 305.4" do
    rendered = render_pool
    ring = rendered.css("circle[stroke='#3FD0C9']").first
    # 2229686 / (5000000 - 500000) * 305.4 = 151.3
    assert_equal "151.3 339.3", ring["stroke-dasharray"]
    assert_includes rendered.text, "54%"
  end

  test "jinius box shows the fixture reference and SIMULATED" do
    rendered = render_pool
    assert_includes rendered.text, "JINIUS API · LAST RESPONSE"
    assert_includes rendered.text, "SIMULATED"
    assert_includes rendered.text, "ord-000002"
    assert_includes rendered.text, "EnergyPass reserved · 402 customers · 90.0 MWh a month"
  end

  test "jinius box shows the waiting text and no badge when api.jinius is nil" do
    hash = snapshot_hash
    hash["api"]["jinius"] = nil
    rendered = render_pool(hash)
    assert_includes rendered.text, "no request yet · reserve a pack on the phone"
    assert_not_includes rendered.text, "SIMULATED"
  end
end
