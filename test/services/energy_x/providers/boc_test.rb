require "test_helper"

class EnergyX::Providers::BocTest < ActiveSupport::TestCase
  Boc = EnergyX::Providers::Boc
  FakeResponse = Struct.new(:code, :body, :to_hash)

  ENV_VALUES = {
    "ENERGY_X_BOC_MODE" => "live",
    "BOC_BASE_URL" => "https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/psd2",
    "BOC_SIGN_URL" => "https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/jwssignverifyapi/sign",
    "BOC_CLIENT_ID" => "demo-client-id",
    "BOC_CLIENT_SECRET" => "demo-client-secret",
    "BOC_TPP_ID" => "demo-tpp",
    "BOC_SUBSCRIPTION_ID" => "DEMO-SUB-1",
    "BOC_DEBTOR_ACCOUNT" => "DEMO-DEBTOR",
    "BOC_CREDITOR_ACCOUNT" => "DEMO-CREDITOR",
    "BOC_AUTH_CODE" => "000000"
  }.freeze

  # Scripted connection: answers requests in order, records what was sent.
  class Script
    attr_reader :sent, :connections

    def initialize(steps)
      @steps = steps
      @sent = []
      @connections = 0
    end

    def factory
      lambda do |_host, _port, _ssl|
        @connections += 1
        Connection.new(self)
      end
    end

    def answer(req)
      @sent << req
      step = @steps.shift or raise "unexpected request #{req.method} #{req.path}"
      raise step if step.is_a?(Exception)

      status, body = step
      FakeResponse.new(status.to_s, body, {})
    end
  end

  class Connection
    attr_accessor :open_timeout, :read_timeout

    def initialize(script) = @script = script
    def started? = true
    def request(req) = @script.answer(req)
  end

  def fixture(name) = file_fixture("energy_x/boc/#{name}.json").read

  def happy_steps(status: fixture("status"))
    [ [ 200, fixture("token") ], [ 200, fixture("sign") ], [ 201, fixture("create") ],
     [ 200, fixture("authorize") ], [ 200, status ] ]
  end

  def with_env(values = ENV_VALUES)
    saved = values.keys.index_with { |key| ENV[key] }
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    saved.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def pay_live(script, amount_cents: 25_000)
    http = EnergyX::Providers::Http.new(allowed_hosts: Boc::HOSTS, connection_factory: script.factory)
    with_env do
      Boc.pay(amount_cents: amount_cents, end_to_end_id: "evt-0001", details: "Energy X EX-01-B",
              http: http, wait: ->(_seconds) { })
    end
  end

  def status_with(**changes)
    body = JSON.parse(fixture("status"))
    body["status"]["code"] = changes[:code] if changes[:code]
    body["transactionAmount"]["amount"] = changes[:amount] if changes[:amount]
    JSON.generate(body)
  end

  test "simulated mode returns a completed result and makes no connection" do
    script = Script.new([])
    http = EnergyX::Providers::Http.new(allowed_hosts: Boc::HOSTS, connection_factory: script.factory)
    with_env("ENERGY_X_BOC_MODE" => nil) do
      result = Boc.pay(amount_cents: 25_000, end_to_end_id: "evt-0001", details: "Energy X EX-01-B", http: http)
      assert_equal "simulated", result.mode
      assert_equal "completed", result.status
      assert_equal "POST /v1/payments", result.route
      assert_equal 25_000, result.amount_cents
      assert_match(/\Asim-pay-\d{6}\z/, result.reference)
    end
    assert_equal 0, script.connections
  end

  test "live mode sends token, sign, create, authorize and status in order" do
    script = Script.new(happy_steps)
    result = pay_live(script)

    paths = script.sent.map { |req| "#{req.method} #{URI(req.path).path}" }
    assert_equal [
      "POST /df-boc-org-sb/sb/psd2/oauth2/token",
      "POST /df-boc-org-sb/sb/jwssignverifyapi/sign",
      "POST /df-boc-org-sb/sb/psd2/v1/payments",
      "POST /df-boc-org-sb/sb/psd2/v1/payments/DEMO-PAY-000001/authorize",
      "GET /df-boc-org-sb/sb/psd2/v1/payments/DEMO-PAY-000001/status"
    ], paths

    token, sign, create, authorize, status = script.sent
    assert_equal "client_credentials", URI.decode_www_form(token.body).to_h["grant_type"]
    assert_includes sign.body, '"amount":250.00'
    signed = JSON.parse(sign.body)
    assert_equal({ "bankId" => "", "accountId" => "DEMO-DEBTOR" }, signed["debtor"])
    assert_equal({ "bankId" => "", "accountId" => "DEMO-CREDITOR" }, signed["creditor"])
    assert_equal "EUR", signed["transactionAmount"]["currency"]
    assert_equal "evt-0001", signed["endToEndId"]
    assert_equal "Energy X EX-01-B", signed["paymentDetails"]
    assert_equal "demo-tpp", sign["tppId"]
    assert_equal JSON.parse(fixture("sign")), JSON.parse(create.body)
    assert_equal({ "transactionTime" => "1764316800123", "authCode" => "000000" }, JSON.parse(authorize.body))
    [ create, authorize, status ].each do |req|
      assert_equal "Bearer DEMO-ACCESS-TOKEN", req["authorization"]
      assert_equal "DEMO-SUB-1", req["subscriptionId"]
    end

    assert_equal "live", result.mode
    assert_equal "completed", result.status
    assert_equal "POST /v1/payments", result.route
    assert_equal 201, result.http_status
    assert_equal "DEMO-PAY-000001", result.reference
    assert_equal 25_000, result.amount_cents
    assert_equal({ "status_code" => "CPLT", "payment_id" => "DEMO-PAY-000001" }, result.response)
  end

  test "PNDG in the status is pending" do
    result = pay_live(Script.new(happy_steps(status: status_with(code: "PNDG"))))
    assert_equal "pending", result.status
    assert_equal "DEMO-PAY-000001", result.reference
  end

  test "create answering 400 is refused with the status code and nothing more is sent" do
    script = Script.new([ [ 200, fixture("token") ], [ 200, fixture("sign") ], [ 400, '{"error":"bad request"}' ] ])
    result = pay_live(script)
    assert_equal "refused", result.status
    assert_equal 400, result.http_status
    assert_equal "POST /v1/payments", result.route
    assert_equal 3, script.sent.size
  end

  test "timeout on authorize is unknown and not retried" do
    steps = happy_steps.first(3) + [ Net::ReadTimeout.new ]
    script = Script.new(steps)
    result = pay_live(script)
    assert_equal "unknown", result.status
    assert_equal "DEMO-PAY-000001", result.reference
    assert_equal 4, script.sent.size
  end

  test "timeout on create is unknown through Operation and create is sent once" do
    script = Script.new(happy_steps.first(2) + [ Net::ReadTimeout.new ])
    row = EnergyX::Providers::Operation.run(provider: "boc", action: "pay", event_key: "evt-0001", amount_cents: 25_000) do
      pay_live(script)
    end
    assert_equal "unknown", row.status
    assert_equal "POST /v1/payments", row.route
    assert_equal 3, script.sent.size
  end

  test "amount mismatch in the status is unknown" do
    result = pay_live(Script.new(happy_steps(status: status_with(amount: 25.0))))
    assert_equal "unknown", result.status
    assert_equal "DEMO-PAY-000001", result.reference
  end

  test "status GET is retried at most twice" do
    steps = happy_steps.first(4) + [ [ 503, "" ], Net::ReadTimeout.new, [ 200, fixture("status") ] ]
    assert_equal "completed", pay_live(Script.new(steps)).status

    steps = happy_steps.first(4) + [ [ 503, "" ], [ 503, "" ], [ 503, "" ] ]
    script = Script.new(steps)
    assert_equal "unknown", pay_live(script).status
    assert_equal 7, script.sent.size
  end

  test "no secret, token or account number in the result or the log" do
    log = StringIO.new
    previous = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log)
    results = [ pay_live(Script.new(happy_steps)),
               pay_live(Script.new([ [ 200, fixture("token") ], [ 200, fixture("sign") ], [ 400, fixture("create") ] ])) ]
    output = log.string + results.map { |result| result.to_h.to_json }.join
    assert_includes log.string, "boc"
    %w[demo-client-secret demo-client-id DEMO-ACCESS-TOKEN DEMO-DEBTOR DEMO-CREDITOR 000000 DEMO-SIGNATURE].each do |secret|
      assert_not_includes output, secret
    end
  ensure
    Rails.logger = previous
  end
end
