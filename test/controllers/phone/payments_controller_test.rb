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

  test "taps on a live project call the bank and take tokens over from the crowd" do
    EnergyX::Funding.finish!(run: Run.find_by!(slug: "demo"))
    project = EnergyX::Funding.focus_project
    crowd = -> { project.contributions.where.not(kind: "you").sum(:amount_cents) }
    before = crowd.call
    pay(key: "t1", amount: 250)
    pay(key: "t2", amount: 1000)
    assert_equal 2, @calls.size
    assert_equal [ 25_000, 100_000 ], @calls.map { |c| c[:amount_cents] }
    assert_equal [ 25_000, 100_000 ], Contribution.where(kind: "you").order(:id).pluck(:amount_cents)
    assert_equal project.goal_cents, project.reload.raised_cents
    assert_equal "live", project.status
    assert_equal before - 125_000, crowd.call
    assert_equal project.raised_cents, project.contributions.sum(:amount_cents)
    assert_equal 1250, EnergyX::ReadModel.call.dig("eleni", "tokens")
    assert_includes response.body, "Confirmed"
    refute_includes response.body, "Declined"
    assert_includes AuditRecord.order(:seq).last.text, "allocation taken over from the crowd"
  end

  test "several taps are separate payments and add exactly the tapped tokens" do
    pay(key: "k1", amount: 50)
    pay(key: "k2", amount: 250)
    pay(key: "k3", amount: 1000)
    assert_equal 3, @calls.size
    assert_equal [5_000, 25_000, 100_000], Contribution.where(kind: "you").order(:id).pluck(:amount_cents)
    assert_equal 1300, EnergyX::ReadModel.call.dig("eleni", "tokens")
    assert_equal 130_000, EnergyX::Funding.focus_project.raised_cents
    assert_includes response.body, "1,300 tokens"
    assert_includes targets, "pool"
  end

  test "last payment above the remaining amount is taken in full" do
    project = EnergyX::Funding.focus_project
    project.contributions.create!(who: "Crowd", kind: "citizen", amount_cents: project.goal_cents - 12_000, wallet: "0x0")
    project.update!(raised_cents: project.goal_cents - 12_000, seeded: true)
    pay
    assert_equal [ 25_000 ], @calls.map { |c| c[:amount_cents] }
    assert_equal [ 25_000 ], Contribution.where(kind: "you").pluck(:amount_cents)
    assert_equal project.goal_cents, project.reload.raised_cents
    assert_equal project.goal_cents, project.contributions.sum(:amount_cents)
    assert_equal "live", project.status
    assert_includes response.body, "Confirmed"
  end

  test "pending refused and failed results write nothing and keep the form usable" do
    %w[pending refused failed].each_with_index do |status, i|
      pay(key: "np#{i}", status: status)
      assert_equal 0, Contribution.where(kind: "you").count
      assert_includes response.body, "Not completed · #{status}"
      assert_includes response.body, "HTTP 201"
      assert_includes response.body, "SIMULATED"
      assert_includes response.body, %(name="amount_eur" value="250")
    end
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
