require "net/http"
require "json"
require "uri"

module EnergyX
  module Providers
    # Net::HTTP wrapper: host allowlist, no redirects, fixed timeouts.
    # Never logs URLs, headers or bodies.
    class Http
      class Error < StandardError; end
      class HostNotAllowed < Error; end
      # Raised when the request may have reached the provider (outcome unknown).
      class SentError < Error; end

      DEFAULT_FACTORY = lambda do |host, port, use_ssl|
        Net::HTTP.new(host, port).tap { |http| http.use_ssl = use_ssl }
      end

      def initialize(allowed_hosts:, connection_factory: DEFAULT_FACTORY)
        @allowed_hosts = Array(allowed_hosts).map { |host| host.to_s.downcase }
        @connection_factory = connection_factory
      end

      # Returns [status, headers, body]. A Hash body is sent as JSON, or as a
      # form when content-type is application/x-www-form-urlencoded.
      def request(method, url, headers: {}, body: nil, open_timeout: 3, read_timeout: 8)
        uri = URI.parse(url.to_s)
        raise HostNotAllowed, "host not allowed" unless allowed?(uri)

        http = @connection_factory.call(uri.host, uri.port, uri.scheme == "https")
        http.open_timeout = open_timeout
        http.read_timeout = read_timeout
        req = build(method, uri, headers, body)

        begin
          http.start unless http.started?
        rescue StandardError => e
          raise Error, "connection failed: #{e.class}"
        end

        begin
          response = http.request(req)
        rescue StandardError => e
          raise SentError, "request outcome unknown: #{e.class}"
        end
        [response.code.to_i, response.to_hash, response.body.to_s]
      end

      private

      def allowed?(uri)
        %w[http https].include?(uri.scheme) && @allowed_hosts.include?(uri.host.to_s.downcase)
      end

      def build(method, uri, headers, body)
        klass = Net::HTTP.const_get(method.to_s.capitalize)
        req = klass.new(uri.request_uri)
        headers.each { |key, value| req[key.to_s] = value.to_s }
        return req if body.nil?

        if body.is_a?(Hash)
          if req["content-type"].to_s.start_with?("application/x-www-form-urlencoded")
            req.body = URI.encode_www_form(body)
          else
            req["content-type"] ||= "application/json"
            req.body = JSON.generate(body)
          end
        else
          req.body = body.to_s
        end
        req
      end
    end
  end
end
