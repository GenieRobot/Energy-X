# Top bar of the deck: logo, five live tiles, simulation badge and clock.
# The play and speed buttons belong to ClockComponent (T127).
class HudComponent < ApplicationComponent
  DEMAND_KEYS = %w[lights_wh packs_wh export_wh support_wh].freeze

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  attr_reader :snapshot

  def step_index
    snapshot.dig("run", "step_index")
  end

  # Minute of the day, 0–1439, from "HH:MM".
  def minute
    hours, minutes = snapshot.dig("run", "clock").split(":").map(&:to_i)
    hours * 60 + minutes
  end

  def units
    snapshot.dig("pool", "units")
  end

  # Battery state for the 3D island: state of charge in percent, and which way energy moves this step.
  def soc
    snapshot.dig("pool", "soc_pct").to_f.round(1)
  end

  def battery_flow
    return "charge" if snapshot.dig("now", "charge_in_wh").to_f.positive?
    return "discharge" if DEMAND_KEYS.sum { |key| snapshot.dig("now", key).to_f }.positive?

    "idle"
  end

  def live
    snapshot.dig("projects", "live")
  end

  def funding
    snapshot.dig("projects", "funding")
  end

  def clock
    snapshot.dig("run", "clock")
  end

  def day_and_phase
    "Day #{snapshot.dig("run", "day") + 1} · #{snapshot.dig("run", "phase")}"
  end

  def demand_wh
    DEMAND_KEYS.sum { |key| snapshot.dig("now", key) }
  end

  def tiles
    [
      { label: "SOLAR NOW", value: mw(snapshot.dig("now", "gen_wh")), unit: "MW", color: "#FFD27A" },
      { label: "STORED TODAY", value: mwh(snapshot.dig("today", "charge_in_wh")), unit: "MWh", color: "#4FC3F7" },
      { label: "CURTAILED TODAY", value: mwh(snapshot.dig("today", "curtailed_wh")), unit: "MWh", color: "#E0603F" },
      { label: "DEMAND SERVED", value: mw(demand_wh), unit: "MW", color: "#6A9BEA" },
      { label: "PRICE INDEX", value: snapshot.dig("now", "price_eur_mwh").to_s, unit: "modelled", color: "#F4F8FA" }
    ]
  end
end
