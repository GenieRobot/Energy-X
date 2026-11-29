require "bigdecimal"
require "json"
require "securerandom"

module EnergyX
  module Providers
    # Bank of Cyprus PSD2 sandbox: one payment per call (docs/integrations/boc.md).
    # Live: client token -> sign helper -> create -> authorize -> status.
    module Boc
      ROUTE = "POST /v1/payments".freeze
      HOSTS = %w[sandbox-apis.bankofcyprus.com].freeze
      SANDBOX_PREFIX = "https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/".freeze
      REQUIRED = %w[BOC_BASE_URL BOC_SIGN_URL BOC_CLIENT_ID BOC_CLIENT_SECRET BOC_TPP_ID
                    BOC_SUBSCRIPTION_ID BOC_DEBTOR_ACCOUNT BOC_CREDITOR_ACCOUNT BOC_AUTH_CODE].freeze
      # Sandbox accepts any originUserId, but it must stay the same for all calls of one subscription.
      ORIGIN_USER_ID = "energy-x".freeze
      CURRENCY = "EUR".freeze
      END_TO_END_MAX = 35
      STATUS_RETRY_WAITS = [ 0.5, 1.0 ].freeze

      # A JSON number with exactly two decimals, built from integer cents.
      class Amount
        attr_reader :text

        def initialize(cents)
          raise ArgumentError, "amount_cents must be a positive integer" unless cents.is_a?(Integer) && cents.positive?

          @text = format("%d.%02d", cents / 100, cents % 100)
        end

        def to_json(*) = text
      end

      # Raised inside the flow to stop it with a finished Result.
      class Stop < StandardError
        attr_reader :result

        def initialize(result)
          @result = result
          super(result.status)
        end
      end

      module_function

      def live?
        Config.mode(:boc) == :live && REQUIRED.all? { |name| ENV[name].present? }
      end

      def pay(amount_cents:, end_to_end_id:, details:, http: nil, wait: ->(seconds) { sleep(seconds) })
        return Simulated.result(provider: "boc", route: ROUTE, amount_cents: amount_cents) unless live?

        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        http ||= Http.new(allowed_hosts: HOSTS)
        result = begin
          Flow.new(http, wait, amount_cents).run(end_to_end_id.to_s.first(END_TO_END_MAX), details.to_s)
        rescue Stop => e
          e.result
        end
        result.latency_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round
        Rails.logger.info("[provider] boc action=pay status=#{result.status} latency_ms=#{result.latency_ms}")
        result
      end

      # One payment attempt. Holds the token only in memory; no value leaves it except the result.
      class Flow
        def initialize(http, wait, amount_cents)
          @http = http
          @wait = wait
          @amount_cents = amount_cents
          @amount = Amount.new(amount_cents)
          @base = url("BOC_BASE_URL")
        end

        def run(end_to_end_id, details)
          token = fetch_token
          signed = sign(end_to_end_id, details)
          payment_id, transaction_time = create(token, signed)
          authorize(token, payment_id, transaction_time)
          confirm(token, payment_id)
        end

        private

        def fetch_token
          status, _headers, body = before_create("token") do
            @http.request(:post, "#{@base}/oauth2/token",
                          headers: { "Content-Type" => "application/x-www-form-urlencoded" },
                          body: { "grant_type" => "client_credentials", "client_id" => env("BOC_CLIENT_ID"),
                                  "client_secret" => env("BOC_CLIENT_SECRET"), "scope" => "TPPOAuth2Security" })
          end
          token = parse(body)["access_token"] if status == 200
          stop("failed", http_status: status, error: "token HTTP #{status}") if token.blank?
          token
        end

        def sign(end_to_end_id, details)
          payload = {
            "debtor" => { "bankId" => "", "accountId" => env("BOC_DEBTOR_ACCOUNT") },
            "creditor" => { "bankId" => "", "accountId" => env("BOC_CREDITOR_ACCOUNT") },
            "transactionAmount" => { "amount" => @amount, "currency" => CURRENCY, "currencyRate" => "" },
            "endToEndId" => end_to_end_id, "paymentDetails" => details, "terminalId" => "", "branch" => "",
            "executionDate" => "", "valueDate" => ""
          }
          status, _headers, body = before_create("sign") do
            @http.request(:post, url("BOC_SIGN_URL"),
                          headers: { "Content-Type" => "application/json", "x-ibm-client-id" => env("BOC_CLIENT_ID"),
                                     "tppId" => env("BOC_TPP_ID"), "env" => "Sandbox" },
                          body: JSON.generate(payload))
          end
          signed = parse(body) if status == 200
          unless signed.is_a?(Hash) && signed["payload"].present? && signed["signatures"].is_a?(Array)
            stop("failed", http_status: status, error: "sign HTTP #{status}")
          end
          signed.slice("payload", "signatures")
        end

        def create(token, signed)
          status, _headers, body = after_create(nil) do
            @http.request(:post, psd2("/v1/payments"), headers: psd2_headers(token, lang: true), body: signed)
          end
          @create_status = status
          stop(status.between?(400, 499) ? "refused" : "unknown", error: "create HTTP #{status}") unless status.between?(200, 299)

          payment = parse(body)["payment"] || {}
          payment_id = payment["paymentId"].presence
          stop("unknown", error: "create answered without payment id") unless payment_id

          [ payment_id, payment["transactionTime"].to_s ]
        end

        def authorize(token, payment_id, transaction_time)
          status, = after_create(payment_id) do
            @http.request(:post, psd2("/v1/payments/#{payment_id}/authorize"), headers: psd2_headers(token),
                          body: { "transactionTime" => transaction_time, "authCode" => env("BOC_AUTH_CODE") })
          end
          return if status.between?(200, 299)

          stop(status.between?(400, 499) ? "refused" : "unknown", reference: payment_id, error: "authorize HTTP #{status}")
        end

        def confirm(token, payment_id)
          body = status_body(token, payment_id)
          code = body.dig("status", "code") || body["code"]
          amount = body["transactionAmount"] || {}
          matches = body["paymentId"] == payment_id && amount["currency"] == CURRENCY && cents(amount["amount"]) == @amount_cents

          return finish("completed", payment_id, code) if code == "CPLT" && matches
          return finish("pending", payment_id, code) if code == "PNDG"

          finish("unknown", payment_id, code, error: matches ? "status #{code.inspect}" : "status does not match the payment")
        end

        def status_body(token, payment_id)
          attempts = 0
          loop do
            begin
              status, _headers, body = @http.request(:get, psd2("/v1/payments/#{payment_id}/status"), headers: psd2_headers(token))
              return parse(body) if status == 200

              error = "status HTTP #{status}"
            rescue Http::Error => e
              error = "status #{e.message}"
            end
            stop("unknown", reference: payment_id, error: error) if attempts >= STATUS_RETRY_WAITS.size
            @wait.call(STATUS_RETRY_WAITS[attempts])
            attempts += 1
          end
        end

        def finish(status, payment_id, code, error: nil)
          result(status, reference: payment_id, error: error,
                         response: { "status_code" => code, "payment_id" => payment_id })
        end

        # Before the create nothing can have been paid: any transport error is a failure.
        def before_create(step)
          yield
        rescue Http::Error => e
          stop("failed", error: "#{step} #{e.message}")
        end

        # From the create on, an answer that never arrived leaves the payment unknown; nothing is retried.
        def after_create(payment_id)
          yield
        rescue Http::SentError => e
          stop("unknown", reference: payment_id, error: "#{payment_id ? 'authorize' : 'create'} #{e.message}")
        rescue Http::Error => e
          stop(payment_id ? "unknown" : "failed", reference: payment_id, error: e.message)
        end

        def stop(status, http_status: nil, reference: nil, error: nil)
          raise Stop, result(status, http_status: http_status, reference: reference, error: error,
                                     response: { "status_code" => http_status || @create_status, "payment_id" => reference }.compact)
        end

        def result(status, response:, http_status: nil, reference: nil, error: nil)
          Result.new(mode: "live", status: status, route: ROUTE, http_status: http_status || @create_status,
                     reference: reference, amount_cents: @amount_cents, error: error, response: response)
        end

        def psd2_headers(token, lang: false)
          headers = {
            "Authorization" => "Bearer #{token}", "Content-Type" => "application/json",
            "subscriptionId" => env("BOC_SUBSCRIPTION_ID"), "originUserId" => ORIGIN_USER_ID,
            "tppId" => env("BOC_TPP_ID"), "journeyId" => SecureRandom.uuid, "timeStamp" => Time.now.to_i.to_s
          }
          lang ? headers.merge("lang" => "en") : headers
        end

        # The collection passes the registered client credentials as query on every PSD2 resource call.
        def psd2(path)
          query = URI.encode_www_form("client_id" => env("BOC_CLIENT_ID"), "client_secret" => env("BOC_CLIENT_SECRET"))
          "#{@base}#{path}?#{query}"
        end

        def cents(value)
          return nil if value.nil?

          scaled = BigDecimal(value.to_s) * 100
          scaled.frac.zero? ? scaled.to_i : nil
        rescue ArgumentError
          nil
        end

        def parse(body)
          parsed = JSON.parse(body.to_s, decimal_class: BigDecimal)
          parsed.is_a?(Hash) ? parsed : {}
        rescue JSON::ParserError
          {}
        end

        def url(name)
          value = env(name).chomp("/")
          raise ArgumentError, "#{name} is not the sandbox" unless value.start_with?(SANDBOX_PREFIX)

          value
        end

        def env(name) = Config.fetch(name)
      end
    end
  end
end
