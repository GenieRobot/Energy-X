require "test_helper"

class Jinius::CallbacksControllerTest < ActionDispatch::IntegrationTest
  teardown { ENV.delete("JINIUS_CALLBACK_SECRET") }

  test "POST with a JSON body is stored verbatim and parsed" do
    post "/jinius/callbacks?a=1", params: '{"event":"x","n":1}', headers: { "CONTENT_TYPE" => "application/json" }
    assert_response :ok
    row = JiniusCallback.last
    assert_equal({ "received" => true, "id" => row.id }, response.parsed_body)
    assert_equal '{"event":"x","n":1}', row.body
    assert_equal({ "event" => "x", "n" => 1 }, row.parsed)
    assert_equal({ "a" => "1" }, row.query)
    assert_equal "POST", row.http_method
    assert_not row.truncated
  end

  test "POST with a non-JSON body is accepted" do
    post "/jinius/callbacks", params: "not json \xFF", headers: { "CONTENT_TYPE" => "text/plain" }
    assert_response :ok
    assert_nil JiniusCallback.last.parsed
    assert_includes JiniusCallback.last.body, "not json"
  end

  test "GET and HEAD verification answer 200" do
    get "/jinius/callbacks"
    assert_response :ok
    assert_equal "ok", response.body
    head "/jinius/callbacks"
    assert_response :ok
  end

  test "headers are filtered and secrets redacted" do
    post "/jinius/callbacks", params: "{}", headers: {
      "X-Jinius-Event" => "paid", "X-Signature" => "abc", "Authorization" => "Bearer abcdefghijkl",
      "X-Api-Key" => "0123456789", "User-Agent" => "curl", "Accept" => "*/*"
    }
    h = JiniusCallback.last.headers
    assert_equal "paid", h["X-Jinius-Event"]
    assert_equal "abc", h["X-Signature"]
    assert_equal "Bearer… (19)", h["Authorization"]
    assert_equal "012345… (10)", h["X-Api-Key"]
    assert_not h.key?("User-Agent")
    assert_not h.key?("Accept")
  end

  test "secret_seen reflects where the secret appears" do
    post "/jinius/callbacks", params: "hello"
    assert_not JiniusCallback.last.secret_seen

    ENV["JINIUS_CALLBACK_SECRET"] = "s3cr3t-value"
    post "/jinius/callbacks", params: "hello"
    assert_not JiniusCallback.last.secret_seen
    post "/jinius/callbacks", params: "x s3cr3t-value y"
    assert JiniusCallback.last.secret_seen
    post "/jinius/callbacks?k=s3cr3t-value", params: "x"
    assert JiniusCallback.last.secret_seen
    post "/jinius/callbacks", params: "x", headers: { "X-Callback-Secret" => "s3cr3t-value" }
    assert JiniusCallback.last.secret_seen
    assert_not_includes JiniusCallback.last.headers.values.join, "s3cr3t-value"
  end

  test "oversized body is truncated and flagged" do
    post "/jinius/callbacks", params: "a" * (JiniusCallback::BODY_LIMIT + 10), headers: { "CONTENT_TYPE" => "text/plain" }
    assert_response :ok
    row = JiniusCallback.last
    assert row.truncated
    assert_equal JiniusCallback::BODY_LIMIT, row.body.bytesize
  end

  test "log page and json list stored rows" do
    post "/jinius/callbacks", params: '{"hello":"world"}', headers: { "CONTENT_TYPE" => "application/json" }
    get "/jinius/callbacks/log"
    assert_response :ok
    assert_includes response.body, "hello"
    get "/jinius/callbacks/log.json"
    assert_equal 1, response.parsed_body.size
    assert_equal({ "hello" => "world" }, response.parsed_body.first["parsed"])
  end
end
