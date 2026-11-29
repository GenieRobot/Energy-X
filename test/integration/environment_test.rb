require "test_helper"

class EnvironmentTest < ActiveSupport::TestCase
  DatabaseEnvironment = EnergyX::DatabaseEnvironment

  GOOD_FACTS = {
    server_version_num: 180_007,
    current_database: "energy_x_t001_a_test",
    server_encoding: "UTF8",
    client_encoding: "UTF8",
    time_zone: "UTC"
  }.freeze

  test "slug and environment select the isolated database" do
    env = { "ENERGY_X_DB_SLUG" => "t001_a" }

    assert_equal "energy_x_t001_a_test", DatabaseEnvironment.database_name("test", env)
    assert_equal "energy_x_t001_a_development", DatabaseEnvironment.database_name("development", env)
    # Repeating the resolution has no further effect.
    assert_equal "energy_x_t001_a_test", DatabaseEnvironment.database_name("test", env)
  end

  test "missing slug fails early" do
    error = assert_raises(DatabaseEnvironment::Error) { DatabaseEnvironment.database_name("test", {}) }
    assert_match "ENERGY_X_DB_SLUG is required", error.message
  end

  test "malformed slugs fail early" do
    [ "T001", "t001-a", "t001 a", "t001;drop", "é", "a" * 33, "a\n" ].each do |slug|
      assert_raises(DatabaseEnvironment::Error, slug.inspect) do
        DatabaseEnvironment.database_name("test", { "ENERGY_X_DB_SLUG" => slug })
      end
    end
    assert_equal "energy_x_#{'a' * 32}_test",
      DatabaseEnvironment.database_name("test", { "ENERGY_X_DB_SLUG" => "a" * 32 })
  end

  test "DATABASE_URL is rejected for local development and test" do
    env = { "ENERGY_X_DB_SLUG" => "t001_a", "DATABASE_URL" => "postgres://localhost/shared" }

    %w[development test].each do |rails_env|
      error = assert_raises(DatabaseEnvironment::Error) { DatabaseEnvironment.database_name(rails_env, env) }
      assert_match "DATABASE_URL", error.message
    end
  end

  test "production uses the dedicated database regardless of slug" do
    assert_equal "energy_x_production",
      DatabaseEnvironment.database_name("production", { "ENERGY_X_DB_SLUG" => "t001_a" })
  end

  test "matching server facts pass" do
    assert_empty DatabaseEnvironment.problems(GOOD_FACTS, expected_database: "energy_x_t001_a_test")
  end

  test "unexpected server version, database, encoding or time zone is reported" do
    {
      server_version_num: 180_006,
      current_database: "energy_x_other_test",
      server_encoding: "SQL_ASCII",
      client_encoding: "LATIN1",
      time_zone: "Asia/Nicosia"
    }.each do |key, bad|
      problems = DatabaseEnvironment.problems(GOOD_FACTS.merge(key => bad), expected_database: "energy_x_t001_a_test")
      assert_equal 1, problems.size, key
      assert_match key.to_s, problems.first
    end
  end

  test "verify! raises on a failed dependency without writing" do
    wrong_server = Struct.new(:facts) do
      def select_value(sql) = facts.fetch(sql)
    end.new({
      "SHOW server_version_num" => "170004",
      "SELECT current_database()" => "energy_x_t001_a_test",
      "SHOW server_encoding" => "UTF8",
      "SHOW client_encoding" => "UTF8",
      "SHOW TimeZone" => "UTC"
    })

    error = assert_raises(DatabaseEnvironment::Error) do
      DatabaseEnvironment.verify!(wrong_server, expected_database: "energy_x_t001_a_test")
    end
    assert_match "server_version_num is 170004, expected 180007", error.message
  end

  test "the connected test database is the isolated one" do
    expected = DatabaseEnvironment.database_name("test")
    facts = ActiveRecord::Base.connection_pool.with_connection { |c| DatabaseEnvironment.facts(c) }

    # Parallel test workers append "-<n>" to the database name.
    assert_match(/\A#{Regexp.escape(expected)}(-\d+)?\z/, facts[:current_database])
    assert_empty DatabaseEnvironment.problems(facts, expected_database: facts[:current_database])
  end
end
