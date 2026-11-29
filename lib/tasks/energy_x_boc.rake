namespace :energy_x do
  namespace :boc do
    consent = -> { EnergyX::Providers::BocConsent }
    failure = lambda do |error|
      abort "Bank of Cyprus: #{error.message}"
    end

    desc "Initiate a sandbox payment (amount in euros, default 250) and print the bank consent URL"
    task :prepare, [ :euros ] => :environment do |_task, args|
      euros = Integer(args[:euros].presence || "250", 10)
      url = consent.call.prepare(amount_cents: euros * 100)
      puts "Prepared €#{euros}.00. Open this URL once in a browser (login 999999 / 112233, OTP 123456), then run"
      puts "bin/rails \"energy_x:boc:confirm[<redirect URL or code>]\":"
      puts url
    rescue StandardError => e
      failure.call(e)
    end

    desc "Exchange the code (or the full https://localhost/?code=... URL) after the bank approval"
    task :confirm, [ :code ] => :environment do |_task, args|
      expires_at = consent.call.confirm(args[:code])
      puts "approved · token expires at #{expires_at.iso8601}"
    rescue StandardError => e
      failure.call(e)
    end

    desc "Show whether an approved, unexpired payment is ready"
    task status: :environment do
      state = consent.call.status
      if state[:prepared]
        puts "prepared · €#{state[:amount_cents] / 100}.#{format('%02d', state[:amount_cents] % 100)} · " \
             "#{state[:approved] ? 'approved' : 'not approved or expired'} · expires #{state[:expires_at]&.iso8601 || '-'}"
      else
        puts "no prepared payment"
      end
    end
  end
end
