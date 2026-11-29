require "test_helper"

class EnergyX::ChainTest < ActiveSupport::TestCase
  MINT_SELECTOR = "156e29f6".freeze
  ANCHOR_SELECTOR = "eecdf927".freeze

  setup do
    @env = ENV.to_h.slice("CHAIN_FROM", "CHAIN_CONTRACT", "CHAIN_RPC_URL")
    ENV["CHAIN_FROM"] = "0x" + "aa" * 20
    ENV["CHAIN_CONTRACT"] = "0x" + "bb" * 20
    ENV["CHAIN_RPC_URL"] = "http://127.0.0.1:1"
    @calls = []
    EnergyX::Chain.transport = lambda do |payload|
      @calls << payload
      case payload[:method]
      when "eth_sendTransaction" then { "jsonrpc" => "2.0", "id" => 1, "result" => "0x" + "ab" * 32 }
      when "eth_getTransactionReceipt" then { "jsonrpc" => "2.0", "id" => 2, "result" => { "status" => "0x1", "blockNumber" => "0x2a" } }
      end
    end
  end

  teardown do
    EnergyX::Chain.transport = nil
    %w[CHAIN_FROM CHAIN_CONTRACT CHAIN_RPC_URL].each { |k| ENV.delete(k) }
    ENV.update(@env)
  end

  test "mint call data is selector plus three words" do
    expected = "0x" + MINT_SELECTOR + ("00" * 12) + ("11" * 20) + hex_word(1) + hex_word(250)
    assert_equal expected, EnergyX::Chain.mint_data(to: "0x" + "11" * 20, token_id: 1, amount: 250)
  end

  test "anchor call data is selector plus digest" do
    digest = "ab" * 32
    assert_equal "0x" + ANCHOR_SELECTOR + digest, EnergyX::Chain.anchor_data(digest_hex: digest)
  end

  test "mint sends one transaction, fetches one receipt and parses hex" do
    result = EnergyX::Chain.mint!(to: "0x" + "11" * 20, token_id: 1, amount: 250)
    assert_equal({ tx_hash: "0x" + "ab" * 32, block_number: 42 }, result)
    assert_equal %w[eth_sendTransaction eth_getTransactionReceipt], @calls.map { |c| c[:method] }
    tx = @calls.first[:params].first
    assert_equal ENV["CHAIN_FROM"], tx[:from]
    assert_equal ENV["CHAIN_CONTRACT"], tx[:to]
  end

  test "anchor returns hash and block" do
    result = EnergyX::Chain.anchor!(digest_hex: "cd" * 32)
    assert_equal 42, result[:block_number]
    assert_equal 2, @calls.size
  end

  test "an RPC error raises Chain::Error" do
    EnergyX::Chain.transport = ->(_p) { { "error" => { "code" => -32000, "message" => "boom" } } }
    assert_raises(EnergyX::Chain::Error) { EnergyX::Chain.anchor!(digest_hex: "cd" * 32) }
  end

  test "a receipt with status 0 raises Chain::Error" do
    EnergyX::Chain.transport = lambda do |p|
      if p[:method] == "eth_sendTransaction"
        { "result" => "0x" + "ab" * 32 }
      else
        { "result" => { "status" => "0x0", "blockNumber" => "0x1" } }
      end
    end
    assert_raises(EnergyX::Chain::Error) { EnergyX::Chain.anchor!(digest_hex: "cd" * 32) }
  end

  test "available? is false without any call when chain mode is off" do
    EnergyX::Config.stub(:chain_live?, false) do
      assert_not EnergyX::Chain.available?
    end
    assert_empty @calls
  end

  test "available? is true when live and eth_chainId answers" do
    EnergyX::Chain.transport = ->(_p) { { "result" => "0x7a69" } }
    EnergyX::Config.stub(:chain_live?, true) do
      assert EnergyX::Chain.available?
    end
  end

  test "available? is false when the transport fails" do
    EnergyX::Chain.transport = ->(_p) { raise Errno::ECONNREFUSED }
    EnergyX::Config.stub(:chain_live?, true) do
      assert_not EnergyX::Chain.available?
    end
  end

  private

  def hex_word(n) = n.to_s(16).rjust(64, "0")
end
