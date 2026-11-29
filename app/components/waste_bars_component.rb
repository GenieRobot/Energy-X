# Left half of the waste slide: curtailed share of distributed renewables by year. Static.
class WasteBarsComponent < ApplicationComponent
  BARS = [["2022", 3.3], ["2023", 13.4], ["2024", 29], ["2025", 47], ["Jan–May 2026", 65]].freeze
  TOP_SHARE = 65
  BAR_HEIGHT = 160
  BASE_COLOR = "#E0603F".freeze
  LAST_COLOR = "#FF8A6B".freeze

  def bars
    BARS.each_with_index.map do |(year, share), index|
      { y: year, v: "#{share}%", h: (share / TOP_SHARE.to_f * BAR_HEIGHT).round,
        c: index == BARS.size - 1 ? LAST_COLOR : BASE_COLOR }
    end
  end
end
