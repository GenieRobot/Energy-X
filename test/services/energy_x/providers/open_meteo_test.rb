require "test_helper"

class EnergyX::Providers::OpenMeteoTest < ActiveSupport::TestCase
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
      response = @responses.shift
      raise response if response.is_a?(Class) && response <= Exception

      response
    end
  end

  NOW = Time.utc(2026, 11, 29, 12, 3, 30)
  BODY = '{"current_units":{"temperature_2m":"°C"},"current":{"time":"2026-11-29T12:00","temperature_2m":23.6,"cloud_cover":10,"shortwave_radiation":611.7,"is_day":1}}'

  setup { @mode = ENV["ENERGY_X_OPEN_METEO_MODE"] }
  teardown { ENV["ENERGY_X_OPEN_METEO_MODE"] = @mode }

  def run_live(conn, now: NOW)
    ENV.delete("ENERGY_X_OPEN_METEO_MODE")
    EnergyX::Providers::OpenMeteo.latest(connection_factory: ->(*) { conn }, now: now)
  end

  test "live is the default and stores rounded values" do
    conn = ScriptedConnection.new(FakeResponse.new("200", BODY, {}))
    result = run_live(conn)
    assert result.completed?
    assert_equal "live", result.mode
    assert_equal 612, result.response[:irradiance_wm2]
    assert_equal 24, result.response[:temperature_c]
    assert_equal 10, result.response[:cloud_pct]
    assert_equal "api.open-meteo.com", conn.sent.first["host"] || URI("https://api.open-meteo.com").host
    assert_match(%r{\A/v1/forecast\?latitude=35.1856&longitude=33.3823&timezone=UTC&current=}, conn.sent.first.path)
    assert_equal "open_meteo", ProviderOperation.last.provider
  end

  test "http failure is stored as failed" do
    result = run_live(ScriptedConnection.new(FakeResponse.new("500", "oops", {})))
    assert_equal "failed", result.status
    assert_equal "live", result.mode
    assert_equal "failed", ProviderOperation.where(provider: "open_meteo").last.status
  end

  test "a body without numbers fails" do
    assert_equal "failed", run_live(ScriptedConnection.new(FakeResponse.new("200", '{"current":{"temperature_2m":null}}', {}))).status
  end

  test "timeout never raises and is not completed" do
    result = run_live(ScriptedConnection.new(Net::ReadTimeout))
    assert_not result.completed?
    assert_equal 1, ProviderOperation.where(provider: "open_meteo").count
  end

  test "one request per ten minute bucket" do
    conn = ScriptedConnection.new(FakeResponse.new("200", BODY, {}), FakeResponse.new("200", BODY, {}))
    run_live(conn)
    run_live(conn, now: NOW + 5 * 60)
    assert_equal 1, conn.sent.size
    run_live(conn, now: NOW + 10 * 60)
    assert_equal 2, conn.sent.size
    assert_equal 2, ProviderOperation.where(provider: "open_meteo").count
  end

  test "simulated mode makes no request" do
    ENV["ENERGY_X_OPEN_METEO_MODE"] = "simulated"
    result = EnergyX::Providers::OpenMeteo.latest(connection_factory: ->(*) { flunk "network" }, now: NOW)
    assert_equal "simulated", result.mode
    assert result.completed?
  end
end
