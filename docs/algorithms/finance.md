# Finance · v0.6

## Live income statement (ledger slide, left column)

`EnergyX::Income.call(revenue_ueur:, container_steps:, units:, eleni_tokens:)` returns integer cents. `container_steps` counts one per live container per step; a year is 35,040 steps.

| Line | Formula |
|---|---|
| Revenue | `revenue_ueur // 10000` |
| Operation & maintenance | `2,400,000 × container_steps // 35040` |
| Insurance | `400,000 × container_steps // 35040` |
| End-of-life recycling reserve | `1,317,000 × container_steps // 35040` |
| PV park owner (10%) | `revenue // 10` |
| Energy X management fee | `400,000 × container_steps // 35040` |
| Energy X revenue share | if `pre > hurdle`: `min(revenue × 8 // 100, pre − hurdle)`, else 0, with `pre = revenue − the five lines above` and `hurdle = 8,024,300 × container_steps // 35040` |
| To investors | `pre − share` |
| Ελένη's share | `max(0, investors × eleni_tokens // (units × 1,000,000))` |

The yearly amounts are in `config/energy_x/plan.json` (`live_costs_cents_per_container_year`). Golden values: `v6_income` in the vectors. The slide states that simulated sunny days fill the battery every day, faster than the yearly plan.

## Central plan (ledger slide, middle column; business slide)

Static rows from `config/energy_x/plan.json`, shown as text: energy sold 1,094 MWh · price €183/MWh · revenue €200k · midday solar bought −€20k · O&M, insurance, end-of-life reserve −€41k · PV park owner −€20k · Energy X fees −€20k · to investors €98k · investor IRR 7.6%. These are illustrative pitch figures. The app does not compute them, and they carry the label "Research-based estimate".

## Rules kept from the business model

- Energy X takes its revenue share only above a 5% investor IRR (the hurdle above).
- Packs are reservations: €0 at reservation; energy used is rated at the market price of the step; leftover energy is exported at the market price.
- No reservation fee. No fixed return is promised anywhere on screen.

## Deferred

Double-entry journal, period close, payouts through Bank of Cyprus, refunds, maturity, the fund, the secondary market and its trading fee.
