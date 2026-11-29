require "test_helper"

class EnergyX::Providers::JiniusTest < ActiveSupport::TestCase
  OFFER = { "id" => "pkg-home-150kwh", "name" => "Home evening", "wh_month" => 150_000 }.freeze

  def with_mode(value)
    old = ENV["ENERGY_X_JINIUS_MODE"]
    ENV["ENERGY_X_JINIUS_MODE"] = value
    yield
  ensure
    ENV["ENERGY_X_JINIUS_MODE"] = old
  end

  def without_network
    guard = Net::HTTP.singleton_class
    guard.alias_method :__orig_new, :new
    guard.define_method(:new) { |*| raise "network used" }
    yield
  ensure
    guard.alias_method :new, :__orig_new
    guard.remove_method :__orig_new
  end

  def order
    EnergyX::Providers::Jinius.order(offer: OFFER, customer: "Ελένη", reference: "res-1")
  end

  test "simulated mode completes without any connection" do
    with_mode(nil) do
      without_network do
        result = order
        assert_equal "simulated", result.mode
        assert_equal "completed", result.status
        assert_equal "POST order", result.route
        assert_equal 201, result.http_status
        assert_equal 0, result.amount_cents
        assert_equal "Home evening 150 kWh", result.detail
        assert_match(/\Asim-ord-\d{6}\z/, result.reference)
      end
    end
  end

  LIVE_ENV = {
    "ENERGY_X_JINIUS_MODE" => "live",
    "JINIUS_BASE_URL" => "https://api.integration.platform.cy",
    "JINIUS_CLIENT_ID" => "demo-client",
    "JINIUS_CLIENT_SECRET" => "demo-secret",
    "JINIUS_ISSUER_VAT_NUMBER" => "11111111A",
    "JINIUS_ISSUER_TAX_ID_NUMBER" => "11111111A",
    "JINIUS_ISSUER_COMPANY_REGISTRATION_NUMBER" => nil,
    "JINIUS_RECIPIENT_VAT_NUMBER" => "22222222B",
    "JINIUS_RECIPIENT_TAX_ID_NUMBER" => nil,
    "JINIUS_RECIPIENT_COMPANY_REGISTRATION_NUMBER" => "HE222222"
  }.freeze
  DOC_ID = "3b1b38a9-e0d2-484d-b43a-6fd641c8ac27".freeze
  FakeResponse = Struct.new(:code, :body, :to_hash)

  # Scripted connection: answers requests in order, records what was sent.
  class Script
    attr_reader :sent

    def initialize(steps)
      @steps = steps
      @sent = []
    end

    def http
      factory = ->(_host, _port, _ssl) { Connection.new(self) }
      EnergyX::Providers::Http.new(allowed_hosts: EnergyX::Providers::Jinius::HOSTS, connection_factory: factory)
    end

    def answer(req)
      @sent << req
      step = @steps.shift or raise "unexpected request #{req.method} #{req.path}"
      raise step if step.is_a?(Exception)

      FakeResponse.new(step[0].to_s, step[1], {})
    end

    def paths = sent.map { |req| "#{req.method} #{URI(req.path).path}" }
  end

  class Connection
    attr_accessor :open_timeout, :read_timeout

    def initialize(script) = @script = script
    def started? = true
    def request(req) = @script.answer(req)
  end

  def with_env(values = LIVE_ENV)
    saved = values.keys.index_with { |key| ENV[key] }
    values.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    saved.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def token = [ 200, { access_token: "tok", expires_in: 300 }.to_json ]
  def doc(status = "WaitingApproval") = { id: DOC_ID, documentNumber: "EX-res-1", status: status, totalAmount: 0.0 }.to_json

  def live_order(script)
    EnergyX::Providers::Jinius.order(offer: OFFER, customer: "Ελένη", reference: "res-1", http: script.http)
  end

  test "live mode issues the invoice, reads it back and completes with the Jinius id" do
    script = Script.new([ token, [ 201, doc ], [ 200, doc ] ])
    with_env do
      without_network do
        result = live_order(script)
        assert_equal "live", result.mode
        assert_equal "completed", result.status
        assert_equal "POST /v3/invoices", result.route
        assert_equal 201, result.http_status
        assert_equal DOC_ID, result.reference
        assert_equal "Home evening 150 kWh", result.detail
        assert_equal "WaitingApproval", result.response["status"]
      end
    end
    assert_equal [ "POST /oauth/token", "POST /v3/invoices", "GET /v3/invoices/#{DOC_ID}" ], script.paths
    body = JSON.parse(script.sent[1].body)
    assert_equal "EX-res-1", body["documentNumber"]
    assert_equal "11111111A", body["issuerVatNumber"]
    assert_equal "HE222222", body["recipientCompanyRegistrationNumber"]
    assert_not body.key?("recipientTaxIdNumber")
    assert_equal 0, body["totalAmount"]
    assert_equal "Bearer tok", script.sent[1]["authorization"]
    assert_includes script.sent[0].body, "grant_type=client_credentials"
  end

  test "a 4xx on the create is refused with its status and nothing is retried" do
    script = Script.new([ token, [ 404, { StatusCode: "NotFound", Detail: "Could not find a legal entity" }.to_json ] ])
    with_env do
      result = live_order(script)
      assert_equal "refused", result.status
      assert_equal 404, result.http_status
      assert_nil result.reference
      assert_match(/NotFound/, result.error)
    end
    assert_equal 2, script.sent.size
  end

  test "a timeout after the create was sent is unknown, never retried, never simulated" do
    script = Script.new([ token, Net::ReadTimeout.new ])
    with_env do
      result = live_order(script)
      assert_equal "live", result.mode
      assert_equal "unknown", result.status
      assert_equal "POST /v3/invoices", result.route
      assert_nil result.reference
    end
    assert_equal 2, script.sent.size
  end

  test "a create that cannot be read back is unknown with the Jinius id kept" do
    script = Script.new([ token, [ 201, doc ], [ 404, "" ] ])
    with_env do
      result = live_order(script)
      assert_equal "unknown", result.status
      assert_equal DOC_ID, result.reference
    end
  end

  test "a refused token is refused at the token route" do
    script = Script.new([ [ 401, "" ] ])
    with_env do
      result = live_order(script)
      assert_equal "refused", result.status
      assert_equal "POST /oauth/token", result.route
      assert_equal 401, result.http_status
    end
  end

  test "missing live configuration fails naming the variables and does not connect" do
    with_env(LIVE_ENV.merge("JINIUS_CLIENT_SECRET" => nil, "JINIUS_RECIPIENT_VAT_NUMBER" => nil)) do
      without_network do
        result = order
        assert_equal "live", result.mode
        assert_equal "failed", result.status
        assert_nil result.http_status
        assert_includes result.error, "JINIUS_CLIENT_SECRET"
        assert_includes result.error, "JINIUS_RECIPIENT_VAT_NUMBER"
        assert_not_includes result.error, "11111111A"
      end
    end
  end

  test "live failure is stored as failed through Operation.run" do
    with_env(LIVE_ENV.merge("JINIUS_CLIENT_ID" => nil)) do
      op = EnergyX::Providers::Operation.run(provider: "jinius", action: "order", event_key: "res-1") { order }
      assert_equal "failed", op.status
      assert_equal "live", op.mode
    end
  end

  test "live success is stored with the Jinius id as reference" do
    script = Script.new([ token, [ 201, doc ], [ 200, doc ] ])
    with_env do
      op = EnergyX::Providers::Operation.run(provider: "jinius", action: "order", event_key: "res-2") { live_order(script) }
      assert_equal "completed", op.status
      assert_equal DOC_ID, op.reference
      assert_equal 201, op.http_status
      assert_equal "POST /v3/invoices", op.route
    end
  end
end
