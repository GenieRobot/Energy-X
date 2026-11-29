module EnergyX
  module Providers
    module Operation
      REDACTED = /token|secret|authorization|account|iban/i

      def self.run(provider:, action:, event_key:, amount_cents: nil)
        provider = provider.to_s
        existing = ProviderOperation.find_by(provider: provider, event_key: event_key)
        return existing if existing

        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        result = begin
          yield
        rescue Http::SentError => e
          failure("unknown", e, amount_cents)
        rescue StandardError => e
          failure("failed", e, amount_cents)
        end
        latency = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round

        persist(provider, action, event_key, result, amount_cents, latency)
      end

      def self.persist(provider, action, event_key, result, amount_cents, latency)
        ProviderOperation.create!(
          provider: provider, action: action.to_s, event_key: event_key,
          mode: result.mode.to_s, status: result.status.to_s, route: result.route.to_s,
          http_status: result.http_status, reference: result.reference,
          amount_cents: result.amount_cents || amount_cents,
          latency_ms: result.latency_ms || latency, error: result.error,
          detail: result.detail.nil? ? nil : result.detail.to_s,
          response: redact(result.response || {})
        )
      rescue ActiveRecord::RecordNotUnique
        ProviderOperation.find_by!(provider: provider, event_key: event_key)
      end
      private_class_method :persist

      def self.failure(status, error, amount_cents)
        Result.new(mode: "live", status: status, route: "", amount_cents: amount_cents,
                   error: "#{error.class.name}: #{error.message}".truncate(200), response: {})
      end
      private_class_method :failure

      def self.redact(value)
        case value
        when Hash
          value.each_with_object({}) do |(key, val), out|
            out[key] = redact(val) unless key.to_s.match?(REDACTED)
          end
        when Array then value.map { |item| redact(item) }
        else value
        end
      end
    end
  end
end
