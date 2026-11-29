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

  def prepare
    script = Script.new([ [ 200, fixture("token") ], [ 200, fixture("sign") ], [ 200, fixture("initiate") ] ])
    [ BocConsent.prepare(amount_cents: 25_000, http: script.http), script ]
  end

  test "prepare initiates, stores the payment with mode 600 and returns the consent URL" do
    url, script = prepare
    assert_equal 3, script.sent.size
    uri = URI(url)
    assert_equal "/df-boc-org-sb/sb/psd2/oauth2/authorize", uri.path
    assert_equal({ "response_type" => "code", "redirect_uri" => "https://localhost/", "scope" => "UserOAuth2Security",
                   "client_id" => "demo-client-id", "paymentid" => "DEMO-PAY-000001" }, URI.decode_www_form(uri.query).to_h)
    assert_not_includes url, "demo-client-secret"
    assert_equal 0o600, File.stat(BocConsent.path).mode & 0o777
    stored = JSON.parse(File.read(BocConsent.path))
    assert_equal [ "DEMO-PAY-000001", 25_000 ], stored.values_at("payment_id", "amount_cents")
    assert_equal({ prepared: true, approved: false, amount_cents: 25_000, expires_at: nil }, BocConsent.status)
  end

  test "confirm takes the redirect URL, stores the user token and its expiry" do
    prepare
    script = Script.new([ [ 200, fixture("user_token") ] ])
    now = Time.utc(2026, 11, 29, 12, 0, 0)
    expires_at = BocConsent.confirm("https://localhost/?code=DEMO-CODE&state=x", http: script.http, now: now)

    form = URI.decode_www_form(script.sent.first.body).to_h
    assert_equal({ "grant_type" => "authorization_code", "code" => "DEMO-CODE", "redirect_uri" => "https://localhost/",
                   "scope" => "UserOAuth2Security" }, form.slice("grant_type", "code", "redirect_uri", "scope"))
    assert_equal now + 3600, expires_at
    assert_equal "DEMO-USER-TOKEN", JSON.parse(File.read(BocConsent.path))["user_token"]
    assert_equal 0o600, File.stat(BocConsent.path).mode & 0o777
    assert BocConsent.status(now: now)[:approved]
    assert_not BocConsent.status(now: now + 3601)[:approved]
  end

  test "confirm refuses an error redirect and needs a prepared payment" do
    assert_raises(BocConsent::Error) { BocConsent.confirm("DEMO-CODE") }
    prepare
    assert_raises(BocConsent::Error) { BocConsent.confirm("https://localhost/?error=badstate") }
  end
end
