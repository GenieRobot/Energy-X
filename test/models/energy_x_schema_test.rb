require "test_helper"

class EnergyXSchemaTest < ActiveSupport::TestCase
  TABLES = %w[runs ticks projects contributions pack_orders provider_operations
              audit_records ledger_events chain_ops].freeze

  def connection = ActiveRecord::Base.connection

  def insert(table, attributes)
    now = Time.current
    model = table.classify.constantize
    model.insert_all!([ attributes.merge(created_at: now, updated_at: now) ])
  end

  def project_attributes(overrides = {})
    { code: "EX-01-B", slug: "ex-01-b", name: "Solar-side battery · Next to PV plant 1",
      category: "B", site: "Next to PV plant 1", capacity_wh: 5_000_000,
      goal_cents: 100_000_000, raised_cents: 0, holders_count: 0, status: "funding",
      seeded: false, token_id: 1 }.merge(overrides)
  end

  def operation_attributes
    { provider: "boc", action: "payment", event_key: "k-1", mode: "simulated",
      status: "completed", route: "POST /payments", latency_ms: 12, response: {} }
  end

  test "all nine tables exist" do
    TABLES.each { |table| assert connection.table_exists?(table), table }
  end

  test "only one run with slug demo" do
    insert("runs", slug: "demo", step_index: 0, state: {})
    assert_raises(ActiveRecord::RecordNotUnique) { insert("runs", slug: "demo", step_index: 0, state: {}) }
  end

  test "provider and event_key are unique together" do
    insert("provider_operations", operation_attributes)
    assert_raises(ActiveRecord::RecordNotUnique) { insert("provider_operations", operation_attributes) }
  end

  test "raised_cents cannot exceed goal_cents" do
    assert_raises(ActiveRecord::StatementInvalid) do
      insert("projects", project_attributes(raised_cents: 100_000_001))
    end
  end

  test "audit_records store the hash column without breaking Object#hash" do
    digest = "a" * 64
    record = AuditRecord.create!(seq: 1, kind: "Genesis", text: "Energy X audit chain started",
                                 step: 0, prev_hash: "0" * 64, hash: digest)

    assert_equal digest, record[:hash]
    assert_equal digest, AuditRecord.find_by!(hash: digest)[:hash]
    assert_kind_of Integer, record.hash
    assert_raises(ActiveRecord::RecordNotUnique) do
      AuditRecord.create!(seq: 2, kind: "Anchor", text: "x", step: 4, prev_hash: digest, hash: digest)
    end
  end

  test "chain_ops dedupe_key is unique" do
    attributes = { kind: "mint", dedupe_key: "mint:1", payload: {}, status: "pending", attempts: 0 }
    insert("chain_ops", attributes)
    assert_raises(ActiveRecord::RecordNotUnique) { insert("chain_ops", attributes) }
  end
end
