require "test_helper"

class LedgerSlideComponentTest < ViewComponent::TestCase
  def fixture_hash
    JSON.parse(file_fixture("energy_x/snapshot.json").read)
  end

  def render_ledger(hash = fixture_hash)
    render_inline(LedgerSlideComponent.new(snapshot: EnergyX::Snapshot.new(hash)))
  end

  test "renders the ledger root with three columns" do
    render_ledger

    assert_selector "div#ledger", count: 1
    assert_selector "div#ledger > div", count: 3
  end

  test "left column reads the live income from the snapshot" do
    render_ledger

    assert_text "What the battery earned · live"
    assert_text "1.8 container-days so far · costs pro rata from the central plan"
    assert_text "6.77 MWh"
    assert_text "€974"
    assert_text "Operation & maintenance"
    assert_no_text "O&M (3%"
    assert_text "−€124"
    assert_text "To investors"
    assert_text "€566"
    assert_text "Ελένη’s share · 250 tokens"
    assert_text "€0.14"
    assert_text "Simulated sunny days fill the battery every day"
  end

  test "revenue share row switches its text on zero" do
    hash = fixture_hash
    hash["income"]["share_cents"] = 0
    render_ledger(hash)

    assert_text "Energy X revenue share · €0, investors below 5% IRR"
    assert_no_text "Energy X revenue share (investors above 5% IRR)"
  end

  test "middle column lists the nine central plan rows from config" do
    render_ledger

    assert_text "Per container per year · central plan"
    assert_text "Energy sold (MWh)"
    assert_text "1,094"
    assert_text "Investor IRR"
    assert_text "7.6%"
    assert_text "Energy X takes its 8% revenue share only above a 5% investor IRR."
  end

  test "right column shows audit records with seq and hash prefix" do
    render_ledger

    assert_text "Proof on chain"
    assert_text "Anchor"
    assert_text "#88"
    assert_text "Ledger events 20:00–21:00 · digest 5f0c2a91d3e7"
    assert_text "#87"
    assert_text "a3f1"
  end

  test "three checks read OK" do
    render_ledger

    assert_text "Stored energy conserved"
    assert_text "Hash chain intact"
    assert_selector "span", text: "OK", count: 3
    assert_no_text "FAIL"
  end

  test "a failing check reads FAIL" do
    hash = fixture_hash
    hash["checks"][1]["ok"] = false
    render_ledger(hash)

    assert_selector "span", text: "FAIL", count: 1
    assert_selector "span", text: "OK", count: 2
  end

  test "four provider chips show their modes" do
    render_ledger

    assert_text "Bank of Cyprus · LIVE SANDBOX"
    assert_text "Jinius · SIMULATED"
    assert_text "Nokia IOC · SIMULATED"
    assert_text "EVM (Anvil) · LIVE SANDBOX"
  end
end
