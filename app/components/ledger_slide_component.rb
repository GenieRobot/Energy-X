class LedgerSlideComponent < ApplicationComponent
  PLAN_ROWS = JSON.parse(Rails.root.join("config/energy_x/plan.json").read).fetch("rows").freeze

  PLAN_STYLES = [
    { vc: "#F4F8FA", fs: "18px", bg: "#16252F" },
    { vc: "#F4F8FA", fs: "18px", bg: "#16252F" },
    { vc: "#7FE3DD", fs: "20px", bg: "#16252F" },
    { vc: "#FFB59E", fs: "16px", bg: "#16252F" },
    { vc: "#FFB59E", fs: "16px", bg: "#16252F" },
    { vc: "#FFB59E", fs: "16px", bg: "#16252F" },
    { vc: "#FFB59E", fs: "16px", bg: "#16252F" },
    { vc: "#7FE3DD", fs: "24px", bg: "#2E4A5E" },
    { vc: "#FFD27A", fs: "22px", bg: "#2E4A5E" }
  ].freeze

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  attr_reader :snapshot

  def period
    tenths = income("container_days_x10")
    "#{tenths / 10}.#{tenths % 10} container-days so far · costs pro rata from the central plan"
  end

  def income_rows
    share = income("share_cents")
    share_label = if share.positive?
      "Energy X revenue share (investors above 5% IRR)"
    else
      "Energy X revenue share · €0, investors below 5% IRR"
    end

    [
      { k: "Energy delivered (EnergyPass, streetlights, grid)", v: "#{mwh(income("delivered_wh"))} MWh", fs: "18px", kc: "#E3ECF2", vc: "#F4F8FA", bg: "#16252F" },
      { k: "Revenue at the modelled market price", v: eur(income("revenue_cents")), fs: "20px", kc: "#E3ECF2", vc: "#7FE3DD", bg: "#16252F" },
      { k: "Operation & maintenance", v: eur(-income("om_cents")), fs: "16px", kc: "#C6D3DC", vc: "#FFB59E", bg: "#16252F" },
      { k: "Insurance", v: eur(-income("insurance_cents")), fs: "16px", kc: "#C6D3DC", vc: "#FFB59E", bg: "#16252F" },
      { k: "End-of-life recycling reserve", v: eur(-income("eol_cents")), fs: "16px", kc: "#C6D3DC", vc: "#FFB59E", bg: "#16252F" },
      { k: "PV park owner (10%)", v: eur(-income("park_cents")), fs: "16px", kc: "#C6D3DC", vc: "#FFB59E", bg: "#16252F" },
      { k: "Energy X management fee", v: eur(-income("mgmt_cents")), fs: "16px", kc: "#C6D3DC", vc: "#FFB59E", bg: "#16252F" },
      { k: share_label, v: eur(-share), fs: "16px", kc: "#C6D3DC", vc: "#FFB59E", bg: "#16252F" },
      { k: "To investors", v: eur(income("investors_cents")), fs: "24px", kc: "#F4F8FA", vc: "#7FE3DD", bg: "#2E4A5E" }
    ]
  end

  def eleni_share
    cents = income("eleni_cents")
    format("€%d.%02d", cents / 100, cents % 100)
  end

  def eleni_tokens
    delimit(snapshot.dig("eleni", "tokens"))
  end

  def plan_rows
    PLAN_ROWS.each_with_index.map do |(label, value), index|
      PLAN_STYLES.fetch(index).merge(k: label, v: value)
    end
  end

  def checks
    snapshot.dig("checks").map do |check|
      ok = check["ok"]
      { label: check["label"], state: ok ? "OK" : "FAIL", color: ok ? "#7FE3DD" : "#FFB59E" }
    end
  end

  def provider_chips
    snapshot.dig("providers").map do |provider|
      "#{provider["name"]} · #{mode_badge(provider["mode"])}"
    end
  end

  private

  def income(key)
    snapshot.dig("income", key)
  end
end
