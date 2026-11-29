class ChartsComponent < ApplicationComponent
  SOLAR_MAX = 937_500
  LEGEND_LIMIT = "┄ grid limit".freeze

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  def charts
    [solar_chart, storage_chart, soc_chart, price_chart]
  end

  private

  def history
    @history ||= Array(@snapshot["history"])
  end

  def now
    @now ||= @snapshot["now"] || {}
  end

  def path(height, max)
    EnergyX::ChartPath.new(history, height: height, max: max)
  end

  def solar_chart
    p = path(64, SOLAR_MAX)
    to_grid = ->(r) { r["gen_wh"] - r["excess_wh"] }
    charging = ->(r) { r["gen_wh"] - r["excess_wh"] + r["charge_in_wh"] }
    gen = ->(r) { r["gen_wh"] }
    zero = ->(_r) { 0 }
    { title: "Solar output · MW", value: "#{mw(now['gen_wh'].to_i)} MW", height: 64, grid: p.grid,
      areas: [[p.area(zero, to_grid), "#4CC38A"], [p.area(to_grid, charging), "#4FC3F7"],
              [p.area(charging, gen), "#E0603F"]],
      sep: p.line(to_grid), line: "", line_color: "none", limit: p.hline(@snapshot["grid_limit_wh_per_step"].to_i),
      legend: [["to grid", "#4CC38A"], ["battery charging", "#4FC3F7"], ["curtailed", "#E0603F"], [LEGEND_LIMIT, "transparent"]] }
  end

  def storage_chart
    max = [160_000, @snapshot.dig("pool", "power_w").to_i / 4].max
    p = path(64, max)
    lights = ->(r) { r["lights_wh"] }
    packs = ->(r) { r["lights_wh"] + r["packs_wh"] }
    grid = ->(r) { r["lights_wh"] + r["packs_wh"] + r["export_wh"] + r["support_wh"] }
    unmet = ->(r) { r["lights_wh"] + r["packs_wh"] + r["export_wh"] + r["support_wh"] + r["unmet_wh"] }
    zero = ->(_r) { 0 }
    total = now.values_at("lights_wh", "packs_wh", "export_wh", "support_wh").sum(&:to_i)
    { title: "Energy distribution from storage · MW", value: "#{mw(total)} MW", height: 64, grid: p.grid,
      areas: [[p.area(zero, lights), "#C9921C"], [p.area(lights, packs), "#6A9BEA"],
              [p.area(packs, grid), "#4CC38A"], [p.area(grid, unmet), "url(#ht1)"]], hatch: true,
      sep: p.line(lights), line: "", line_color: "none", limit: "",
      legend: [["streetlights", "#C9921C"], ["EnergyPass packs", "#6A9BEA"], ["grid export", "#4CC38A"], ["unmet (hatched)", "#8FA3B3"]] }
  end

  def soc_chart
    p = path(48, 100)
    { title: "Pool state of charge", value: "#{@snapshot.dig('pool', 'soc_pct').to_i}%", height: 48, grid: p.grid,
      areas: [], sep: "", line: p.line(->(r) { r["soc_pct"] }), line_color: "#3FD0C9", limit: "", legend: [] }
  end

  def price_chart
    p = path(48, 200)
    { title: "Energy price index · modelled, not market data", value: now["price_eur_mwh"].to_i.to_s, height: 48, grid: p.grid,
      areas: [], sep: "", line: p.line(->(r) { r["price_eur_mwh"] }), line_color: "#F4F8FA", limit: "", legend: [] }
  end
end
