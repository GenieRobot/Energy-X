require "test_helper"

class EnergyX::Providers::HttpTest < ActiveSupport::TestCase
  FakeResponse = Struct.new(:code, :body, :to_hash)

  class FakeConnection
    attr_accessor :open_timeout, :read_timeout
    attr_reader :sent

    def initialize(response: nil, error: nil)
      @response = response
      @error = error
    end

    def started? = true

    def request(req)
      @sent = req
      raise @error if @error
      @response
    end
  end

  def http_with(connection, calls = [])
    EnergyX::Providers::Http.new(
      allowed_hosts: ["api.example.test"],
      connection_factory: ->(host, port, ssl) { calls << [host, port, ssl]; connection }
    )
  end

  test "host outside the allowlist raises before any connection" do
    calls = []
    http = http_with(FakeConnection.new, calls)
    assert_raises(EnergyX::Providers::Http::HostNotAllowed) { http.request(:get, "https://evil.test/x") }
    assert_empty calls
  end

  test "a 302 is returned as is and timeouts are set" do
    conn = FakeConnection.new(response: FakeResponse.new("302", "", { "location" => ["https://evil.test"] }))
    status, headers, = http_with(conn).request(:get, "https://api.example.test/a?q=1")
    assert_equal 302, status
    assert_equal ["https://evil.test"], headers["location"]
    assert_equal [3, 8], [conn.open_timeout, conn.read_timeout]
  end

  test "json and form bodies" do
    conn = FakeConnection.new(response: FakeResponse.new("200", "{}", {}))
    http = http_with(conn)
    http.request(:post, "https://api.example.test/a", body: { a: 1 })
    assert_equal '{"a":1}', conn.sent.body
    assert_equal "application/json", conn.sent["content-type"]
    http.request(:post, "https://api.example.test/a", headers: { "Content-Type" => "application/x-www-form-urlencoded" }, body: { a: 1, b: "x y" })
    assert_equal "a=1&b=x+y", conn.sent.body
  end

  test "failure while sending is a SentError" do
    conn = FakeConnection.new(error: Net::ReadTimeout.new)
    assert_raises(EnergyX::Providers::Http::SentError) { http_with(conn).request(:post, "https://api.example.test/a", body: {}) }
  end
end
