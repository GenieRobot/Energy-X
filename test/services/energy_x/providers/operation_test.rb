require "test_helper"

class EnergyX::Providers::OperationTest < ActiveSupport::TestCase
  Result = EnergyX::Providers::Result
  Operation = EnergyX::Providers::Operation

  def ok_result(**extra)
    Result.new(mode: "live", status: "completed", route: "pay", http_status: 201,
               reference: "ref-1", response: {}, **extra)
  end

  test "same key twice runs the block once and stores one row" do
    calls = 0
    first = Operation.run(provider: "boc", action: "pay", event_key: "k1") { calls += 1; ok_result }
    second = Operation.run(provider: "boc", action: "pay", event_key: "k1") { calls += 1; ok_result }
    assert_equal 1, calls
    assert_equal first.id, second.id
    assert_equal 1, ProviderOperation.where(provider: "boc", event_key: "k1").count
    assert_equal "completed", first.status
    assert_equal "ref-1", first.reference
  end

  test "SentError stores unknown, other errors store failed" do
    unknown = Operation.run(provider: "boc", action: "pay", event_key: "k2", amount_cents: 500) do
      raise EnergyX::Providers::Http::SentError, "timeout"
    end
    failed = Operation.run(provider: "boc", action: "pay", event_key: "k3") { raise "boom" }
    assert_equal "unknown", unknown.status
    assert_equal 500, unknown.amount_cents
    assert_equal "failed", failed.status
    assert_not_nil failed.error
  end

  test "response drops sensitive keys" do
    row = Operation.run(provider: "jinius", action: "order", event_key: "k4") do
      ok_result(response: { "id" => 1, "access_token" => "x", "nested" => { "IBAN" => "y", "ok" => 2 },
                            "list" => [{ "client_secret" => "z", "a" => 1 }], "Authorization" => "b" })
    end
    assert_equal({ "id" => 1, "nested" => { "ok" => 2 }, "list" => [{ "a" => 1 }] }, row.response)
  end

  test "simulated result numbers references from the provider's operations" do
    first = EnergyX::Providers::Simulated.result(provider: "boc", route: "pay", amount_cents: 100)
    assert_equal "sim-pay-000001", first.reference
    assert_equal 201, first.http_status
    assert_equal "simulated", first.mode
    assert first.completed?
    Operation.run(provider: "boc", action: "pay", event_key: "s1") { first }
    assert_equal "sim-pay-000002", EnergyX::Providers::Simulated.result(provider: "boc", route: "pay").reference
    assert_equal "sim-tel-000001", EnergyX::Providers::Simulated.result(provider: "nokia", route: "latest").reference
  end
end
