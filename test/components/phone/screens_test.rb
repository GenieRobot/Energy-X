require "test_helper"

module Phone
  class ScreensTest < ViewComponent::TestCase
    def snapshot
      EnergyX::Snapshot.new(JSON.parse(file_fixture("energy_x/snapshot.json").read))
    end

    def snapshot_without_boc
      data = JSON.parse(file_fixture("energy_x/snapshot.json").read)
      data["api"]["boc"] = nil
      EnergyX::Snapshot.new(data)
    end

    def boc_keys
      { event_key: "a1b2c3d4e5f60708" }
    end

    def jinius_keys
      {
        "pkg-home-150kwh" => "1111111111111111",
        "pkg-home-300kwh" => "2222222222222222",
        "pkg-biz-1mwh" => "3333333333333333"
      }
    end

    # Home

    test "home screen icon buttons have accessible names and open their app" do
      rendered = render_inline(HomeScreenComponent.new)

      boc = rendered.at_css("button[aria-label='Open the BoC-style investing mock app']")
      jinius = rendered.at_css("button[aria-label='Open the Jinius-style marketplace mock app']")

      assert boc, "BoC icon button missing"
      assert jinius, "Jinius icon button missing"
      assert_equal "phone#app", boc["data-action"]
      assert_equal "phone#app", jinius["data-action"]
      assert_includes rendered.text, "Ελένη’s phone"
      assert_includes rendered.text, "Every tap sends a request to the Bank of Cyprus or Jinius API, and the response updates the Energy X app."
    end

    # BoC

    test "BoC screen renders only the three amount buttons" do
      rendered = render_inline(BocScreenComponent.new(snapshot: snapshot, event_key: boc_keys[:event_key]))

      buttons = rendered.css("form button[type=submit][name='amount_eur']")
      assert_equal %w[50 250 1000], buttons.map { |b| b["value"] }
      assert_equal [ "€50", "€250", "€1,000" ], buttons.map { |b| b.text.strip }
      assert_equal 3, rendered.css("form button, form input[type=submit]").size
      assert_empty rendered.css("input[type=radio]")
    end

    test "BoC form posts to the payments route with the event key" do
      rendered = render_inline(BocScreenComponent.new(snapshot: snapshot, event_key: boc_keys[:event_key]))

      form = rendered.at_css("form[action='/phone/boc/payments']")
      assert form, "payments form missing"
      hidden = form.at_css("input[type=hidden][name='event_key']")
      assert_equal boc_keys[:event_key], hidden["value"]
      form.css("button[type=submit]").each do |button|
        assert_equal "Sending…", button["data-turbo-submits-with"]
        assert_includes button["class"].split, "ph-key"
      end
    end

    test "BoC screen shows the project progress block" do
      rendered = render_inline(BocScreenComponent.new(snapshot: snapshot, event_key: boc_keys[:event_key]))

      progress = rendered.at_css("#phone-boc-progress")
      assert progress, "progress block missing"
      assert_includes progress.text, snapshot.dig("project", "name")
      assert_includes progress.text, snapshot.dig("project", "code")
      assert_includes progress.text, "100% funded"
    end

    test "BoC screen shows the mock app line and the mode badge" do
      rendered = render_inline(BocScreenComponent.new(snapshot: snapshot, event_key: boc_keys[:event_key]))

      assert_includes rendered.text, "Mock app · requests go to the Bank of Cyprus API · Ελένη (demo)"
      assert_includes rendered.text, "LIVE SANDBOX"
    end

    test "BoC result card reads Confirmed with the fixture reference" do
      rendered = render_inline(BocScreenComponent.new(snapshot: snapshot, event_key: boc_keys[:event_key]))

      result = rendered.at_css("#phone-boc-result")
      assert result, "result container missing"
      assert_includes result.text, "Confirmed · €250 · DEMO-PAY-0001"
      assert_includes result.text, "250 tokens minted to your wallet"
    end

    test "BoC screen without an API result has no badge and no result card" do
      rendered = render_inline(BocScreenComponent.new(snapshot: snapshot_without_boc, event_key: boc_keys[:event_key]))

      refute_includes rendered.text, "LIVE SANDBOX"
      refute_includes rendered.text, "SIMULATED"
      assert_equal "", rendered.at_css("#phone-boc-result").text.strip
      refute_includes rendered.text, "DEMO-PAY-0001"
    end

    # Jinius

    test "Jinius screen renders three reserve forms with distinct event keys" do
      rendered = render_inline(JiniusScreenComponent.new(snapshot: snapshot, event_keys: jinius_keys))

      forms = rendered.css("form[action='/phone/jinius/orders']")
      assert_equal 3, forms.size
      offer_ids = forms.map { |f| f.at_css("input[name='offer_id']")["value"] }
      assert_equal %w[pkg-home-150kwh pkg-home-300kwh pkg-biz-1mwh], offer_ids
      keys = forms.map { |f| f.at_css("input[name='event_key']")["value"] }
      assert_equal 3, keys.uniq.size
    end

    test "Jinius screen names the offers and shows the mock app line and the mode badge" do
      rendered = render_inline(JiniusScreenComponent.new(snapshot: snapshot, event_keys: jinius_keys))

      assert_includes rendered.text, "Mock app · requests go to the Jinius API · Energy X EnergyPass"
      assert_includes rendered.text, "Home evening"
      assert_includes rendered.text, "Home plus"
      assert_includes rendered.text, "Business"
      assert_includes rendered.text, "€0 now · market price for what you use · unused part refundable"
      assert_includes rendered.text, "SIMULATED"
    end

    test "Jinius screen tags the reserved offer with its lot and reads Reserve again" do
      rendered = render_inline(JiniusScreenComponent.new(snapshot: snapshot, event_keys: jinius_keys))

      assert_includes rendered.at_css("#phone-jinius-offers").text, "Reserved · lot-000002"
      assert_includes rendered.text, "Reserve again"
    end

    test "Jinius screen shows the reserved energy from the fixture" do
      rendered = render_inline(JiniusScreenComponent.new(snapshot: snapshot, event_keys: jinius_keys))

      assert_includes rendered.text, "Your reserved energy"
      assert_includes rendered.text, "143 kWh"
    end

    # Log

    test "log strip is red when not ok" do
      rendered = render_inline(LogComponent.new(line1: "Declined · no open project", line2: "Nothing reserved", ok: false))

      log = rendered.at_css("#phone-log")
      assert_includes log["style"], "#FFB59E"
      assert_includes log.text, "Declined · no open project"
      assert_includes log.text, "Nothing reserved"
    end

    test "log strip is not red when ok" do
      rendered = render_inline(LogComponent.new(line1: "POST Bank of Cyprus API", line2: "payment DEMO-PAY-0001", ok: true))

      log = rendered.at_css("#phone-log")
      refute_includes log["style"], "#FFB59E"
    end
  end
end
