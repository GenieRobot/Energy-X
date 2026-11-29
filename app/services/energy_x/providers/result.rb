module EnergyX
  module Providers
    Result = Struct.new(:mode, :status, :route, :http_status, :reference, :amount_cents,
                        :latency_ms, :error, :detail, :response, keyword_init: true) do
      def completed?
        status == "completed"
      end
    end
  end
end
