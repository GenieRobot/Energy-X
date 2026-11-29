require "test_helper"

class EnergyX::Providers::NokiaTest < ActiveSupport::TestCase
  FakeResponse = Struct.new(:code, :body, :to_hash)

  class ScriptedConnection
    attr_accessor :open_timeout, :read_timeout
    attr_reader :sent

    def initialize(*responses)
      @responses = responses
      @sent = []
    end

    def started? = true

    def request(req)
      @sent << req
      @responses.shift
    end
  end

  NOW = Time.utc(2026, 11, 29, 12, 0, 30)
  FRESH_TS = Time.utc(2026, 11, 29, 11, 55, 0).to_i * 1000

  setup do
    @env = ENV.to_h.slice(*%w[ENERGY_X_NOKIA_MODE NOKIA_BASE_URL NOKIA_USERNAME NOKIA_PASSWORD NOKIA_ENTITY_TYPE NOKIA_ENTITY_NAME NOKIA_KEYS])
  end

  teardown { @env.each_key { |k| ENV.delete(k) }; @env.each { |k, v| ENV[k] = v } }

  def live!
    ENV.update("ENERGY_X_NOKIA_MODE" => "live", "NOKIA_BASE_URL" => "https://ioc.example.test",
               "NOKIA_USERNAME" => "u", "NOKIA_PASSWORD" => "p", "NOKIA_ENTITY_TYPE" => "DEVICE",
               "NOKIA_ENTITY_NAME" => "lamp-1", "NOKIA_KEYS" => "traffic_count")
  end

  def telemetry(value, ts)
    FakeResponse.new("200", %({"response":{"traffic_count":[{"ts":#{ts},"value":#{value.to_json}}]}}), {})
  end

  def login_ok = FakeResponse.new("200", '{"token":"tok","refreshToken":"r"}', {})

  def run_live(conn, now: NOW)
    EnergyX::Providers::Nokia.latest(connection_factory: ->(*) { conn }, now: now)
  end

  test "simulated reading completes with the synthetic value" do
    ENV["ENERGY_X_NOKIA_MODE"] = "simulated"
    result = EnergyX::Providers::Nokia.latest(now: NOW)
    assert result.completed?
    assert_equal "simulated", result.mode
    assert_equal "traffic_count 12 · observed 12:00 UTC", result.detail
    assert_equal({ value: 12, unit: "count", observed_at: "2026-11-29T12:00:00Z", stale: false }, result.response)
  end

  test "live logs in then reads telemetry" do
    live!
    conn = ScriptedConnection.new(login_ok, telemetry("12", FRESH_TS))
    result = run_live(conn)
    assert_equal "live", result.mode
    assert result.completed?
    assert_equal "traffic_count 12 · observed 11:55 UTC", result.detail
    assert_equal false, result.response[:stale]
    assert_equal 12, result.response[:value]
    login, get = conn.sent
    assert_equal "/api/auth/login", login.path
    assert_match(%r{\A/backend/openapi/getLatestTelemetry\?entityType=DEVICE&entityName=lamp-1&keys=traffic_count\z}, get.path)
    assert_equal "Bearer tok", get["x-authorization"]
  end

  test "a reading older than 15 minutes is stale" do
    live!
    old = Time.utc(2026, 11, 29, 11, 40, 0).to_i * 1000
    result = run_live(ScriptedConnection.new(login_ok, telemetry(12, old)))
    assert result.completed?
    assert_equal true, result.response[:stale]
  end

  test "a non-numeric value fails" do
    live!
    result = run_live(ScriptedConnection.new(login_ok, telemetry("n/a", FRESH_TS)))
    assert_equal "failed", result.status
  end

  test "failed login fails without telemetry call" do
    live!
    conn = ScriptedConnection.new(FakeResponse.new("401", "{}", {}))
    assert_equal "failed", run_live(conn).status
    assert_equal 1, conn.sent.size
  end

  test "two calls in the same minute make one request pair" do
    live!
    conn = ScriptedConnection.new(login_ok, telemetry(12, FRESH_TS))
    first = run_live(conn)
    second = run_live(conn, now: NOW + 10)
    assert_equal 2, conn.sent.size
    assert_equal first.detail, second.detail
    assert_equal 1, ProviderOperation.where(provider: "nokia").count
  end
end
