# Right half of the waste slide: curtailment over the last 24 hours, from the snapshot only.
class WasteSlideComponent < ApplicationComponent
  EUR_PER_MWH_CENTS = 183
  CO2_PERMIT_EUR_PER_MWH = 49
  CO2_T_PER_MWH_TENTHS = 65
  WASTE_RED = "#FFB59E".freeze
  WASTE_AMBER = "#FFD27A".freeze

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  private

  def history
    @history ||= Array(@snapshot["history"])
  end

  def now
    @now ||= @snapshot["now"] || {}
  end

  def curtailed_wh
    @snapshot["curtailed_24h_wh"].to_i
  end

  def chart_path
    @chart_path ||= EnergyX::ChartPath.new(history, height: 90, max: ChartsComponent::SOLAR_MAX)
  end

  def chart
    p = chart_path
    to_grid = ->(r) { r["gen_wh"] - r["excess_wh"] }
    charging = ->(r) { r["gen_wh"] - r["excess_wh"] + r["charge_in_wh"] }
    gen = ->(r) { r["gen_wh"] }
    zero = ->(_r) { 0 }
    { value: "#{mw(now['gen_wh'].to_i)} MW", grid: p.grid,
      fed: p.area(zero, to_grid), charging: p.area(to_grid, charging), curtailed: p.area(charging, gen),
      limit: p.hline(@snapshot["grid_limit_wh_per_step"].to_i) }
  end

  def weather = @snapshot.dig("api", "open_meteo")

  # The reading is shown only when stored, completed and present; anything else is "unavailable".
  def weather_reading
    return unless weather && weather["status"] == "completed"

    weather["reading"].presence
  end

  def grid_limit_mw
    mw(@snapshot["grid_limit_wh_per_step"].to_i)
  end

  def stats
    wh = curtailed_wh
    [["Curtailed · last 24 h", "#{mwh(wh)} MWh", WASTE_RED],
     ["Lost market value · last 24 h", eur(wh * EUR_PER_MWH_CENTS / 10_000), WASTE_RED],
     ["Extra CO₂ permits · last 24 h", eur(wh * CO2_PERMIT_EUR_PER_MWH / 10_000), WASTE_AMBER],
     ["Extra CO₂ emitted · last 24 h", co2_tonnes(wh), WASTE_AMBER]]
  end

  # Tonnes at 0.65 t per MWh, one decimal, rounded half away from zero.
  def co2_tonnes(wh)
    tenths = rounded_div(wh * CO2_T_PER_MWH_TENTHS, 10_000_000)
    "#{tenths / 10}.#{tenths % 10} t"
  end
end
