require "bigdecimal"
require "json"
require "securerandom"

module EnergyX
  module Providers
    # Bank of Cyprus PSD2 sandbox payment, flow as verified in docs/validation/boc-sandbox.md:
    # client token -> sign helper -> initiate -> bank approval in a browser (BocConsent) -> execute.
    module Boc
      SIMULATED_ROUTE = "POST /v1/payments".freeze
      INITIATE_ROUTE = "POST /v1/payments/initiate".freeze
      EXECUTE_ROUTE = "POST /v1/payments/{id}/execute".freeze
      HOSTS = %w[sandbox-apis.bankofcyprus.com].freeze
      SANDBOX_PREFIX = "https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/".freeze
      REQUIRED = %w[BOC_BASE_URL BOC_SIGN_URL BOC_CLIENT_ID BOC_CLIENT_SECRET BOC_TPP_ID
                    BOC_DEBTOR_ACCOUNT BOC_CREDITOR_ACCOUNT].freeze
      REDIRECT_URI = "https://localhost/".freeze
      CREDITOR_BANK = "BCYPCY2N".freeze
      CURRENCY = "EUR".freeze
      END_TO_END_MAX = 35
      AWAITING_APPROVAL = "bank approval outstanding: run energy_x:boc:prepare and confirm before the pitch".freeze

      # A JSON number with exactly two decimals, built from integer cents.
      class Amount
        attr_reader :text

        def initialize(cents)
          raise ArgumentError, "amount_cents must be a positive integer" unless cents.is_a?(Integer) && cents.positive?

          @text = format("%d.%02d", cents / 100, cents % 100)
        end

        def to_json(*) = text
      end

      # A step that ended the flow; carries the HTTP status when there was one.
      class StepError < StandardError
        attr_reader :http_status, :step

        def initialize(step, http_status)
          @step = step
          @http_status = http_status
          super("#{step} HTTP #{http_status}")
        end

        # Only the bank's answer to the payment itself is a refusal; token or sign problems are failures.
        def refused? = step == "initiate" && http_status.to_i.between?(400, 499)
      end

      module_function

      def live?
        Config.mode(:boc) == :live && REQUIRED.all? { |name| ENV[name].present? }
      end

      def pay(amount_cents:, end_to_end_id:, details:, http: nil)
        return Simulated.result(provider: "boc", route: SIMULATED_ROUTE, amount_cents: amount_cents) unless live?

        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        client = Client.new(http)
        prepared = BocConsent.claim(amount_cents: amount_cents)
        result = prepared ? execute(client, prepared, amount_cents) : initiate(client, amount_cents, end_to_end_id, details)
        result.latency_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round
        Rails.logger.info("[provider] boc action=pay status=#{result.status} latency_ms=#{result.latency_ms}")
        result
      end

      def execute(client, prepared, amount_cents)
        payment_id = prepared.fetch("payment_id")
        status, body = client.execute(payment_id, prepared.fetch("user_token"))
        code = body["code"] || body.dig("status", "code") || body.dig("payment", "status", "code")
        ref = body["refNumber"] || body.dig("status", "refNumber") || body.dig("payment", "status", "refNumber")
        outcome = if status.between?(200, 299) && code == "CPLT" && ref.present? then "completed"
        elsif status.between?(400, 499) then "refused"
        else "unknown"
        end
        live_result(outcome, EXECUTE_ROUTE, amount_cents, http_status: status, reference: outcome == "completed" ? ref : payment_id,
                    error: outcome == "completed" ? nil : "execute HTTP #{status} #{code}".strip,
                    response: { "status_code" => code, "payment_id" => payment_id, "ref_number" => ref }.compact)
      rescue Http::Error => e
        live_result("unknown", EXECUTE_ROUTE, amount_cents, reference: payment_id, error: "execute #{e.message}",
                    response: { "payment_id" => payment_id })
      end

      def initiate(client, amount_cents, end_to_end_id, details)
        payment_id, status = client.initiate(amount_cents: amount_cents, end_to_end_id: end_to_end_id, details: details)
        live_result("pending", INITIATE_ROUTE, amount_cents, http_status: status, reference: payment_id,
                    detail: AWAITING_APPROVAL, response: { "status_code" => status, "payment_id" => payment_id })
      rescue StepError => e
        live_result(e.refused? ? "refused" : "failed", INITIATE_ROUTE, amount_cents,
                    http_status: e.http_status, error: e.message, response: { "status_code" => e.http_status }.compact)
      rescue Http::SentError => e
        live_result("unknown", INITIATE_ROUTE, amount_cents, error: "initiate #{e.message}", response: {})
      rescue Http::Error => e
        live_result("failed", INITIATE_ROUTE, amount_cents, error: e.message, response: {})
      end

      def live_result(status, route, amount_cents, response:, http_status: nil, reference: nil, error: nil, detail: nil)
        Result.new(mode: "live", status: status, route: route, http_status: http_status, reference: reference,
                   amount_cents: amount_cents, error: error, detail: detail, response: response)
      end

      def consent_url(payment_id)
        query = URI.encode_www_form("response_type" => "code", "redirect_uri" => REDIRECT_URI,
                                    "scope" => "UserOAuth2Security", "client_id" => Config.fetch("BOC_CLIENT_ID"),
                                    "paymentid" => payment_id)
        # The bank compares the redirect address it hands back, decoded, with the one sent:
        # a percent-encoded value ends in error=badstate, so it goes into the URL as it is.
        "#{Client.base_url}/oauth2/authorize?#{query.sub(URI.encode_www_form_component(REDIRECT_URI), REDIRECT_URI)}"
      end

      # HTTP calls of the flow. Tokens stay in memory or in BocConsent's file; nothing is logged.
      class Client
        def self.base_url = sandbox_url("BOC_BASE_URL")

        def self.sandbox_url(name)
          value = Config.fetch(name).chomp("/")
          raise ArgumentError, "#{name} is not the sandbox" unless value.start_with?(SANDBOX_PREFIX)

          value
        end

        def initialize(http = nil)
          @http = http || Http.new(allowed_hosts: HOSTS)
          @base = self.class.base_url
        end

        # Signs and initiates; returns [payment_id, http_status]. Raises StepError on a refusal.
        def initiate(amount_cents:, end_to_end_id:, details:)
          token = client_token
          signed = sign(amount_cents, end_to_end_id.to_s.first(END_TO_END_MAX), details.to_s)
          now = Time.now.to_i.to_s
          status, _headers, body = @http.request(
            :post, "#{@base}/v1/payments/initiate",
            headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json",
                       "journeyId" => SecureRandom.uuid, "timeStamp" => now, "loginTimeStamp" => now,
                       "customerDevice" => SecureRandom.uuid, "customerIp" => "1.1.1.1",
                       "customerSessionId" => SecureRandom.uuid },
            body: JSON.generate(signed)
          )
          payment_id = parse(body).dig("payment", "paymentId").presence if status.between?(200, 299)
          raise StepError.new("initiate", status) unless payment_id

          [ payment_id, status ]
        end

        # Exchanges the consent code; returns [access_token, expires_in seconds].
        def user_token(code)
          body = token_request("authorization_code", "UserOAuth2Security", "code" => code, "redirect_uri" => REDIRECT_URI)
          [ body["access_token"], body["expires_in"].to_i ]
        end

        # Returns [http_status, parsed body]. Raises Http::SentError when the answer never came.
        def execute(payment_id, user_token)
          status, _headers, body = @http.request(
            :post, "#{@base}/v1/payments/#{payment_id}/execute",
            headers: { "Authorization" => "Bearer #{user_token}", "Content-Type" => "application/json",
                       "journeyId" => SecureRandom.uuid, "timeStamp" => Time.now.to_i.to_s }
          )
          [ status, parse(body) ]
        end

        private

        def client_token
          token_request("client_credentials", "TPPOAuth2Security")["access_token"]
        end

        def token_request(grant, scope, extra = {})
          status, _headers, body = before_payment("token") do
            @http.request(
            :post, "#{@base}/oauth2/token",
            headers: { "Content-Type" => "application/x-www-form-urlencoded" },
            body: { "grant_type" => grant, "client_id" => Config.fetch("BOC_CLIENT_ID"),
                    "client_secret" => Config.fetch("BOC_CLIENT_SECRET"), "scope" => scope }.merge(extra)
          )
          end
          parsed = parse(body) if status == 200
          raise StepError.new("token", status) if parsed.nil? || parsed["access_token"].blank?

          parsed
        end

        def sign(amount_cents, end_to_end_id, details)
          payload = {
            "debtor" => { "bankId" => "", "accountId" => Config.fetch("BOC_DEBTOR_ACCOUNT") },
            "creditor" => { "bankId" => CREDITOR_BANK, "accountId" => Config.fetch("BOC_CREDITOR_ACCOUNT") },
            "transactionAmount" => { "amount" => Amount.new(amount_cents), "currency" => CURRENCY },
            "endToEndId" => end_to_end_id, "paymentDetails" => details
          }
          status, _headers, body = before_payment("sign") do
            @http.request(
            :post, self.class.sandbox_url("BOC_SIGN_URL"),
            headers: { "Content-Type" => "application/json", "tppId" => Config.fetch("BOC_TPP_ID") },
            body: JSON.generate(payload)
          )
          end
          signed = parse(body) if status == 200
          unless signed.is_a?(Hash) && signed["payload"].present? && signed["signatures"].is_a?(Array)
            raise StepError.new("sign", status)
          end

          signed.slice("payload", "signatures")
        end

        # No payment exists yet: a lost answer is a plain failure, not an unknown payment.
        def before_payment(step)
          yield
        rescue Http::SentError => e
          raise Http::Error, "#{step} #{e.message}"
        end

        def parse(body)
          parsed = JSON.parse(body.to_s, decimal_class: BigDecimal)
          parsed.is_a?(Hash) ? parsed : {}
        rescue JSON::ParserError
          {}
        end
      end
    end
  end
end
