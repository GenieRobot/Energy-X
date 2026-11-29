require "test_helper"

class Phone::OrdersControllerTest < ActionDispatch::IntegrationTest
  # minitest/mock is not bundled with Minitest 6: swap the adapter singleton method by hand.
  def with_adapter(mod, name, recorder)
    original = mod.method(name)
    mod.define_singleton_method(name, &recorder)
    yield
  ensure
    mod.define_singleton_method(name, &original)
  end

  setup do
    EnergyX::Seed.call
    EnergyX::Funding.ensure_demo_project!
    EnergyX::Funding.finish!(run: Run.find_by!(slug: "demo"))
    @calls = []
  end

  def order(offer_id: "pkg-home-150kwh", key: "bbbbbbbbbbbbbbbb", status: "completed")
    calls = @calls
    recorder = lambda do |**kw|
      calls << kw
      EnergyX::Providers::Result.new(mode: "simulated", status: status, route: "POST order", http_status: 201,
                                     reference: "JIN-1", detail: "Home evening 150 kWh", response: {})
    end
    with_adapter(EnergyX::Providers::Jinius, :order, recorder) do
      post "/phone/jinius/orders", params: { offer_id: offer_id, event_key: key }, as: :turbo_stream
    end
  end

  test "order creates one pack order of 150000 Wh and the lot lands in the detail" do
    order
    assert_response :success
    pack = PackOrder.find_by!(kind: "you")
    assert_equal 150_000, pack.wh_month
    state = Run.find_by!(slug: "demo").state
    assert_equal 150_000, state["ert"]
    assert state["pack_seeded"]
    assert_equal "Home evening 150 kWh · #{pack.lot_ref}", ProviderOperation.last.detail
    %w[phone-jinius-offers phone-log pool status-line].each do |t|
      assert_includes css_select("turbo-stream").map { |s| s["target"] }, t
    end
  end

  test "same event key orders once" do
    2.times { order }
    assert_equal 1, @calls.size
    assert_equal 1, PackOrder.where(kind: "you").count
  end

  test "every reserved offer is listed with its lot and reserving again adds energy" do
    order(offer_id: "pkg-home-150kwh", key: "o1")
    order(offer_id: "pkg-home-300kwh", key: "o2")
    order(offer_id: "pkg-home-150kwh", key: "o3")
    mine = EnergyX::ReadModel.call.dig("packs", "mine")
    assert_equal %w[pkg-home-150kwh pkg-home-300kwh pkg-home-150kwh], mine.map { |m| m["offer_id"] }
    assert_equal 3, PackOrder.where(kind: "you").count
    assert_equal 600_000, Run.find_by!(slug: "demo").state["ert"]
    texts = css_select("#phone-jinius-offers").text
    assert_includes texts, "Reserved · #{mine[2]['lot_ref']}"
    assert_includes texts, "Reserved · #{mine[1]['lot_ref']}"
    refute_includes texts, "Reserved · #{mine[0]['lot_ref']}"
  end

  test "failed order reserves nothing" do
    order(status: "failed")
    assert_equal 0, PackOrder.count
    assert_includes response.body, "Nothing reserved"
  end

  test "unknown offer is 422 without an operation" do
    order(offer_id: "nope")
    assert_response :unprocessable_entity
    assert_equal 0, ProviderOperation.count
  end
end
