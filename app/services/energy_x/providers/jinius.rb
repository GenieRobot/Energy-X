require "date"

module EnergyX
  module Providers
    # Jinius pack reservation. Live mode issues one e-invoice from Energy X
    # (issuer, the legal entity of our API client) to the customer's legal
    # entity on Jinius, then reads it back: POST /oauth/token,
    # POST /v3/invoices, GET /v3/invoices/{id}. The pack costs €0 at
    # reservation, so the invoice carries one zero-priced line. Contract and
    # evidence: docs/integrations/jinius.md, docs/validation/jinius-sandbox.md.
    module Jinius
      ROUTE = "POST order".freeze
      CREATE_ROUTE = "POST /v3/invoices".freeze
      HOSTS = %w[api.integration.platform.cy].freeze
      BASE_URL = "https://api.integration.platform.cy".freeze
      # Env suffix => Jinius field suffix (issuerVatNumber, recipientTaxIdNumber, ...).
      PARTY_FIELDS = { "VAT_NUMBER" => "VatNumber", "TAX_ID_NUMBER" => "TaxIdNumber",
                       "COMPANY_REGISTRATION_NUMBER" => "CompanyRegistrationNumber" }.freeze

      module_function

      def order(offer:, customer:, reference:, http: nil)
        return Simulated.result(provider: "jinius", route: ROUTE, amount_cents: 0, detail: detail(offer)) unless Config.mode(:jinius) == :live

        missing = missing_config
        return live_result("failed", CREATE_ROUTE, offer, error: "Jinius live configuration missing: #{missing.join(', ')}") if missing.any?

        Client.new(http).reserve(offer: offer, customer: customer, reference: reference, detail: detail(offer))
      end

      # Names (never values) of the variables live mode still needs.
      def missing_config
        missing = %w[JINIUS_BASE_URL JINIUS_CLIENT_ID JINIUS_CLIENT_SECRET].select { |name| ENV[name].blank? }
        missing << "JINIUS_BASE_URL (must be #{BASE_URL})" if ENV["JINIUS_BASE_URL"].present? && base_url != BASE_URL
        %w[ISSUER RECIPIENT].each do |side|
          names = PARTY_FIELDS.keys.map { |key| party_var(side, key) }
          missing << "two of #{names.join(', ')}" if names.count { |name| ENV[name].present? } < 2
        end
        missing
      end

      def base_url = ENV["JINIUS_BASE_URL"].to_s.chomp("/")

      def party_var(side, key) = "JINIUS_#{side}_#{key}"

      # Taxation identifiers of one side as Jinius field suffixes, blanks dropped.
      def party(side)
        PARTY_FIELDS.each_with_object({}) do |(key, field), out|
          value = ENV[party_var(side, key)].to_s.strip
          out[field] = value if value.present?
        end
      end

      def detail(offer)
        offer = offer.to_h.with_indifferent_access
        "#{offer[:name]} #{offer[:wh_month].to_i / 1000} kWh"
      end

      def live_result(status, route, offer, http_status: nil, reference: nil, error: nil, response: {})
        Result.new(mode: "live", status: status, route: route, http_status: http_status, reference: reference,
                   amount_cents: 0, error: error, detail: detail(offer), response: response)
      end

      # A refused step: carries the HTTP status and the Jinius error code.
      class Refused < StandardError
        attr_reader :step, :http_status, :code

        def initialize(step, http_status, code)
          @step = step
          @http_status = http_status
          @code = code
          super("Jinius #{step} refused: HTTP #{http_status}#{" #{code}" if code.present?}")
        end
      end

      class Client
        def initialize(http = nil)
          @http = http || Http.new(allowed_hosts: HOSTS)
        end

        # Never retries the create. Only a document that was read back is completed.
        def reserve(offer:, customer:, reference:, detail:)
          token = access_token
          status, body = create(token, document(offer, customer, reference, detail))
          created = parse(body)
          id = created["id"].to_s
          if id.blank?
            return Jinius.live_result("unknown", CREATE_ROUTE, offer, http_status: status,
                                      error: "Jinius accepted the invoice but returned no id", response: summary(created))
          end

          read_status, read_body = read(token, id)
          stored = parse(read_body)
          unless read_status == 200 && stored["id"].to_s == id
            return Jinius.live_result("unknown", CREATE_ROUTE, offer, http_status: status, reference: id,
                                      error: "Jinius invoice #{id} created but read back gave HTTP #{read_status}",
                                      response: summary(created).merge("read_http_status" => read_status))
          end

          Jinius.live_result("completed", CREATE_ROUTE, offer, http_status: status, reference: id,
                             response: summary(stored).merge("read_route" => "GET /v3/invoices/{id}", "read_http_status" => read_status))
        rescue Refused => e
          Jinius.live_result(refusal_status(e), e.step == "token" ? "POST /oauth/token" : CREATE_ROUTE,
                             offer, http_status: e.http_status, error: e.message)
        rescue Http::SentError => e
          Jinius.live_result("unknown", @step_route || CREATE_ROUTE, offer, error: "#{e.class.name}: #{e.message}")
        rescue Http::Error => e
          Jinius.live_result("failed", @step_route || CREATE_ROUTE, offer, error: "#{e.class.name}: #{e.message}")
        end

        # Lists our issued documents (receivables), newest page first.
        def receivables(page_size: 50)
          token = access_token
          status, _headers, body = @http.request(:get, "#{Jinius.base_url}/v3/invoices/receivable?page=1&pageSize=#{page_size.to_i}",
                                       headers: auth(token))
          raise Refused.new("receivable list", status, parse(body)["StatusCode"]) unless status == 200

          parse(body)["documents"] || []
        end

        # The invoice body (field names as in Jinius responses).
        def document(offer, customer, reference, detail)
          offer = offer.to_h.with_indifferent_access
          today = Time.now.utc.to_date
          body = {
            "documentNumber" => "EX-#{reference}",
            "currency" => "EUR",
            "issueDate" => day(today),
            "dueDate" => day(today + 30),
            "description" => "Energy X energy pack reservation for #{customer}: #{detail}. Energy is rated when used.",
            "orderReference" => reference.to_s,
            "lineItems" => [ {
              "code" => offer[:id].to_s, "description" => "#{detail} energy pack (reservation, €0)", "quantity" => 1,
              "unit" => "Pieces", "price" => 0, "taxPercentage" => "NineteenPercent", "discount" => 0,
              "lineTotal" => 0, "taxAmount" => 0
            } ],
            "net" => 0, "vatAmount" => 0, "totalAmount" => 0, "discount" => 0, "initial" => 0
          }
          Jinius.party("ISSUER").each { |field, value| body["issuer#{field}"] = value }
          Jinius.party("RECIPIENT").each { |field, value| body["recipient#{field}"] = value }
          body
        end

        private

        def access_token
          @step_route = "POST /oauth/token"
          status, _headers, body = @http.request(:post, "#{Jinius.base_url}/oauth/token",
                                       headers: { "content-type" => "application/x-www-form-urlencoded" },
                                       body: { "grant_type" => "client_credentials", "client_id" => ENV["JINIUS_CLIENT_ID"],
                                               "client_secret" => ENV["JINIUS_CLIENT_SECRET"] })
          token = parse(body)["access_token"]
          raise Refused.new("token", status, nil) unless status == 200 && token.present?

          token
        end

        def create(token, document)
          @step_route = CREATE_ROUTE
          status, _headers, body = @http.request(:post, "#{Jinius.base_url}/v3/invoices", headers: auth(token), body: document,
                                                 read_timeout: 20)
          raise Refused.new("invoice", status, parse(body)["StatusCode"]) unless status.between?(200, 299)

          [ status, body ]
        end

        # A read after the create: a timeout here leaves the outcome unknown, never failed.
        def read(token, id)
          status, _headers, body = @http.request(:get, "#{Jinius.base_url}/v3/invoices/#{URI.encode_www_form_component(id)}",
                                                 headers: auth(token))
          [ status, body ]
        rescue Http::Error => e
          [ nil, { "error" => e.class.name }.to_json ]
        end

        # 4xx: refused. A 5xx on the create may still have written the invoice: unknown.
        def refusal_status(error)
          return "refused" if error.http_status.to_i.between?(400, 499)

          error.step == "invoice" ? "unknown" : "failed"
        end

        def auth(token) = { "authorization" => "Bearer #{token}", "accept" => "application/json" }

        def day(date) = "#{date.iso8601}T00:00:00Z"

        def parse(body)
          parsed = JSON.parse(body.to_s)
          parsed.is_a?(Hash) ? parsed : {}
        rescue JSON::ParserError
          {}
        end

        def summary(doc)
          doc.slice("id", "documentNumber", "status", "totalAmount", "currency", "issueDate", "orderReference")
        end
      end
    end
  end
end
