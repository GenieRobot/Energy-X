module EnergyX
  module Providers
    module Simulated
      PREFIXES = { "boc" => "pay", "jinius" => "ord", "nokia" => "tel", "open_meteo" => "wx" }.freeze

      def self.result(provider:, route:, amount_cents: nil, detail: nil)
        provider = provider.to_s
        number = ProviderOperation.where(provider: provider).count + 1
        Result.new(
          mode: "simulated", status: "completed", route: route, http_status: 201,
          reference: format("sim-%s-%06d", PREFIXES.fetch(provider), number),
          amount_cents: amount_cents, detail: detail, response: {}
        )
      end
    end
  end
end
