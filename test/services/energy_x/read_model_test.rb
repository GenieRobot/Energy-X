require "test_helper"

class EnergyX::ReadModelTest < ActiveSupport::TestCase
  WALLET = "0x" + "a" * 40

  def fixture_hash = JSON.parse(file_fixture("energy_x/snapshot.json").read)

  # The same 168-step pre-run as EnergyX::Seed: from step 24, no project.
  def seed_run!(steps: 168, state: EnergyX::Tick.new_state)
    run = Run.create!(slug: "demo", step_index: state["step"], state: state)
    steps.times do
      state, row = EnergyX::Tick.step(state)
      run.ticks.create!(row.slice(*::Tick.column_names).except("id", "run_id", "created_at", "updated_at"))
      LedgerEvent.create!(step: row["step"], kind: row["event"], text: "x") if row["event"]
    end
    run.update!(step_index: state["step"], state: state)
    run
  end

  def shape(value)
    case value
    when Hash then value.transform_values { |v| shape(v) }
    when Array then value.empty? ? [] : [shape(value.first)]
    else nil
    end
  end

  def keys(value)
    case value
    when Hash then value.to_h { |k, v| [k, keys(v)] }
    when Array then value.empty? ? [] : [keys(value.first)]
    end
  end

  def assert_same_keys(expected, actual, path = "")
    if expected.is_a?(Hash) && actual.is_a?(Hash)
      assert_equal expected.keys.sort, actual.keys.sort, "keys differ at #{path.presence || 'root'}"
      expected.each { |k, v| assert_same_keys(v, actual[k], "#{path}/#{k}") }
    elsif expected.is_a?(Array) && actual.is_a?(Array) && expected.any? && actual.any?
      assert_same_keys(expected.first, actual.first, "#{path}[]")
    end
  end

  def no_floats?(value)
    case value
    when Float then false
    when Hash then value.values.all? { |v| no_floats?(v) }
    when Array then value.all? { |v| no_floats?(v) }
    else true
    end
  end

  def live_project!
    project = Project.create!(code: "EX-01-B", slug: "ex-01-b", name: "Solar-side battery · Next to PV plant 1", category: "B",
                              site: "Next to PV plant 1", capacity_wh: 5_000_000, goal_cents: 1_000_000, raised_cents: 1_000_000,
                              holders_count: 1, status: "live", seeded: true, token_id: 1)
    Contribution.create!(project: project, who: "Ελένη (you)", kind: "you", amount_cents: 25_000, wallet: WALLET, audit_seq: 1)
    project
  end

  setup do
    EnergyX::Audit.record(kind: "Genesis", text: "Energy X audit chain started", step: 24)
  end

  test "a seeded run has the keys of the fixture" do
    seed_run!
    snap = EnergyX::ReadModel.call
    expected = fixture_hash
    # api entries are null or optional-key hashes; compare every other key recursively
    assert_equal expected.keys.sort, snap.keys.sort
    expected.except("api").each { |k, v| assert_same_keys(v, snap[k], k) }
    assert_equal %w[boc jinius nokia open_meteo], snap["api"].keys.sort
  end

  test "after the pre-run curtailed 24 h is 12,455,010 and there is no project" do
    seed_run!
    snap = EnergyX::ReadModel.call
    assert_equal 12_455_010, snap["curtailed_24h_wh"]
    assert_equal 96, snap["history"].size
    assert_equal "none", snap["project"]["status"]
    assert_equal "No project yet", snap["project"]["name"]
    assert_empty snap["project"]["feed"]
    assert_equal 0, snap["pool"]["units"]
    assert_equal 192, snap["run"]["step_index"]
    assert_equal "00:00", snap["run"]["clock"]
    assert snap["checks"].all? { |c| c["ok"] }
    assert_equal [nil, nil, nil, nil], snap["api"].values
  end

  test "a live project, a pack order and a boc operation fill the snapshot" do
    state = EnergyX::Tick.new_state.merge("units" => 1, "stored" => 2_000_000, "pack_wh" => 150_000, "ert" => 150_000, "ert_issued" => 150_000,
                                          "eleni_tokens" => 250, "gain_total" => 2_000_000)
    run = seed_run!(steps: 3, state: state)
    project = live_project!
    run.update!(state: run.state.merge("focus_project_id" => project.id))
    PackOrder.create!(kind: "you", customers: 1, offer_id: "pkg-home-150kwh", wh_month: 150_000, lot_ref: "lot-000002")
    snap = EnergyX::ReadModel.call
    assert_equal 1, snap["pool"]["units"]
    assert_equal 150_000, snap["eleni"]["ert_issued_wh"]
    assert_equal 1, snap["packs"]["customers"]
    assert_equal 150_000, snap["packs"]["reserved_wh_month"]
    assert_equal "live", snap["project"]["status"]
    assert_equal 100, snap["project"]["pct"]
    assert_equal({ "live" => 1, "funding" => 0 }, snap["projects"])
    assert_nil snap["api"]["boc"]
    assert_equal "Ελένη (you)", snap["project"]["feed"].first["who"]
    assert_equal EnergyX::Audit.record(kind: "X", text: "y", step: 1).seq - 1, snap["project"]["feed"].first["audit_seq"]

    op = ProviderOperation.create!(provider: "boc", action: "pay", event_key: "k1", mode: "live", status: "completed", route: "POST /v1/payments",
                                   http_status: 201, reference: "DEMO-PAY-0001", amount_cents: 25_000, latency_ms: 1840)
    Contribution.first.update!(provider_operation: op)
    boc = EnergyX::ReadModel.call["api"]["boc"]
    assert_equal "completed", boc["status"]
    assert_equal "DEMO-PAY-0001", boc["reference"]
    assert_equal "live", boc["mode"]
    assert_not boc.key?("detail")
  end

  test "open_meteo entry carries the stored reading only when completed" do
    seed_run!(steps: 1)
    assert_nil EnergyX::ReadModel.call["api"]["open_meteo"]
    ProviderOperation.create!(provider: "open_meteo", action: "latest", event_key: "w1", mode: "live", status: "completed", route: "GET /v1/forecast",
                              response: { "temperature_c" => 24, "cloud_pct" => 10, "irradiance_wm2" => 612, "is_day" => 1, "observed_at" => "x", "source_time" => "y" })
    section = EnergyX::ReadModel.call["api"]["open_meteo"]
    assert_equal({ "temperature_c" => 24, "cloud_pct" => 10, "irradiance_wm2" => 612, "is_day" => 1, "observed_at" => "x" }, section["reading"])
    ProviderOperation.create!(provider: "open_meteo", action: "latest", event_key: "w2", mode: "live", status: "failed", route: "GET /v1/forecast", response: {})
    assert_nil EnergyX::ReadModel.call["api"]["open_meteo"]["reading"]
  end

  test "nokia stale is copied from the stored response" do
    seed_run!(steps: 1)
    ProviderOperation.create!(provider: "nokia", action: "latest", event_key: "n1", mode: "simulated", status: "completed", route: "GET reading",
                              latency_ms: 3, detail: "traffic_count 12 · observed 12:00 UTC",
                              response: { "value" => 12, "unit" => "count", "observed_at" => "12:00", "stale" => false })
    nokia = EnergyX::ReadModel.call["api"]["nokia"]
    assert_equal "traffic_count 12 · observed 12:00 UTC", nokia["detail"]
    assert_equal false, nokia["stale"]
    ProviderOperation.update_all(response: { "stale" => true })
    assert_equal true, EnergyX::ReadModel.call["api"]["nokia"]["stale"]
  end

  test "the audit list is built by hand with the real hash and a broken chain fails the check" do
    seed_run!(steps: 1)
    EnergyX::Audit.record(kind: "Purchase", text: "p", step: 25)
    snap = EnergyX::ReadModel.call
    assert_equal AuditRecord.order(:seq).last[:hash], snap["audit"].first["hash"]
    assert_equal 2, snap["audit"].first["seq"]
    AuditRecord.find_by!(seq: 1).update_column(:text, "tampered")
    assert_not EnergyX::ReadModel.call["checks"].last["ok"]
  end

  test "the snapshot survives JSON and holds no float" do
    seed_run!
    snap = EnergyX::ReadModel.call
    assert no_floats?(snap)
    assert_equal snap, JSON.parse(JSON.generate(snap))
  end

  test "a blackout fault shows the grid fault phase and lights off" do
    state = EnergyX::Tick.new_state.merge("blackout" => { "phase" => "fault", "n" => 0 })
    seed_run!(steps: 2, state: state)
    snap = EnergyX::ReadModel.call
    assert_equal "grid fault", snap["run"]["phase"]
    assert_equal "fault", snap["blackout"]["phase"]
    assert_equal 0, snap["city"]["lights_on_pct"]
  end

  test "after the real Seed, a live project and a pack order the snapshot matches the contract" do
    run = EnergyX::Seed.call
    snap = EnergyX::ReadModel.call
    assert_equal 12_455_010, snap["curtailed_24h_wh"]
    assert_equal "none", snap["project"]["status"]

    project = EnergyX::Funding.ensure_demo_project!
    EnergyX::Funding.contribute!(project: project, who: "Ελένη (you)", kind: "you", amount_cents: project.goal_cents)
    EnergyX::Packs.order!(run: run.reload, offer_id: "pkg-home-150kwh")
    snap = EnergyX::ReadModel.call
    assert_equal "live", snap["project"]["status"]
    assert_equal 1, snap["pool"]["units"]
    assert_equal 150_000, snap["eleni"]["ert_issued_wh"]
    assert_nil snap["api"]["boc"]
    assert_equal 1, snap["packs"]["customers"]
    assert no_floats?(snap)
    assert_same_keys(fixture_hash.except("api"), snap.except("api"))
  end
end
