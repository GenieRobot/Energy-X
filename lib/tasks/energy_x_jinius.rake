namespace :energy_x do
  namespace :jinius do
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
