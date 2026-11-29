require "test_helper"

class EnergyX::Providers::BocConsentTest < ActiveSupport::TestCase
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

  # Answers requests in order and records them.
  class Script
    attr_reader :sent

    def initialize(steps)
      @steps = steps
      @sent = []
    end

    def http
      EnergyX::Providers::Http.new(allowed_hosts: EnergyX::Providers::Boc::HOSTS,
                                   connection_factory: ->(*) { Connection.new(self) })
    end

    def answer(req)
      @sent << req
      status, body = @steps.shift
      FakeResponse.new(status.to_s, body, {})
    end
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
    @saved = ENV_VALUES.keys.index_with { |key| ENV[key] }
    ENV_VALUES.each { |key, value| ENV[key] = value }
  end

  teardown do
    @saved.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    BocConsent.path = nil
    FileUtils.remove_entry(@dir)
  end

  def fixture(name) = file_fixture("energy_x/boc/#{name}.json").read

  def prepare(amount_cents: 25_000, payment_id: nil)
    initiate = fixture("initiate")
    initiate = initiate.sub("DEMO-PAY-000001", payment_id) if payment_id
    script = Script.new([ [ 200, fixture("token") ], [ 200, fixture("sign") ], [ 200, initiate ] ])
    [ BocConsent.prepare(amount_cents: amount_cents, http: script.http), script ]
  end

  def stored = JSON.parse(File.read(BocConsent.path))

  def confirm(*args, now: Time.utc(2026, 11, 29, 12, 0, 0))
    script = Script.new([ [ 200, fixture("user_token") ] ])
    [ BocConsent.confirm(*args, http: script.http, now: now), script ]
  end

  test "prepare initiates, appends the payment with mode 600 and returns the consent URL and the id" do
    (url, id), script = prepare
    assert_equal 3, script.sent.size
    assert_equal "DEMO-PAY-000001", id
    uri = URI(url)
    assert_equal "/df-boc-org-sb/sb/psd2/oauth2/authorize", uri.path
    assert_equal({ "response_type" => "code", "redirect_uri" => "https://localhost/", "scope" => "UserOAuth2Security",
                   "client_id" => "demo-client-id", "paymentid" => "DEMO-PAY-000001" }, URI.decode_www_form(uri.query).to_h)
    assert_not_includes url, "demo-client-secret"
    assert_equal 0o600, File.stat(BocConsent.path).mode & 0o777
    assert_equal [ [ "DEMO-PAY-000001", 25_000, "initiated" ] ], stored.map { |item| item.values_at("payment_id", "amount_cents", "state") }
    assert_equal [ { payment_id: "DEMO-PAY-000001", amount_cents: 25_000, state: "initiated", expires_at: nil, usable: false } ],
                 BocConsent.status
    prepare(amount_cents: 5_000, payment_id: "DEMO-PAY-000002")
    assert_equal %w[DEMO-PAY-000001 DEMO-PAY-000002], stored.map { |item| item["payment_id"] }
  end

  test "confirm without an id takes the single initiated entry, stores token and expiry" do
    prepare
    now = Time.utc(2026, 11, 29, 12, 0, 0)
    expires_at, script = confirm("https://localhost/?code=DEMO-CODE&state=x", now: now)

    form = URI.decode_www_form(script.sent.first.body).to_h
    assert_equal({ "grant_type" => "authorization_code", "code" => "DEMO-CODE", "redirect_uri" => "https://localhost/",
                   "scope" => "UserOAuth2Security" }, form.slice("grant_type", "code", "redirect_uri", "scope"))
    assert_equal now + 3600, expires_at
    assert_equal [ "approved", "DEMO-USER-TOKEN" ], stored.first.values_at("state", "user_token")
    assert_equal 0o600, File.stat(BocConsent.path).mode & 0o777
    assert BocConsent.status(now: now).first[:usable]
    assert_not BocConsent.status(now: now + 3601).first[:usable]
  end

  test "confirm with a payment id approves that entry only; without one several initiated entries fail" do
    prepare
    prepare(amount_cents: 5_000, payment_id: "DEMO-PAY-000002")
    error = assert_raises(BocConsent::Error) { confirm("DEMO-CODE") }
    assert_includes error.message, "DEMO-PAY-000001"
    assert_includes error.message, "DEMO-PAY-000002"
    assert_includes error.message, "EUR 50.00"
    assert_equal %w[initiated initiated], stored.map { |item| item["state"] }

    confirm("DEMO-CODE", "DEMO-PAY-000002")
    assert_equal %w[initiated approved], stored.map { |item| item["state"] }
    assert_raises(BocConsent::Error) { confirm("DEMO-CODE", "NOPE") }
    confirm("DEMO-CODE")
    assert_equal %w[approved approved], stored.map { |item| item["state"] }
  end

  test "confirm refuses an error redirect and needs a prepared payment" do
    assert_raises(BocConsent::Error) { BocConsent.confirm("DEMO-CODE") }
    prepare
    assert_raises(BocConsent::Error) { BocConsent.confirm("https://localhost/?error=badstate") }
  end

  test "BOC_PREPARED_PATH is honoured when no path is set" do
    BocConsent.path = nil
    custom = File.join(@dir, "volume", "queue.json")
    ENV["BOC_PREPARED_PATH"] = custom
    assert_equal Pathname(custom), BocConsent.path
    prepare
    assert File.file?(custom)
    assert_equal 0o600, File.stat(custom).mode & 0o777
  ensure
    ENV.delete("BOC_PREPARED_PATH")
  end

  test "clear drops expired entries and keeps waiting and usable ones; all drops everything" do
    now = Time.utc(2026, 11, 29, 12, 0, 0)
    prepare
    prepare(payment_id: "DEMO-PAY-000002")
    prepare(payment_id: "DEMO-PAY-000003")
    confirm("C", "DEMO-PAY-000002", now: now)
    confirm("C", "DEMO-PAY-000003", now: now + 7200)
    assert_equal 1, BocConsent.clear(now: now + 3601)
    assert_equal %w[DEMO-PAY-000001 DEMO-PAY-000003], stored.map { |item| item["payment_id"] }
    assert_equal 2, BocConsent.clear(all: true)
    assert_empty stored
  end
end
