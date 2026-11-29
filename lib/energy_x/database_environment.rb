# Resolves and verifies the isolated per-worktree database (T001).
#
# Plain Ruby with no Rails dependency: config/database.yml requires this file
# while the application is still booting.
module EnergyX
  module DatabaseEnvironment
    class Error < StandardError; end

    SLUG_PATTERN = /\A[a-z0-9_]{1,32}\z/
    LOCAL_ENVIRONMENTS = %w[development test].freeze
    PRODUCTION_DATABASE = "energy_x_production"
    SERVER_VERSION_NUM = 180_007 # PostgreSQL 18.7
    ENCODING = "UTF8"
    TIME_ZONE = "UTC"

    module_function

    def database_name(rails_env, env = ENV)
      rails_env = rails_env.to_s
      return PRODUCTION_DATABASE if rails_env == "production"

      unless LOCAL_ENVIRONMENTS.include?(rails_env)
        raise Error, "unsupported environment #{rails_env.inspect}"
      end
      if env["DATABASE_URL"].to_s != ""
        raise Error, "DATABASE_URL must not be set for local #{rails_env}; " \
                     "unset it and use ENERGY_X_DB_SLUG"
      end

      slug = env["ENERGY_X_DB_SLUG"].to_s
      if slug.empty?
        raise Error, "ENERGY_X_DB_SLUG is required for local #{rails_env} (for example t001_a)"
      end
      unless SLUG_PATTERN.match?(slug)
        raise Error, "ENERGY_X_DB_SLUG #{slug.inspect} is invalid: use 1-32 lowercase ASCII " \
                     "letters, digits or underscores"
      end

      "energy_x_#{slug}_#{rails_env}"
    end

    # Reads the facts verified before any write, from a live connection.
    def facts(connection)
      {
        server_version_num: connection.select_value("SHOW server_version_num").to_i,
        current_database: connection.select_value("SELECT current_database()"),
        server_encoding: connection.select_value("SHOW server_encoding"),
        client_encoding: connection.select_value("SHOW client_encoding"),
        time_zone: connection.select_value("SHOW TimeZone")
      }
    end

    # Returns a list of human-readable mismatches; empty when the server is acceptable.
    def problems(facts, expected_database:)
      expected = {
        server_version_num: SERVER_VERSION_NUM,
        current_database: expected_database,
        server_encoding: ENCODING,
        client_encoding: ENCODING,
        time_zone: TIME_ZONE
      }
      expected.filter_map do |key, want|
        got = facts[key]
        "#{key} is #{got.inspect}, expected #{want.inspect}" unless got == want
      end
    end

    def verify!(connection, expected_database:)
      found = facts(connection)
      mismatches = problems(found, expected_database: expected_database)
      raise Error, "database environment check failed: #{mismatches.join('; ')}" if mismatches.any?

      found
    end
  end
end
