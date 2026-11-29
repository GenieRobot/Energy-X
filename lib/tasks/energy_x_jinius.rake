namespace :energy_x do
  namespace :jinius do
    desc "List our issued Jinius documents live (id, number, status, amount)"
    task status: :environment do
      missing = %w[JINIUS_BASE_URL JINIUS_CLIENT_ID JINIUS_CLIENT_SECRET].select { |name| ENV[name].blank? }
      abort "missing #{missing.join(', ')}" if missing.any?

      docs = EnergyX::Providers::Jinius::Client.new.receivables
      puts "GET /v3/invoices/receivable → 200 · #{docs.size} document(s)"
      docs.each do |d|
        amount = format("%.2f", BigDecimal(d["totalAmount"].to_s).round(2))
        puts [d["id"], d["documentNumber"], d["status"], "#{amount} #{d['currency']}", d["issueDate"].to_s[0, 10],
              d.dig("recipientLegalEntityDetails", "registeredBusinessName")].join(" · ")
      end
    rescue EnergyX::Providers::Jinius::Refused, EnergyX::Providers::Http::Error => e
      abort e.message
    end

    desc "Print the last 10 Jinius callbacks"
    task callbacks: :environment do
      rows = JiniusCallback.newest.limit(10)
      puts "no callbacks received" if rows.empty?
      rows.each do |c|
        puts "##{c.id} #{c.received_at.utc.iso8601} #{c.http_method} #{c.content_type || '-'} secret_seen=#{c.secret_seen}#{' TRUNCATED' if c.truncated}"
        puts "  headers #{c.headers.to_json}"
        puts "  query   #{c.query.to_json}"
        puts "  body    #{c.body.to_s.gsub(/\s+/, ' ')[0, 300]}"
      end
    end
  end
end
