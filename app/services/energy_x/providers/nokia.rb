module EnergyX
  module Providers
    # Smart Nicosia Nokia IOC: one display-only telemetry reading.
    # Login (POST /api/auth/login) then GET /backend/openapi/getLatestTelemetry.
    module Nokia
      BASE_PATH = "/backend/openapi".freeze
      LOGIN_PATH = "/api/auth/login".freeze
      ROUTE = "getLatestTelemetry".freeze
      STALE_AFTER = 15 * 60
      SIM_KEY = "traffic_count".freeze
      SIM_VALUE = 12
      SIM_UNIT = "count".freeze

      module_function

      # One reading per UTC minute (event_key). Returns a Providers::Result.
      def latest(connection_factory: Http::DEFAULT_FACTORY, now: Time.now.utc)
        now = now.utc
        row = Operation.run(provider: :nokia, action: "latest", event_key: "latest-#{now.strftime('%Y%m%d%H%M')}") do
          Config.mode(:nokia) == :live ? live(connection_factory, now) : simulated(now)
        end
        to_result(row)
      end

      def simulated(now)
        observed = now.change(sec: 0)
        result = Simulated.result(provider: :nokia, route: ROUTE, detail: detail(SIM_KEY, SIM_VALUE, observed))
        result.response = { value: SIM_VALUE, unit: SIM_UNIT, observed_at: observed.iso8601, stale: false }
        result
      end

      def live(connection_factory, now)
        base = Config.fetch("NOKIA_BASE_URL").sub(%r{/+\z}, "").delete_suffix(BASE_PATH)
        http = Http.new(allowed_hosts: URI.parse(base).host, connection_factory: connection_factory)
        key = Config.fetch("NOKIA_KEYS")

        token = login(http, base)
        return failed("login failed") unless token

        status, _, body = http.request(
          :get, "#{base}#{BASE_PATH}/#{ROUTE}?#{URI.encode_www_form(entityType: Config.fetch('NOKIA_ENTITY_TYPE'), entityName: Config.fetch('NOKIA_ENTITY_NAME'), keys: key)}",
          headers: { "X-Authorization" => "Bearer #{token}", "Accept" => "application/json" }
        )
        return failed("telemetry http #{status}", status) unless status == 200

        reading = parse(body, key)
        return failed("no numeric reading", status) unless reading

        observed = Time.at(reading[:ts_seconds]).utc
        Result.new(
          mode: "live", status: "completed", route: ROUTE, http_status: status,
          detail: detail(key, reading[:value], observed),
          response: { value: reading[:value], unit: reading[:unit], observed_at: observed.iso8601,
                      stale: now - observed > STALE_AFTER }
        )
      end

      def login(http, base)
        status, _, body = http.request(
          :post, "#{base}#{LOGIN_PATH}",
          body: { username: Config.fetch("NOKIA_USERNAME"), password: Config.fetch("NOKIA_PASSWORD") }
        )
        return unless status == 200

        token = JSON.parse(body)["token"]
        token.is_a?(String) && !token.empty? ? token : nil
      rescue JSON::ParserError
        nil
      end

      # Accepts {"response" => {key => [{"ts", "value"}]}} (or without the wrapper). Numeric values only.
      def parse(body, key)
        data = JSON.parse(body)
        data = data["response"] if data.is_a?(Hash) && data["response"].is_a?(Hash)
        item = data.is_a?(Hash) ? data[key] : nil
        item = item.first if item.is_a?(Array)
        return unless item.is_a?(Hash)

        value = numeric(item["value"])
        ts = numeric(item["ts"])
        return unless value && ts

        # Epoch milliseconds (ThingsBoard style) vs seconds: unconfirmed live, see docs/validation.
        { value: value, unit: item["unit"], ts_seconds: ts > 100_000_000_000 ? ts / 1000.0 : ts }
      rescue JSON::ParserError
        nil
      end

      def numeric(raw)
        case raw
        when Numeric then raw
        when String then Integer(raw, exception: false) || Float(raw, exception: false)
        end&.then { |n| n.is_a?(Float) && !n.finite? ? nil : n }
      end

      def failed(message, http_status = nil)
        Result.new(mode: "live", status: "failed", route: ROUTE, http_status: http_status, error: message, response: {})
      end

      def detail(key, value, observed)
        "#{key} #{value} · observed #{observed.strftime('%H:%M')} UTC"
      end

      def to_result(row)
        Result.new(mode: row.mode, status: row.status, route: row.route, http_status: row.http_status,
                   reference: row.reference, amount_cents: row.amount_cents, latency_ms: row.latency_ms,
                   error: row.error, detail: row.detail, response: (row.response || {}).symbolize_keys)
      end
    end
  end
end
