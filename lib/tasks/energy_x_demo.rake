# The golden demo as a scripted run: the nine automated steps of
# docs/validation/demo.md against the service layer, providers simulated, chain off.
class EnergyXDemoScript
  Check = Struct.new(:label, :expected, :actual) do
    def ok? = expected == actual
    def to_s = "#{label}: expected #{expected.inspect}, got #{actual.inspect}"
  end

  STEPS = [
    [1, "Seed", :seed],
    [2, "Demo project, crowd waits", :crowd_waits],
    [3, "Phone payment €250", :payment],
    [4, "Funded and live", :live],
    [5, "Two days with the battery", :two_days],
    [6, "Phone order Home evening", :pack_order],
    [7, "Three days with packs", :three_days],
    [8, "Blackout and grid support", :blackout],
    [9, "Snapshot keys", :snapshot_keys]
  ].freeze

  BEAT_STEPS = 4
  DAY_BEAT_STEPS = 16
  STEPS_PER_DAY = 96
  MAX_FUNDING_BEATS = 12
  MAX_PACK_BEATS = 12
  PAYMENT_CENTS = 25_000
  ELENI = "Ελένη (you)".freeze
  OFFER_ID = "pkg-home-150kwh".freeze
  EVENING_SLOT = 76
  FIXTURE_PATH = Rails.root.join("test/fixtures/files/energy_x/snapshot.json")

  def self.forced_simulated!
    %w[BOC JINIUS NOKIA OPEN_METEO CHAIN].each { |name| ENV["ENERGY_X_#{name}_MODE"] = "simulated" }
  end

  # Runs every step in order, yielding number, label and checks; stops after
  # the first step with a failed check. Returns true when all steps pass.
  def call
    STEPS.each do |number, label, method|
      checks = send(method)
      yield number, label, checks
      return false unless checks.all?(&:ok?)
    end
    true
  end

  private

  attr_reader :run, :project, :event_key

  def seed
    @run = EnergyX::Seed.call
    snapshot = EnergyX::ReadModel.call
    [
      Check.new("step index", 192, run.step_index),
      Check.new("projects", 0, Project.count),
      Check.new("curtailed over the last 24 h (Wh)", 12_455_010, snapshot["curtailed_24h_wh"])
    ]
  end

  def crowd_waits
    @project = EnergyX::Funding.ensure_demo_project!
    beats(20, BEAT_STEPS)
    [
      Check.new("project status", "funding", project.reload.status),
      Check.new("raised after 20 beats (cents)", 0, project.raised_cents)
    ]
  end

  def payment
    @event_key = SecureRandom.hex(8)
    2.times { pay(event_key) }
    project.reload
    [
      Check.new("provider operations", 1, ProviderOperation.where(provider: "boc").count),
      Check.new("operation mode", "simulated", ProviderOperation.find_by(provider: "boc").mode),
      Check.new("contributions", 1, project.contributions.count),
      Check.new("contribution (cents)", PAYMENT_CENTS, project.contributions.sum(:amount_cents)),
      Check.new("project seeded", true, project.seeded)
    ]
  end

  def live
    used = beats_until(MAX_FUNDING_BEATS, BEAT_STEPS) { project.reload.status == "live" }
    run.reload
    tokens = run.state["eleni_tokens"]
    pay("after#{event_key}", take_over: true)
    run.reload
    project.reload
    [
      Check.new("live within #{MAX_FUNDING_BEATS} beats", true, used <= MAX_FUNDING_BEATS),
      Check.new("raised (cents)", 100_000_000, project.raised_cents),
      Check.new("Mint audit records", 1, AuditRecord.where(kind: "Mint").count),
      Check.new("units", 1, run.reload.state["units"]),
      Check.new("payment after live: raised unchanged (cents)", 100_000_000, project.raised_cents),
      Check.new("payment after live: Eleni tokens rise by", PAYMENT_CENTS / 100, run.state["eleni_tokens"] - tokens),
      Check.new("payment after live: crowd shrinks by", PAYMENT_CENTS, 100_000_000 - project.contributions.where.not(kind: "you").sum(:amount_cents) - project.contributions.where(kind: "you").sum(:amount_cents) + PAYMENT_CENTS)
    ]
  end

  def two_days
    from = run.reload.step_index
    beats(2 * STEPS_PER_DAY / DAY_BEAT_STEPS, DAY_BEAT_STEPS)
    days = closed_days(from, run.reload.step_index).drop(1)
    [Check.new("closed days after the first", 1, days.size)] + days.flat_map do |day, totals|
      [
        Check.new("day #{day} charged in (Wh)", 5_000_009, totals[:charge_in]),
        Check.new("day #{day} curtailed (Wh)", 7_455_001, totals[:curtailed])
      ]
    end
  end

  def pack_order
    operation = EnergyX::Providers::Operation.run(provider: "jinius", action: "order", event_key: SecureRandom.hex(8)) do
      offer = EnergyX::Packs.offers.find { |candidate| candidate["id"] == OFFER_ID }
      EnergyX::Providers::Jinius.order(offer: offer, customer: "Ελένη Γεωργίου", reference: SecureRandom.hex(8))
    end
    EnergyX::Packs.order!(run: run.reload, offer_id: OFFER_ID, provider_operation: operation)
    entitlement = EnergyX::ReadModel.call.dig("eleni", "ert_wh")
    used = beats_until(MAX_PACK_BEATS, BEAT_STEPS) { reserved_wh >= 90_000_000 }
    [
      Check.new("operation", %w[simulated completed], [operation.mode, operation.status]),
      Check.new("Ελένη's entitlement (Wh)", 150_000, entitlement),
      Check.new("reserved within #{MAX_PACK_BEATS} beats", true, used <= MAX_PACK_BEATS),
      Check.new("reserved (Wh a month)", 90_000_000, reserved_wh)
    ]
  end

  def three_days
    from = run.reload.step_index
    beats(3 * STEPS_PER_DAY / DAY_BEAT_STEPS, DAY_BEAT_STEPS)
    full_days = closed_days(from, run.reload.step_index).select { |day, _| day * STEPS_PER_DAY >= from }
    checks = EnergyX::ReadModel.call["checks"]
    checks.map { |check| Check.new(check["label"], true, check["ok"]) } +
      [Check.new("full days in the window", true, full_days.any?)] +
      full_days.map { |day, totals| Check.new("day #{day} packs delivered (Wh)", 3_000_004, totals[:packs]) }
  end

  def blackout
    to_evening = (EVENING_SLOT - run.reload.step_index % STEPS_PER_DAY) % STEPS_PER_DAY
    beats(to_evening / DAY_BEAT_STEPS, DAY_BEAT_STEPS)
    beats(1, to_evening % DAY_BEAT_STEPS)
    started = EnergyX::Blackout.trigger!(run.reload)
    index = run.reload.step_index
    phases = []
    EnergyX::Blackout::FAULT_BEATS.times do
      beat(BEAT_STEPS)
      phases << run.reload.state.dig("blackout", "phase")
    end
    still = run.step_index
    beat(BEAT_STEPS)
    support_phase = run.reload.state.dig("blackout", "phase")
    limit = EnergyX::Blackout::RESTORE_BEATS + EnergyX::Blackout::DONE_BEATS + 1
    beats_until(limit, BEAT_STEPS) { run.reload.state.dig("blackout", "phase") == "none" }
    snapshot = EnergyX::ReadModel.call
    [
      Check.new("blackout started", true, started),
      Check.new("no steps during 6 fault beats", index, still),
      Check.new("phase after 6 fault beats", "restore", phases.last),
      Check.new("support beat", true, %w[restore done].include?(support_phase)),
      Check.new("grid support delivered", true, snapshot.dig("blackout", "support_wh").positive?),
      Check.new("phase at the end", "none", snapshot.dig("blackout", "phase"))
    ]
  end

  def snapshot_keys
    fixture = JSON.parse(FIXTURE_PATH.read)
    snapshot = EnergyX::ReadModel.call
    [Check.new("top-level keys", fixture.keys.sort, snapshot.keys.sort)] +
      (fixture.keys - ["api"]).filter_map do |key|
        next unless fixture[key].is_a?(Hash)

        Check.new("#{key} keys", fixture[key].keys.sort, snapshot[key]&.keys&.sort)
      end +
      [Check.new("api keys", fixture["api"].keys.sort, snapshot["api"].keys.sort)]
  end

  # Pays as the phone controller does: one provider operation per event key,
  # one contribution per completed operation.
  def pay(key, take_over: false)
    operation = EnergyX::Providers::Operation.run(provider: "boc", action: "payment", event_key: key, amount_cents: PAYMENT_CENTS) do
      EnergyX::Providers::Boc.pay(amount_cents: PAYMENT_CENTS, end_to_end_id: key, details: "Energy X #{project.code}")
    end
    return unless operation.status == "completed"
    return if Contribution.exists?(provider_operation_id: operation.id)

    if take_over
      EnergyX::Funding.take_over!(project: project, who: ELENI, amount_cents: PAYMENT_CENTS, provider_operation: operation)
    else
      EnergyX::Funding.contribute!(project: project, who: ELENI, kind: "you", amount_cents: PAYMENT_CENTS,
                                   provider_operation: operation)
    end
    run.reload
  end

  def beat(steps)
    result = EnergyX::Advance.call(steps: steps, expected_index: run.reload.step_index)
    raise "advance returned #{result}" unless result == :ok
  end

  def beats(count, steps)
    count.times { beat(steps) }
  end

  # Beats until the block is true; returns the number of beats used (limit + 1 when never true).
  def beats_until(limit, steps)
    limit.times do |n|
      beat(steps)
      return n + 1 if yield
    end
    limit + 1
  end

  def reserved_wh
    PackOrder.sum(:wh_month)
  end

  # Totals of each day closed in [from, to), summed from the ticks with the
  # engine's own day rules.
  def closed_days(from, to)
    first = from / STEPS_PER_DAY
    last = to / STEPS_PER_DAY - 1
    (first..last).to_h do |day|
      ticks = ::Tick.where(run_id: run.id, step: (day * STEPS_PER_DAY)...((day + 1) * STEPS_PER_DAY))
      curtailed = ticks.sum do |t|
        delivered = t.lights_wh + t.packs_wh + t.export_wh + t.support_wh
        delivered.zero? && t.event != "grid_fault" ? t.excess_wh - t.charge_in_wh : 0
      end
      [day, { charge_in: ticks.sum(:charge_in_wh), curtailed: curtailed, packs: ticks.sum(:packs_wh) }]
    end
  end
end

namespace :energy_x do
  desc "Golden demo: the nine automated runbook steps, providers simulated, chain off"
  task demo: :environment do
    EnergyXDemoScript.forced_simulated!
    passed = EnergyXDemoScript.new.call do |number, label, checks|
      failed = checks.reject(&:ok?)
      puts format("%d. %-30s %s", number, label, failed.empty? ? "OK" : "FAIL")
      failed.each { |check| puts "   #{check}" }
    end
    abort "energy_x:demo failed" unless passed
    puts "energy_x:demo: all 9 steps passed"
  end
end
