require_relative "../energy_x/database_environment"

namespace :energy_x do
  desc "Verify the isolated database: name, PostgreSQL 18.7, UTF8 and UTC"
  task verify_environment: :environment do
    expected = EnergyX::DatabaseEnvironment.database_name(Rails.env)
    facts = ActiveRecord::Base.connection_pool.with_connection do |connection|
      EnergyX::DatabaseEnvironment.verify!(connection, expected_database: expected)
    end
    puts "energy_x environment ok: #{facts.map { |key, value| "#{key}=#{value}" }.join(' ')}"
  rescue EnergyX::DatabaseEnvironment::Error => e
    abort e.message
  end
end

# Check the target before anything writes to it.
%w[db:migrate db:schema:load db:seed].each do |name|
  Rake::Task[name].enhance([ "energy_x:verify_environment" ]) if Rake::Task.task_defined?(name)
end
