module EnergyX
  module Providers
    # Open-Meteo (open data, CC BY 4.0, no key): the real weather in Nicosia now. Display only;
    # never feeds the simulation. Mode is live unless ENERGY_X_OPEN_METEO_MODE=simulated.
    module OpenMeteo
      HOST = "api.open-meteo.com".freeze
      ROUTE = "GET /v1/forecast".freeze
      QUERY = { latitude: "35.1856", longitude: "33.3823", timezone: "UTC",
                current: "temperature_2m,cloud_cover,shortwave_radiation,is_day" }.freeze
      BUCKET_SECONDS = 600
      SIM_READING = { temperature_c: 20, cloud_pct: 20, irradiance_wm2: 400, is_day: 1 }.freeze

      module_function

      def live?
        ENV["ENERGY_X_OPEN_METEO_MODE"] != "simulated"
      end

      # At most one request per 10-minute bucket (event_key). Never raises.
      def latest(connection_factory: Http::DEFAULT_FACTORY, now: Time.now.utc)
        now = now.utc
        bucket = now.to_i / BUCKET_SECONDS
        row = Operation.run(provider: :open_meteo, action: "latest", event_key: "latest-#{bucket}") do
          live? ? fetch(connection_factory, now) : simulated(now)
        end
        Nokia.to_result(row)
      rescue StandardError => e
        Result.new(mode: live? ? "live" : "simulated", status: "failed", route: ROUTE,
                   error: "#{e.class.name}: #{e.message}".truncate(200), response: {})
      end

      def simulated(now)
        result = Simulated.result(provider: :open_meteo, route: ROUTE, detail: "modelled sample, not real weather")
        result.response = SIM_READING.merge(observed_at: now.change(sec: 0).iso8601)
        result
      end

      def fetch(connection_factory, now)
        http = Http.new(allowed_hosts: HOST, connection_factory: connection_factory)
        status, _, body = http.request(:get, "https://#{HOST}/v1/forecast?#{URI.encode_www_form(QUERY)}",
                                       headers: { "Accept" => "application/json" })
        return failed("http #{status}", status) unless status == 200

        reading = parse(body)
        return failed("no numeric reading", status) unless reading

        Result.new(mode: "live", status: "completed", route: ROUTE, http_status: status,
                   detail: "#{reading[:irradiance_wm2]} W/m² · #{reading[:temperature_c]} °C · #{reading[:cloud_pct]} % cloud",
                   response: reading.merge(observed_at: now.change(sec: 0).iso8601))
      rescue Http::Error => e
        failed("#{e.class.name.demodulize}: #{e.message}".truncate(200))
      end

      def parse(body)
        current = JSON.parse(body)["current"]
        return unless current.is_a?(Hash)

        temp, cloud, rad = current.values_at("temperature_2m", "cloud_cover", "shortwave_radiation")
        return unless [temp, cloud, rad].all? { |v| v.is_a?(Numeric) && v.to_f.finite? }

        { temperature_c: temp.round, cloud_pct: cloud.round, irradiance_wm2: rad.round,
          is_day: current["is_day"].to_i, source_time: current["time"].to_s }
      rescue JSON::ParserError
        nil
      end

      def failed(message, http_status = nil)
        Result.new(mode: "live", status: "failed", route: ROUTE, http_status: http_status, error: message, response: {})
      end
    end
  end
end
