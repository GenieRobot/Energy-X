# Dispatch rules · v0.6

The executable definition is [docs/reference/sim_reference.py](../reference/sim_reference.py). `EnergyX::Tick` (T102) is a line-by-line Ruby port and must reproduce [docs/validation/vectors.json](../validation/vectors.json). This page explains the rules; where prose and reference differ, the reference wins.

## Units and scenario

One step is 15 minutes; step `i = step % 96` is the slot of the day (0 = 00:00). The run starts at step 24 (06:00). All quantities are integer Wh per step. The scenario tables in `config/energy_x/scenario.json` (copied from [docs/reference/scenario.json](../reference/scenario.json)) give, per slot: `gen_wh` (one 3.6 MW solar park, 27.49 MWh a day), `light_req_wh` (streetlights with presence switching), `price_eur_mwh` (modelled price index), `pack_weight` (4 from 18:00 to 23:00, 1 from 23:00 to 06:00, else 0).

| Constant | Value |
|---|---|
| Grid limit | 360,000 Wh per step (1.44 MW). A modelling assumption; about 45% of the day's output lies above it |
| One container | 5,000,000 Wh nameplate; 10% floor; dispatchable capacity 4,500,000 Wh; power 625,000 Wh per step (2.5 MW) |
| Charge efficiency | 9/10, booked at charge: `gain = charge_in × 9 // 10` |
| Always-on streetlight load | 30,000 Wh per step (a 120 kW district) |
| Export window | slots 74–89 (18:30–22:30) |

## One step, in order

1. `G = gen_wh[i]`, `A = max(0, G − 360000)`. Only `A` may charge the battery. `G − A` is fed into the grid.
2. Requests exist only while at least one container is live: streetlights `light_req_wh[i]`, packs `(pack_wh × weight[i] + 1620) // 3240` (the monthly reservation spread over 30 days and the weights).
3. Power available `K = min(stored, P)`; zero during a grid fault.
4. Serve in this order, each taking from `K`: grid support (all of `K`, only while restoring after a blackout), streetlights, packs, then leftover export.
5. **Leftover export** (only in the export window, never during fault or support): `need` = the pack and streetlight requests of all following slots until 06:00. `spare = stored − lights − packs − need`. If `spare > 0`, export `min(K, spare // slots left in the window)`.
6. `unmet` = unserved streetlight and pack requests.
7. **Charge** only if nothing was delivered in this step, `A > 0` and there is no fault: `charge_in = min(A, P, ceil((C − stored) × 10 / 9))`; curtailed today grows by `A − charge_in`.
8. Ελένη's entitlement falls by `packs × ert_issued // pack_wh`, never below zero.
9. Revenue grows by `delivered × price_eur_mwh[i]` micro-euro. Energy used by pack holders and energy exported both sell at the price of the step.
10. The step's event is the first that applies: `grid_fault`, `grid_support`, `charge`, `delivery`, `curtail`; `unmet` overrides all but a fault.
11. At midnight the daily counters reset.

Invariants (the ledger slide's checks): `stored = gain_total − delivered_total`; `ert_issued = ert + ert_used`.

## Beats: what happens once per advance request

| Thing | Rule |
|---|---|
| Funding crowd | If the focus project is `funding` and `seeded`: three purchases per beat. Investor draw with `x, y` from the PRNG: `x < 0.4` citizen `max(10, round(g×(0.0002+0.0018y)/10)×10)`; `x < 0.7` company `max(100, round(g×(0.02+0.03y)/100)×100)`; else institution `max(1000, round(g×(0.08+0.06y)/1000)×1000)`, in euros, `g` the goal in euros. Each purchase is capped at the remaining amount. At the goal: status `live`, an audit record `Mint`, a ledger event `Live`, the notification `energy_x.project_live`, and the run's `units` grows by capacity / 5 MWh |
| Pack crowd | If a pack was ordered from the phone and reserved Wh < `units × 90,000,000`: add `min(remaining, round(target / 8 × (0.7 + 0.6 × rand)))`, customers `max(1, round(add / 225000))` |
| Blackout | `fault` for 6 beats with zero steps (screen dark). Then `restore` for up to 4 beats with one step each and `support = true`, ending early when the battery is empty; then an audit record `Anchor` with the kWh delivered. Then `done` for 12 beats, then `none` |
| Skip-ahead | `Funding.finish!` repeats purchases until the project is live |

The PRNG is mulberry32 with seed 20261128; its state is stored in `runs.state["prng"]`. The first five outputs are in the vectors. Crowd tests assert properties (exact goal, never above it, at most 12 beats for €1M), not individual amounts.

## Deferred

The v0.5 allocation proposal ([energy-x-token-allocation-proposal-v0.5.md](energy-x-token-allocation-proposal-v0.5.md)) stays as the design for the production engine: per-customer lots, forecasts, holds, priority tiers, refunds. None of it is built in v0.6.
