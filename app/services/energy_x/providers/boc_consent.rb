require "json"

module EnergyX
  module Providers
    # The prepared Bank of Cyprus payments: initiated ahead of the pitch, approved once each by a person in
    # a browser, executed one per Invest tap by Boc.pay. State is a JSON list in a git-ignored file with
    # mode 600 (path overridable with BOC_PREPARED_PATH); entries hold user tokens, so nothing from them is
    # ever printed except id, amount, state and expiry. Every change runs under a file lock.
    module BocConsent
      DEFAULT_PATH = "tmp/boc_prepared.json".freeze
      DEFAULT_DETAILS = "Energy X EX-01-B".freeze

      class Error < StandardError; end

      class << self
        attr_writer :path

        def path
          Pathname(@path.presence || ENV["BOC_PREPARED_PATH"].presence || Rails.root.join(DEFAULT_PATH))
        end
      end

      module_function

      # Initiates a payment and appends it; returns [consent URL, payment id].
      def prepare(amount_cents:, http: nil, now: Time.current)
        raise Error, "Bank of Cyprus live mode is off or variables are missing: #{missing.join(', ')}" unless Boc.live?

        payment_id, = Boc::Client.new(http).initiate(amount_cents: amount_cents, end_to_end_id: "EX-#{now.to_i}",
                                                     details: DEFAULT_DETAILS)
        locked do |entries|
          entries + [ { "payment_id" => payment_id, "amount_cents" => amount_cents, "created_at" => now.iso8601,
                        "state" => "initiated" } ]
        end
        [ Boc.consent_url(payment_id), payment_id ]
      end

      # Exchanges the code (or the full redirect URL) for the user token and marks the entry approved;
      # returns the expiry. Without a payment id the single initiated entry is used.
      def confirm(input, payment_id = nil, http: nil, now: Time.current)
        code = extract_code(input)
        entry = pick_for_confirm(payment_id.to_s.strip.presence)
        token, expires_in = Boc::Client.new(http).user_token(code)
        expires_at = now + expires_in
        locked do |entries|
          target = entries.find { |item| item["payment_id"] == entry["payment_id"] }
          raise Error, "payment #{entry['payment_id']} is gone from the store" unless target

          target.merge!("state" => "approved", "user_token" => token, "expires_at" => expires_at.iso8601)
          entries
        end
        expires_at
      end

      def pick_for_confirm(payment_id)
        entries = read
        raise Error, "no prepared payment: run energy_x:boc:prepare first" if entries.empty?

        if payment_id
          return entries.find { |item| item["payment_id"] == payment_id } || raise(Error, "unknown payment id #{payment_id}")
        end

        open = entries.select { |item| item["state"] == "initiated" }
        raise Error, "no initiated payment waiting for approval" if open.empty?
        return open.first if open.one?

        raise Error, "several payments await approval, name one: " + open.map { |item| "#{item['payment_id']} (#{cents(item['amount_cents'])})" }.join(", ")
      end

      # Non-secret list for the operator.
      def status(now: Time.current)
        read.map do |item|
          { payment_id: item["payment_id"], amount_cents: item["amount_cents"], state: item["state"],
            expires_at: item["expires_at"] && Time.iso8601(item["expires_at"]), usable: usable?(item, now) }
        end
      end

      # Drops approved entries whose token expired (and broken ones); everything with all: true.
      def clear(all: false, now: Time.current)
        removed = 0
        locked do |entries|
          kept = all ? [] : entries.select { |item| item["state"] == "initiated" || usable?(item, now) }
          removed = entries.size - kept.size
          kept
        end
        removed
      end

      # Returns the oldest approved, unexpired payment with exactly this amount and removes it from the
      # store before returning, so it is executed at most once, also when requests race.
      def claim(amount_cents:, now: Time.current)
        claimed = nil
        locked do |entries|
          index = entries.index { |item| item["amount_cents"] == amount_cents && usable?(item, now) }
          claimed = entries.delete_at(index) if index
          entries
        end
        claimed
      end

      def usable?(entry, now)
        entry["state"] == "approved" && entry["user_token"].present? && entry["expires_at"].present? &&
          Time.iso8601(entry["expires_at"]) > now
      rescue ArgumentError
        false
      end

      def cents(value) = format("EUR %d.%02d", value.to_i / 100, value.to_i % 100)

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

      # The list; the old single-object file counts as one entry.
      def read
        return [] unless path.file?

        data = JSON.parse(path.read)
        data = [ data ] if data.is_a?(Hash)
        return [] unless data.is_a?(Array)

        data.grep(Hash).map { |item| normalize(item) }
      rescue JSON::ParserError
        []
      end

      def normalize(item)
        item = item.dup
        item["created_at"] ||= item.delete("prepared_at")
        item["state"] ||= item["user_token"].present? ? "approved" : "initiated"
        item
      end

      # Runs the block with the entries under an exclusive lock and stores what it returns.
      def locked
        FileUtils.mkdir_p(path.dirname)
        File.open("#{path}.lock", File::RDWR | File::CREAT, 0o600) do |lock|
          lock.flock(File::LOCK_EX)
          write(yield(read))
        end
      end

      def write(entries)
        temp = Pathname("#{path}.#{Process.pid}.#{SecureRandom.hex(4)}.tmp")
        File.open(temp, File::WRONLY | File::CREAT | File::EXCL, 0o600) { |file| file.write(JSON.generate(entries)) }
        File.rename(temp, path)
      ensure
        File.delete(temp) if temp && File.exist?(temp)
      end
    end
  end
end
