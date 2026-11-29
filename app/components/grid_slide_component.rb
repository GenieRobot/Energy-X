class GridSlideComponent < ApplicationComponent
  FAULT_PHASES = %w[fault restore].freeze

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  private

  attr_reader :snapshot

  def phase = snapshot.dig("blackout", "phase")

  def support_wh = snapshot.dig("blackout", "support_wh")

  def blackout_button_disabled? = FAULT_PHASES.include?(phase)

  def phase_view
    case phase
    when "fault"
      { status: "GRID FAULT", detail: "line failure · supply lost", color: "#FFB59E",
        btn: "Fault in progress", btn_bg: "#6A889E" }
    when "restore"
      { status: "BATTERIES RESTORING",
        detail: "#{mw(snapshot.dig("now", "support_wh"))} MW to the grid · #{kwh(support_wh)} kWh so far",
        color: "#7FE3DD", btn: "Restoring…", btn_bg: "#6A889E" }
    when "done"
      { status: "SUPPLY RESTORED", detail: "#{kwh(support_wh)} kWh delivered from storage", color: "#7FE3DD",
        btn: "Simulate grid failure", btn_bg: "#FFB59E" }
    else
      { status: "GRID NORMAL", detail: "pool at #{snapshot.dig("pool", "soc_pct")}% · ready to support",
        color: "#F4F8FA", btn: "Simulate grid failure", btn_bg: "#FFB59E" }
    end
  end
end
