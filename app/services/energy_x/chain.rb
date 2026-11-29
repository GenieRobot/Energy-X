require "net/http"
require "json"

module EnergyX
  # JSON-RPC client for the EnergyXLedger contract on a local Anvil node.
  module Chain
    class Error < StandardError; end

    MINT_SELECTOR = "156e29f6".freeze   # cast sig "mint(address,uint256,uint256)"
    ANCHOR_SELECTOR = "eecdf927".freeze # cast sig "anchor(bytes32)"

    class << self
      attr_writer :transport

      def transport
        @transport || method(:http_transport)
      end

      def available?
        return false unless Config.chain_live?

        result = rpc("eth_chainId")
        result.is_a?(String) && result.start_with?("0x")
      rescue Error, SystemCallError, IOError, Timeout::Error, SocketError, JSON::ParserError
        false
      end

      def mint!(to:, token_id:, amount:)
        send_and_confirm(mint_data(to: to, token_id: token_id, amount: amount))
      end

      def anchor!(digest_hex:)
        send_and_confirm(anchor_data(digest_hex: digest_hex))
      end

      def mint_data(to:, token_id:, amount:)
        "0x" + MINT_SELECTOR + address_word(to) + uint_word(token_id) + uint_word(amount)
      end

      def anchor_data(digest_hex:)
        digest = digest_hex.to_s.delete_prefix("0x")
        raise Error, "digest must be 32 bytes of hex" unless digest.match?(/\A\h{64}\z/)

        "0x" + ANCHOR_SELECTOR + digest.downcase
      end

      private

      def send_and_confirm(data)
        tx_hash = rpc("eth_sendTransaction", [ { from: ENV.fetch("CHAIN_FROM"), to: ENV.fetch("CHAIN_CONTRACT"), data: data } ])
        receipt = rpc("eth_getTransactionReceipt", [ tx_hash ])
        raise Error, "no receipt for #{tx_hash}" unless receipt.is_a?(Hash)
        raise Error, "transaction #{tx_hash} reverted" if receipt["status"].to_s.hex.zero?

        { tx_hash: tx_hash, block_number: receipt["blockNumber"].to_s.hex }
      end

      def rpc(method_name, params = [])
        response = transport.call({ jsonrpc: "2.0", id: 1, method: method_name, params: params })
        raise Error, "#{method_name}: #{response['error']['message']}" if response["error"]

        response["result"]
      end

      def address_word(address)
        hex = address.to_s.delete_prefix("0x")
        raise Error, "invalid address" unless hex.match?(/\A\h{40}\z/)

        hex.downcase.rjust(64, "0")
      end

      def uint_word(value)
        raise Error, "invalid uint256" unless value.is_a?(Integer) && value >= 0 && value < 2**256

        value.to_s(16).rjust(64, "0")
      end

      def http_transport(payload)
        uri = URI(ENV.fetch("CHAIN_RPC_URL"))
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = uri.scheme == "https"
        http.open_timeout = 1
        http.read_timeout = 3
        request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
        request.body = JSON.generate(payload)
        JSON.parse(http.request(request).body)
      end
    end
  end
end
