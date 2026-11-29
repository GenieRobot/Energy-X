class PoolComponent < ApplicationComponent
  RING_ARC = 305.4
  MODE_COLORS = {
    "GRID SUPPORT" => "#7FE3DD",
    "CHARGING" => "#7FE3DD",
    "DISCHARGING" => "#A9C8F5"
  }.freeze

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  private

  attr_reader :snapshot

  def pool_spec
    pool = snapshot.dig("pool")
    "#{pool['units']} battery · #{number_with_precision(pool['capacity_wh'] / 1_000_000.0, precision: 2, strip_insignificant_zeros: true)} MWh · " \
      "#{number_with_precision(pool['power_w'] / 1_000_000.0, precision: 2, strip_insignificant_zeros: true)} MW"
  end

  def ring_dash
    pool = snapshot.dig("pool")
    above_floor = pool["capacity_wh"] - pool["floor_wh"]
    "#{format("%.1f", pool['stored_wh'].fdiv(above_floor) * RING_ARC)} 339.3"
  end

  def mode_color
    MODE_COLORS.fetch(pool_mode, "#C6D3DC")
  end

  def pool_mode
    snapshot.dig("pool", "mode")
  end

  def indicated_kwh
    kwh(snapshot.dig("pool", "stored_wh") + snapshot.dig("pool", "floor_wh"))
  end

  def eat_kwh
    kwh(snapshot.dig("pool", "stored_wh"))
  end

  # Charge input when the pool is not discharging, otherwise the discharge sum, in Wh per step.
  def power_wh
    now = snapshot.dig("now")
    discharge = now["lights_wh"] + now["packs_wh"] + now["export_wh"]
    discharge.positive? ? -discharge : now["charge_in_wh"]
  end

  def power_pct
    pool_step_wh = snapshot.dig("pool", "power_w") / 4.0
    return 0.0 unless pool_step_wh.positive?

    [50.0, power_wh.abs / pool_step_wh * 50].min
  end

  def power_bar_left
    power_wh.negative? ? "#{format('%.1f', 50 - power_pct)}%" : "50%"
  end

  def power_bar_color
    power_wh.negative? ? "#6A9BEA" : "#4FC3F7"
  end

  def power_text
    "#{mw(power_wh)} MW"
  end

  def soc_pct
    snapshot.dig("pool", "soc_pct")
  end

  def today_tiles
    today = snapshot.dig("today")
    [
      ["Stored", today["charge_in_wh"], "#4FC3F7"],
      ["Curtailed", today["curtailed_wh"], "#E0603F"],
      ["Unmet", today["unmet_wh"], "#8FA3B3"],
      ["Streetlights", today["lights_wh"], "#C9921C"],
      ["EnergyPass", today["packs_wh"], "#6A9BEA"],
      ["To grid", today["grid_wh"], "#4CC38A"]
    ]
  end

  def jinius
    snapshot.dig("api", "jinius")
  end

  def jinius_line
    return "no request yet · reserve a pack on the phone" unless jinius

    [jinius["status"], jinius["reference"], jinius["detail"]].compact.join(" · ")
  end

  def jinius_color
    jinius ? "#7FE3DD" : "#C6D3DC"
  end

  def pack_customers
    number_with_delimiter(snapshot.dig("packs", "customers"))
  end

  def pack_mwh
    format("%.1f", snapshot.dig("packs", "reserved_wh_month") / 1_000_000.0)
  end

  def eleni_ert
    kwh(snapshot.dig("eleni", "ert_wh"))
  end

  def eleni_ert_issued
    kwh(snapshot.dig("eleni", "ert_issued_wh"))
  end

  def eleni_tokens
    number_with_delimiter(snapshot.dig("eleni", "tokens"))
  end
end
