require "json"

module EnergyX
  module Providers
    # The prepared Bank of Cyprus payment: initiated ahead of the pitch, approved once by a person in a
    # browser, executed by Boc.pay. State lives in a git-ignored file with mode 600; it holds a user
    # token, so nothing from it is ever printed except status, amount and expiry.
    module BocConsent
      DEFAULT_PATH = "tmp/boc_prepared.json".freeze
      DEFAULT_DETAILS = "Energy X EX-01-B".freeze

      class Error < StandardError; end

      class << self
        attr_writer :path

        def path
          Pathname(@path || Rails.root.join(DEFAULT_PATH))
        end
      end

      module_function

      # Initiates a payment and stores it; returns the consent URL to open once in a browser.
      def prepare(amount_cents:, http: nil, now: Time.current)
        raise Error, "Bank of Cyprus live mode is off or variables are missing: #{missing.join(', ')}" unless Boc.live?

        payment_id, = Boc::Client.new(http).initiate(amount_cents: amount_cents, end_to_end_id: "EX-#{now.to_i}",
                                                     details: DEFAULT_DETAILS)
        write("payment_id" => payment_id, "amount_cents" => amount_cents, "prepared_at" => now.iso8601)
        Boc.consent_url(payment_id)
      end

      # Exchanges the code (or the full redirect URL) for the user token; returns its expiry.
      def confirm(input, http: nil, now: Time.current)
        prepared = read or raise Error, "no prepared payment: run energy_x:boc:prepare first"
        code = extract_code(input)
        token, expires_in = Boc::Client.new(http).user_token(code)
        expires_at = now + expires_in
        write(prepared.merge("user_token" => token, "expires_at" => expires_at.iso8601))
        expires_at
      end

      # Non-secret summary for the operator.
      def status(now: Time.current)
        prepared = read
        return { prepared: false, approved: false } unless prepared

        expires_at = prepared["expires_at"] && Time.iso8601(prepared["expires_at"])
        { prepared: true, approved: usable?(prepared, now), amount_cents: prepared["amount_cents"], expires_at: expires_at }
      end

      # Returns the approved payment for this amount and removes the file, so it is executed at most once.
      def claim(amount_cents:, now: Time.current)
        prepared = read
        return nil unless prepared && prepared["amount_cents"] == amount_cents && usable?(prepared, now)

        File.delete(path)
        prepared
      rescue Errno::ENOENT
        nil
      end

      def usable?(prepared, now)
        prepared["user_token"].present? && prepared["expires_at"].present? && Time.iso8601(prepared["expires_at"]) > now
      end

      def extract_code(input)
        text = input.to_s.strip
        raise Error, "the bank returned an error: start again with energy_x:boc:prepare" if text.include?("error=")

        code = text.include?("code=") ? URI.decode_www_form(URI(text).query.to_s).to_h["code"] : text
        raise Error, "no code found" if code.blank?

        code
      end

      def missing
        Boc::REQUIRED.reject { |name| ENV[name].present? } + (Config.mode(:boc) == :live ? [] : [ "ENERGY_X_BOC_MODE=live" ])
      end

      def read
        return nil unless path.file?

        JSON.parse(path.read)
      rescue JSON::ParserError
        nil
      end

      def write(data)
        FileUtils.mkdir_p(path.dirname)
        File.open(path, File::WRONLY | File::CREAT | File::TRUNC, 0o600) { |file| file.write(JSON.generate(data)) }
        File.chmod(0o600, path)
      end
    end
  end
end
