require "test_helper"

class Phone::PaymentsControllerTest < ActionDispatch::IntegrationTest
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
    @calls = []
  end

  def result(status: "completed", mode: "simulated", **extra)
    EnergyX::Providers::Result.new(mode: mode, status: status, route: "POST /v1/payments", http_status: 201,
                                   reference: "PAY-1", response: {}, **extra)
  end

  def pay(key: "aaaaaaaaaaaaaaaa", amount: 250, **opts)
    calls = @calls
    canned = result(**opts)
    recorder = ->(**kw) { calls << kw; canned }
    with_adapter(EnergyX::Providers::Boc, :pay, recorder) do
      post "/phone/boc/payments", params: { amount_eur: amount, event_key: key }, as: :turbo_stream
    end
  end

  def targets = css_select("turbo-stream").map { |s| s["target"] || s["targets"] }

  test "completed payment creates one operation and one contribution and streams four targets" do
    pay
    assert_response :success
    assert_equal 1, ProviderOperation.where(provider: "boc", status: "completed").count
    assert_equal [25_000], Contribution.where(kind: "you").pluck(:amount_cents)
    assert EnergyX::Funding.focus_project.reload.seeded
    %w[phone-boc-result phone-log project-page status-line].each { |t| assert_includes targets, t }
    assert_includes response.body, "SIMULATED"
  end

  test "live mode shows LIVE SANDBOX" do
    pay(mode: "live")
    assert_includes response.body, "LIVE SANDBOX"
  end

  test "same event key does not call the provider or contribute twice" do
    2.times { pay }
    assert_equal 1, @calls.size
    assert_equal 1, ProviderOperation.count
    assert_equal 1, Contribution.where(kind: "you").count
  end

  test "payment on a live project is declined without a provider call" do
    EnergyX::Funding.finish!(run: Run.find_by!(slug: "demo"))
    pay
    assert_empty @calls
    assert_equal 0, ProviderOperation.count
    assert_includes response.body, "Declined · amount would exceed the project target"
  end

  test "unknown status makes no contribution and shows the pending text" do
    pay(status: "unknown", reference: nil)
    assert_equal 0, Contribution.where(kind: "you").count
    assert_includes response.body, "pending — check before retrying"
  end

  test "invalid amount is rejected" do
    pay(amount: 7)
    assert_response :unprocessable_entity
    assert_empty @calls
  end
end
