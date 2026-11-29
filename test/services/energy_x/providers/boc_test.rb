require "test_helper"

class EnergyX::Providers::BocTest < ActiveSupport::TestCase
  Boc = EnergyX::Providers::Boc
  BocConsent = EnergyX::Providers::BocConsent
  FakeResponse = Struct.new(:code, :body, :to_hash)

  ENV_VALUES = {
    "ENERGY_X_BOC_MODE" => "live",
    "BOC_BASE_URL" => "https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/psd2",
    "BOC_SIGN_URL" => "https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/jwssignverifyapi/sign",
    "BOC_CLIENT_ID" => "demo-client-id",
    "BOC_CLIENT_SECRET" => "demo-client-secret",
    "BOC_TPP_ID" => "demo-tpp",
    "BOC_DEBTOR_ACCOUNT" => "DEMO-DEBTOR",
    "BOC_CREDITOR_ACCOUNT" => "DEMO-CREDITOR"
  }.freeze

  # Scripted connection: answers requests in order, records what was sent.
  class Script
    attr_reader :sent, :connections

    def initialize(steps)
      @steps = steps
      @sent = []
      @connections = 0
    end

    def http
      factory = lambda do |_host, _port, _ssl|
        @connections += 1
        Connection.new(self)
      end
      EnergyX::Providers::Http.new(allowed_hosts: Boc::HOSTS, connection_factory: factory)
    end

    def answer(req)
      @sent << req
      step = @steps.shift or raise "unexpected request #{req.method} #{req.path}"
      raise step if step.is_a?(Exception)

      status, body = step
      FakeResponse.new(status.to_s, body, {})
    end

    def paths = sent.map { |req| "#{req.method} #{URI(req.path).path}" }
  end

  class Connection
    attr_accessor :open_timeout, :read_timeout

    def initialize(script) = @script = script
    def started? = true
    def request(req) = @script.answer(req)
  end

  setup do
    @dir = Dir.mktmpdir
    BocConsent.path = File.join(@dir, "boc_prepared.json")
  end

  teardown do
    BocConsent.path = nil
    FileUtils.remove_entry(@dir)
  end

  def fixture(name) = file_fixture("energy_x/boc/#{name}.json").read

  def initiate_steps
    [ [ 200, fixture("token") ], [ 200, fixture("sign") ], [ 200, fixture("initiate") ] ]
  end

  def with_env(values = ENV_VALUES)
    saved = values.keys.index_with { |key| ENV[key] }
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    saved.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def entry(id: "DEMO-PAY-000001", amount_cents: 25_000, expires_at: 1.hour.from_now)
    { "payment_id" => id, "amount_cents" => amount_cents, "created_at" => Time.current.iso8601, "state" => "approved",
      "user_token" => "DEMO-USER-TOKEN-#{id}", "expires_at" => expires_at.iso8601 }
  end

  def prepare_file(*entries, **options)
    File.write(BocConsent.path, JSON.generate(entries.presence || [ entry(**options) ]))
  end

  def stored_ids = JSON.parse(File.read(BocConsent.path)).map { |item| item["payment_id"] }

  def pay_live(script, amount_cents: 25_000)
    with_env do
      Boc.pay(amount_cents: amount_cents, end_to_end_id: "evt-0001", details: "Energy X EX-01-B", http: script.http)
    end
  end

  test "simulated mode returns a completed result and makes no connection" do
    script = Script.new([])
    with_env("ENERGY_X_BOC_MODE" => nil) do
      result = Boc.pay(amount_cents: 25_000, end_to_end_id: "evt-0001", details: "Energy X EX-01-B", http: script.http)
      assert_equal "simulated", result.mode
      assert_equal "completed", result.status
      assert_equal "POST /v1/payments", result.route
      assert_equal 25_000, result.amount_cents
      assert_match(/\Asim-pay-\d{6}\z/, result.reference)
    end
    assert_equal 0, script.connections
  end

  test "a missing variable falls back to simulated" do
    with_env(ENV_VALUES.merge("BOC_TPP_ID" => nil)) do
      assert_equal "simulated", Boc.pay(amount_cents: 100, end_to_end_id: "e", details: "d", http: Script.new([]).http).mode
    end
  end

  test "an approved prepared payment is executed with the user token and removed from the store" do
    prepare_file
    script = Script.new([ [ 200, fixture("execute") ] ])
    result = pay_live(script)

    assert_equal [ "POST /df-boc-org-sb/sb/psd2/v1/payments/DEMO-PAY-000001/execute" ], script.paths
    assert_equal "Bearer DEMO-USER-TOKEN-DEMO-PAY-000001", script.sent.first["authorization"]
    assert_equal "live", result.mode
    assert_equal "completed", result.status
    assert_equal "POST /v1/payments/{id}/execute", result.route
    assert_equal 200, result.http_status
    assert_equal "DEMO-REF-000001", result.reference
    assert_equal 25_000, result.amount_cents
    assert_equal({ "status_code" => "CPLT", "payment_id" => "DEMO-PAY-000001", "ref_number" => "DEMO-REF-000001" }, result.response)
    assert_empty stored_ids
  end

  test "execute timeout is unknown with the payment id, not retried, and the payment is not executed again" do
    prepare_file
    script = Script.new([ Net::ReadTimeout.new ])
    result = pay_live(script)
    assert_equal "unknown", result.status
    assert_equal "DEMO-PAY-000001", result.reference
    assert_equal 1, script.sent.size
    assert_empty stored_ids

    again = Script.new(initiate_steps)
    assert_equal "pending", pay_live(again).status
    assert_not_includes again.paths.join, "execute"
  end

  test "execute answering 400 is refused" do
    prepare_file
    result = pay_live(Script.new([ [ 400, '{"code":"400"}' ] ]))
    assert_equal "refused", result.status
    assert_equal 400, result.http_status
  end

  test "without a prepared payment it signs and initiates and reports pending" do
    script = Script.new(initiate_steps)
    result = pay_live(script)

    assert_equal [ "POST /df-boc-org-sb/sb/psd2/oauth2/token", "POST /df-boc-org-sb/sb/jwssignverifyapi/sign",
                   "POST /df-boc-org-sb/sb/psd2/v1/payments/initiate" ], script.paths
    token, sign, initiate = script.sent
    assert_equal "client_credentials", URI.decode_www_form(token.body).to_h["grant_type"]
    assert_includes sign.body, '"amount":250.00'
    signed = JSON.parse(sign.body)
    assert_equal "DEMO-DEBTOR", signed["debtor"]["accountId"]
    assert_equal({ "bankId" => "BCYPCY2N", "accountId" => "DEMO-CREDITOR" }, signed["creditor"])
    assert_equal "evt-0001", signed["endToEndId"]
    assert_equal "Energy X EX-01-B", signed["paymentDetails"]
    assert_equal "demo-tpp", sign["tppId"]
    assert_equal JSON.parse(fixture("sign")), JSON.parse(initiate.body)
    assert_equal "Bearer DEMO-ACCESS-TOKEN", initiate["authorization"]
    %w[journeyId timeStamp loginTimeStamp customerDevice customerIp customerSessionId].each do |name|
      assert initiate[name].present?, name
    end

    assert_equal "pending", result.status
    assert_equal "POST /v1/payments/initiate", result.route
    assert_equal "DEMO-PAY-000001", result.reference
    assert_includes result.detail, "bank approval outstanding"
  end

  test "a prepared payment for another amount is not executed" do
    prepare_file(amount_cents: 5_000)
    script = Script.new(initiate_steps)
    assert_equal "pending", pay_live(script).status
    assert_not_includes script.paths.join, "execute"
    assert_equal [ "DEMO-PAY-000001" ], stored_ids
  end

  test "two prepared payments of the same amount are executed once each by two consecutive pays" do
    prepare_file(entry(id: "PAY-A"), entry(id: "PAY-B"))
    first = Script.new([ [ 200, fixture("execute") ] ])
    second = Script.new([ [ 200, fixture("execute") ] ])
    assert_equal "completed", pay_live(first).status
    assert_equal [ "POST /df-boc-org-sb/sb/psd2/v1/payments/PAY-A/execute" ], first.paths
    assert_equal [ "PAY-B" ], stored_ids
    assert_equal "completed", pay_live(second).status
    assert_equal [ "POST /df-boc-org-sb/sb/psd2/v1/payments/PAY-B/execute" ], second.paths

    third = Script.new(initiate_steps)
    assert_equal "pending", pay_live(third).status
    assert_not_includes third.paths.join, "execute"
    assert_empty stored_ids
  end

  test "the entry with the requested amount is picked and the others stay" do
    prepare_file(entry(id: "PAY-50", amount_cents: 5_000), entry(id: "PAY-250"), entry(id: "PAY-1000", amount_cents: 100_000))
    script = Script.new([ [ 200, fixture("execute") ] ])
    assert_equal "completed", pay_live(script, amount_cents: 25_000).status
    assert_equal [ "POST /df-boc-org-sb/sb/psd2/v1/payments/PAY-250/execute" ], script.paths
    assert_equal %w[PAY-50 PAY-1000], stored_ids
  end

  test "expired and not yet approved entries are skipped" do
    prepare_file(entry(id: "OLD", expires_at: 1.minute.ago),
                 { "payment_id" => "OPEN", "amount_cents" => 25_000, "state" => "initiated" }, entry(id: "GOOD"))
    script = Script.new([ [ 200, fixture("execute") ] ])
    assert_equal "completed", pay_live(script).status
    assert_equal [ "POST /df-boc-org-sb/sb/psd2/v1/payments/GOOD/execute" ], script.paths
    assert_equal %w[OLD OPEN], stored_ids
  end

  test "the old single-object file is read as one entry" do
    File.write(BocConsent.path, JSON.generate("payment_id" => "OLD-PAY", "amount_cents" => 25_000,
                                              "prepared_at" => Time.current.iso8601, "user_token" => "OLD-TOKEN",
                                              "expires_at" => 1.hour.from_now.iso8601))
    script = Script.new([ [ 200, fixture("execute") ] ])
    assert_equal "completed", pay_live(script).status
    assert_equal "Bearer OLD-TOKEN", script.sent.first["authorization"]
  end

  test "an expired user token is not used" do
    prepare_file(expires_at: 1.minute.ago)
    script = Script.new(initiate_steps)
    assert_equal "pending", pay_live(script).status
    assert_not_includes script.paths.join, "execute"
  end

  test "initiate answering 400 is refused; a token failure is failed" do
    refused = pay_live(Script.new(initiate_steps.first(2) + [ [ 400, "{}" ] ]))
    assert_equal "refused", refused.status
    assert_equal 400, refused.http_status
    assert_equal "failed", pay_live(Script.new([ [ 401, "{}" ] ])).status
    assert_equal "failed", pay_live(Script.new([ Net::ReadTimeout.new ])).status
  end

  test "initiate timeout is unknown" do
    assert_equal "unknown", pay_live(Script.new(initiate_steps.first(2) + [ Net::ReadTimeout.new ])).status
  end

  test "no secret, token or account number in the result or the log" do
    log = StringIO.new
    previous = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log)
    prepare_file
    results = [ pay_live(Script.new([ [ 200, fixture("execute") ] ])), pay_live(Script.new(initiate_steps)) ]
    output = log.string + results.map { |result| result.to_h.to_json }.join
    assert_includes log.string, "boc"
    %w[demo-client-secret demo-client-id DEMO-ACCESS-TOKEN DEMO-USER-TOKEN DEMO-DEBTOR DEMO-CREDITOR DEMO-SIGNATURE].each do |secret|
      assert_not_includes output, secret
    end
  ensure
    Rails.logger = previous
  end
end
