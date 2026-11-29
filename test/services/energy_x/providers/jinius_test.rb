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

  test "live mode without a documented contract fails honestly and does not connect" do
    with_mode("live") do
      without_network do
        result = order
        assert_equal "live", result.mode
        assert_equal "failed", result.status
        assert_nil result.reference
        assert_nil result.http_status
        assert_match(/not documented/, result.error)
      end
    end
  end

  test "live failure is stored as failed through Operation.run" do
    with_mode("live") do
      op = EnergyX::Providers::Operation.run(provider: "jinius", action: "order", event_key: "res-1") { order }
      assert_equal "failed", op.status
      assert_equal "live", op.mode
    end
  end
end
