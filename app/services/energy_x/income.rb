module EnergyX
  # Live income statement in integer cents. Formulas: docs/algorithms/finance.md.
  class Income
    YEAR_STEPS = 35_040
    PLAN = JSON.parse(File.read(Rails.root.join("config/energy_x/plan.json"))).freeze

    def self.call(revenue_ueur:, container_steps:, units:, eleni_tokens:)
      costs = PLAN.fetch("live_costs_cents_per_container_year")
      revenue = revenue_ueur / 10_000
      om = yearly(costs.fetch("om"), container_steps)
      insurance = yearly(costs.fetch("insurance"), container_steps)
      eol = yearly(costs.fetch("eol"), container_steps)
      mgmt = yearly(costs.fetch("mgmt"), container_steps)
      park = revenue * PLAN.fetch("park_share_pct") / 100
      pre = revenue - om - insurance - eol - park - mgmt
      hurdle = yearly(costs.fetch("hurdle"), container_steps)
      share = if pre > hurdle
        [revenue * PLAN.fetch("energy_x_share_pct") / 100, pre - hurdle].min
      else
        0
      end
      investors = pre - share
      eleni = units.zero? ? 0 : [investors * eleni_tokens / (units * 1_000_000), 0].max

      {
        revenue_cents: revenue,
        om_cents: om,
        insurance_cents: insurance,
        eol_cents: eol,
        park_cents: park,
        mgmt_cents: mgmt,
        share_cents: share,
        investors_cents: investors,
        eleni_cents: eleni
      }
    end

    def self.yearly(amount_cents, container_steps)
      amount_cents * container_steps / YEAR_STEPS
    end
    private_class_method :yearly
  end
end
