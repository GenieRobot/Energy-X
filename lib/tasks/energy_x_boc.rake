namespace :energy_x do
  namespace :boc do
    consent = -> { EnergyX::Providers::BocConsent }
    failure = lambda do |error|
      abort "Bank of Cyprus: #{error.message}"
    end

    desc "Initiate a sandbox payment (amount in euros, default 250), add it to the queue, print its consent URL"
    task :prepare, [ :euros ] => :environment do |_task, args|
      euros = Integer(args[:euros].presence || "250", 10)
      url, payment_id = consent.call.prepare(amount_cents: euros * 100)
      puts "Prepared €#{euros}.00 as payment #{payment_id}. Open this URL once in a browser (login 999999 / 112233, OTP 123456), then run"
      puts "bin/rails \"energy_x:boc:confirm[<redirect URL or code>,#{payment_id}]\":"
      puts url
    rescue StandardError => e
      failure.call(e)
    end

    desc "Exchange the code (or the full https://localhost/?code=... URL) after the bank approval; second argument is the payment id"
    task :confirm, [ :code, :payment_id ] => :environment do |_task, args|
      expires_at = consent.call.confirm(args[:code], args[:payment_id])
      puts "approved · token expires at #{expires_at.iso8601}"
    rescue StandardError => e
      failure.call(e)
    end

    desc "List every prepared payment: id, amount, state, expiry, usable now"
    task status: :environment do
      entries = consent.call.status
      puts "no prepared payments" if entries.empty?
      entries.each do |item|
        puts "#{item[:payment_id]} · #{consent.call.cents(item[:amount_cents])} · #{item[:state]} · " \
             "expires #{item[:expires_at]&.iso8601 || '-'} · #{item[:usable] ? 'usable now' : 'not usable'}"
      end
    end

    desc "Drop expired approved entries; clear[all] drops everything"
    task :clear, [ :scope ] => :environment do |_task, args|
      all = args[:scope].to_s == "all"
      abort "Bank of Cyprus: unknown argument #{args[:scope]} (use all or nothing)" if args[:scope].present? && !all
      puts "removed #{consent.call.clear(all: all)} entries"
    end
  end
end
