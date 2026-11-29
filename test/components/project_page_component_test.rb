require "test_helper"

class ProjectPageComponentTest < ViewComponent::TestCase
  def fixture_hash
    JSON.parse(file_fixture("energy_x/snapshot.json").read)
  end

  def render_with(hash)
    render_inline(ProjectPageComponent.new(snapshot: EnergyX::Snapshot.new(hash)))
  end

  def unseeded_hash
    hash = fixture_hash
    hash["project"].merge!(
      "status" => "funding", "seeded" => false, "pct" => 0,
      "raised_cents" => 0, "holders" => 0, "feed" => []
    )
    hash["api"]["boc"] = nil
    hash
  end

  test "renders the live project from the fixture" do
    render_with(fixture_hash)

    assert_selector "#project-page[data-project-status='live']"
    assert_selector "#project-page", text: "PUBLIC"
    assert_selector "#project-page", text: "Solar-side battery · Next to PV plant 1"
    assert_selector "#project-page", text: "ERC-1155 · EX-01-B"
    assert_selector "#project-page", text: "100%"
    assert_selector "#project-page", text: "of €1,000,000 · 23 holders"
    assert_selector "#project-page", text: "Funded · ERC-1155 tokens minted · asset live"
    assert_selector "#project-page", text: "BANK OF CYPRUS API · LAST RESPONSE"
    assert_selector "#project-page", text: "LIVE SANDBOX"
    assert_selector "#project-page", text: "201 Created · payment DEMO-PAY-0001 · €250.00 · confirmed · 250 tokens minted"
  end

  test "renders the feed rows with audit sequence and hash" do
    render_with(fixture_hash)

    assert_selector "#project-page", text: "#57 9c41d2aa"
    assert_selector "#project-page", text: "#35 04be77f1"
    assert_selector "#project-page", text: "institution"
    assert_selector "#project-page", text: "you"
  end

  test "unseeded funding project shows zero percent, waiting status and no badge" do
    render_with(unseeded_hash)

    assert_selector "#project-page[data-project-status='funding']"
    assert_selector "#project-page", text: "0%"
    assert_selector "#project-page", text: "Open · waiting for the first investor"
    assert_selector "#project-page", text: "no request yet · waiting for the first payment from the phone"
    assert_no_selector "#project-page", text: "LIVE SANDBOX"
    assert_no_selector "#project-page", text: "SIMULATED"
  end

  test "seeded funding project shows the custody status" do
    hash = unseeded_hash
    hash["project"]["seeded"] = true
    render_with(hash)

    assert_selector "#project-page", text: "Funding · money held in custody at Bank of Cyprus until the goal is met"
  end

  test "project without a create shows the admin hint" do
    hash = unseeded_hash
    hash["project"]["status"] = "none"
    render_with(hash)

    assert_selector "#project-page[data-project-status='none']"
    assert_selector "#project-page", text: "Create a project in the admin view first"
  end

  test "a non-completed provider result shows its status and error in red" do
    hash = fixture_hash
    hash["project"]["status"] = "funding"
    hash["api"]["boc"] = hash["api"]["boc"].merge("status" => "refused", "error" => "consent expired", "http_status" => 403)
    render_with(hash)

    assert_selector "#project-page", text: "refused · consent expired"
    assert_selector "#project-page [style*='color:#FFB59E']", text: "refused · consent expired"
  end
end
