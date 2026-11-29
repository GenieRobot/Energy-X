require "test_helper"

class Phone::OrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    EnergyX::Seed.call
    @calls = []
  end

  def order(offer_id: "pkg-home-150kwh", key: "bbbbbbbbbbbbbbbb", status: "completed")
    recorder = lambda do |**kw|
      @calls << kw
      EnergyX::Providers::Result.new(mode: "simulated", status: status, route: "POST order", http_status: 201,
                                     reference: "JIN-1", detail: "Home evening 150 kWh", response: {})
    end
    EnergyX::Providers::Jinius.stub(:order, recorder) do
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
