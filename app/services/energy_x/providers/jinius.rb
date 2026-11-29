module EnergyX
  module Providers
    # Jinius pack reservation. Only the simulated path exists: the Jinius
    # technical guide is not in the repository, so no live contract is known
    # (see docs/integrations/jinius.md). Live mode reports an honest failure.
    module Jinius
      ROUTE = "POST order".freeze
      LIVE_UNDOCUMENTED = "Jinius live contract not documented: no technical guide supplied".freeze

      def self.order(offer:, customer:, reference:)
        if Config.mode(:jinius) == :live
          return Result.new(mode: "live", status: "failed", route: ROUTE, error: LIVE_UNDOCUMENTED,
                            detail: detail(offer), response: {})
        end

        Simulated.result(provider: "jinius", route: ROUTE, amount_cents: 0, detail: detail(offer))
      end

      def self.detail(offer)
        offer = offer.to_h.with_indifferent_access
        "#{offer[:name]} #{offer[:wh_month].to_i / 1000} kWh"
      end
      private_class_method :detail
    end
  end
end
