# T009 · Integrate physical and token tick settlement

**Release group** P0  
**Depends on** T004, T005, T007, T010, T017  
**Requirement** FR-02 FR-03 FR-04 FR-05

## Owned paths

- `app/services/energy_x/settle_tick.rb`
- `app/services/energy_x/reconcile.rb`
- `app/models/delivery.rb`
- `db/migrate/*_create_deliveries.rb`
- `test/integration/tick_settlement_test.rb`

## Implementation

Implement SettleTick.call(run:, input:) and EnergyX::Reconcile.call(run_id:) using the exact v0.5 §6.4 sequence. Begin with month processing, apply standing loss and trim holds, then plan and deliver, close due holds, and charge only if delivery was zero. Persist actual and unmet demand, prepaid revenue, event order and outbox atomically. Use a funded consumption lot, with no separate tariff charge. Draw EAT and ERT only from matching held lots. Reconcile counters, run IDs and invariant sums before commit.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails generate migration CreateDeliveries
bin/rails test test/integration/tick_settlement_test.rb
```

- [ ] Verify original five-tick fixture ends with 360 Wh/S, 720 Wh delivered, 80 Wh remaining ERT; repeat expected digest; failed journal rolls back the full tick
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Simulation and battery implementation

The [original allocation proposal](../docs/algorithms/energy-x-token-allocation-proposal-v0.5.md) is authoritative for energy arithmetic, persistence and tick event order. For the demo, adopt its proposed 10–100% SOC window and 2.5 MW limits as simulation settings. The underlying hardware remains hypothetical. The optional EAT/ERT EVM audit does not affect allocation. The separate project investment-unit chain remains core.

Use a 900-second UTC step. Freeze input and config digests per run. Use a wall-clock monotonic scheduler (default one simulation tick per second; at most 24 due ticks per poll) for presentation only. Resume at the first uncommitted slot without skipping slots or forcing wall-time catch-up. A repeated key/digest returns the stored tick even when paused. Exclude wall-clock metadata and opaque generated IDs from the canonical scenario result digest. Use stable scenario keys for consumers so tie-break order survives replay. Keep consumption source provenance separate from finance provenance.

For the no-storage baseline, run the same immutable connected-site eligible surplus and load inputs with no charging or storage delivery. Potential curtailment avoided is the difference between baseline unabsorbed surplus and with-storage unabsorbed surplus, conditional on the assumed zero export alternative. Do not substitute a claim about national curtailment.

## Golden scenario integration vector

At the protected floor of 500,000 Wh indicated SOC, charge 200,000 Wh of eligible surplus with zero demand and no future forecast. Conversion loss is 20,000 Wh; dispatchable storage becomes 180,000 Wh (indicated stored energy 680,000 Wh). In a later slot with zero surplus and 190,000 Wh current requested load, deliver 180,000 Wh and leave 10,000 Wh unmet. Dispatchable inventory returns to zero; the protected floor stays 500,000 Wh. There is no second discharge loss. Baseline unabsorbed surplus is 200,000 Wh.

Seed a paid 200,000 Wh lot with principal 3,600 cents. The delivery recognizes floor(3,600 × 180,000 ÷ 200,000) = 3,240 cents. The remaining 20,000 Wh carries 360 cents of unrecognized principal. Do not add tariff revenue for the same delivery. This demonstration assumes zero standing loss. Test the nonzero loss and hold impairment branches separately.

## 3. Storage and physical accounting

Only surplus available to the hypothetical installation may charge the pool. The source adapter must define the supply boundary. Published national curtailment is not automatically available to a 5 MWh project. If a project uses a share of national surplus, disclose the configured share and connection limits. Do not subtract consumer demand twice from a measured net-surplus dataset.

### 3.1 Charge

Define `A = eligible surplus available during this slot (Wh)`, `P_ch = floor(charge_power_w * 900 / 3600)`, `room = C-S`, `n=9`, `d=10`.

```
if room == 0 or any discharge occurred this tick: input = gain = 0
else:
    input = min(A, P_ch, ceil_div(room*d,n))
    gain = floor(input*n/d)
    if gain == 0: input = gain = 0
charge_loss = input - gain
S += gain
EAT_free += gain
unabsorbed_surplus = A - input
```

Mint exactly `gain` EATs, not `input`. Unabsorbed surplus is potential curtailment/export according to the wider energy model, not necessarily measured curtailment. No separate discharge-efficiency deduction in this simplified effective-output model. Unspent EATs remain in inventory across slots, days and months; neither midnight nor a new month changes S. Only delivery or explicit standing loss reduces EAT supply. Do not charge and discharge the same logical battery in the same tick. Existing confirmed delivery commitments take precedence over charging. If the pool delivers zero Wh in a slot, it can charge at the end of that slot. New energy becomes reservable at the next tick, not retrospectively.

### 3.2 Discharge

For a slot, `P_dis = floor(discharge_power_w * 900 / 3600)`. The sum of confirmed reservations for that slot must not exceed `P_dis`. Actual delivered Wh must also never exceed `P_dis`, eligible demand or available effective energy. To deliver `q` from an active hold, consume the oldest held lots first; atomically subtract `q` from held EAT and ERT, increase ERT_used by `q`, and reduce S by `q`. For direct spot delivery, apply the same process via an immediate reservation. Never decrease S without a corresponding energy ledger event.

### 3.3 Standing loss (optional)

At the start of each tick, before planning:

```
x = S * loss_ppm + prior_remainder
loss = min(S, floor(x / 1_000_000))
remainder = x % 1_000_000
if S - loss == 0: remainder = 0
```

Validate `0 <= loss_ppm <= 1_000_000`. Burn free EATs first. If insufficient, reduce active holds by the shortfall, in order of lowest priority first (largest number), latest delivery slot first, then descending reservation ID. Reduce held EAT and ERT by the same amount; return the ERT to the original lot free balance (release newest held lots first). Record the impairment explicitly. Keep zero-quantity reservations open until their delivery slot closes. Partially impaired reservations remain active for the reduced amount and retain impairment history. Decrease S by the full loss. Do not silently substitute energy or charge for undelivered energy. The default loss rate is zero; test the impairment path regardless. Disclose to consumers that forced loss can impair a confirmed reservation.

### 3.4 Energy balance

For every committed tick:

```
S_end = S_start + charge_gain - standing_loss - delivered_total
charge_input = charge_gain + charge_loss
0 <= S_end <= C
0 <= charge_input <= charge_limit
0 <= delivered_total <= discharge_limit
charge_input == 0 OR delivered_total == 0
EAT_supply_end == S_end
```

National energy generation, gross load and the pool balance are distinct metrics. Record input and output separately for the wider scenario. Never claim that modelled storage eliminated all national curtailment.


# Energy X — Token-based energy reservation and allocation

**Technical solution proposal | v0.5 | 26 November 2026**  
**Status:** Approved prior decisions and subsequent user clarifications incorporated. v0.5 makes near-term reservation, actual consumption settlement and rolling budget feedback explicit. Implementation planning follows separately.  
**Scope:** One industrial battery pool, repeatable simulation, consumer energy entitlements and optional blockchain audit.  
**Audience:** Coordinator, implementation agents and reviewers.

## 1. Executive decision

Use two integer token types in PostgreSQL. An Energy Allocation Token (EAT) represents one Wh of stored energy available at the battery output. An Energy Reservation Token (ERT) represents a consumer's right to request one Wh of delivery, issued as a monthly budget with unused balances carried forward. An ERT is not a promise that the energy exists. A confirmed reservation locks equal quantities of EATs and ERTs for a delivery interval. Only actual eligible energy delivered to satisfy consumption burns both. A reservation is a near-term planning commitment, not a consumption quota, completed sale or fixed daily limit. Cancellation or unused reserved quantity unlocks both without reducing stored energy. Storage losses burn EATs only. Unspent ERTs carry forward without expiry and are refundable against their original funding value.

Use a rolling reservation window with a deterministic priority policy and a statistical forecast. The monthly budget is the recurring entitlement issuance quantity and determines the normal allocation target. The maximum eligible monthly consumption includes the funded monthly budget plus carried ERTs and any additional funded purchases, less refunds or credits locked for refund. There is no independent monthly hard cap below the funded entitlement. Larger budgets increase the forecast-paced allocation target where demand permits. This target is not a delivery cap; the available funded entitlement (including carryover) and physical constraints are the limits. Do not mint EATs for future generation, installed capacity or contracted purchases. Do not mint them merely because the simulation clock advances. A forecast is not an asset. Recalculate remaining allocation targets from actual delivered energy, not the amount previously forecast or reserved. Consumption above the forecast reduces the remaining entitlement; consumption below the forecast preserves it. The spot pass may deliver above a reservation without disturbing other confirmed holds.

Use the existing proposed Rails/PostgreSQL monolith. Make the operational ledger authoritative. A local EVM contract can anchor the event history, but the simulation must work offline without it. Asset ownership tokens are separate from EATs and ERTs.

### 1.1 Proposed defaults (require approval)

| Parameter | Value / rule |
|---|---|
| Pool | One logical BESS; no network-flow optimisation or inter-pool dispatch |
| Nominal battery capacity | 5,000,000 Wh (5 MWh) |
| Minimum SOC (protected reserve) | 10% of nominal, 500,000 Wh; proposed default |
| Maximum SOC | 100% default; configurable, e.g. 80% |
| Effective usable capacity at output | 4,500,000 Wh at 10–100%; 3,500,000 Wh at 10–80% |
| Max charge input and discharge output | 2,500,000 W each |
| Effective charge efficiency | 9/10; all round-trip conversion loss booked at charge |
| Standing loss | 0 ppm per tick by default; optional integer rate |
| Tick duration | 900 seconds (15 min) |
| Token denomination | 1 Wh; 1 kWh = 1,000 tokens |
| Reservation horizon | 96 ticks including current tick, clipped to month end for planning only |
| Clock | UTC timestamps; entitlement month and forecasting in Europe/Nicosia |
| Priority | Municipal = 0; ordinary paid consumers = 1; smaller value wins |
| Tie within priority | Proportional allocation by eligible requested Wh; stable largest remainder |
| Monthly budget | Configured recurring Wh per consumer per month; carryover increases eligible consumption; unused ERTs never expire and are refundable |
| Reservation guarantee | Inventory-backed, conditional on available storage and simulated equipment; no claim of unconditional supply |
| Forecast history | Previous 8 weeks, same local weekday and quarter-hour; fallback rules below |
| Initial state | At protected minimum SOC, zero dispatchable energy, unless scenario specifies audited opening inventory |

The 4.5 MWh output-side convention and single efficiency factor are modelling choices, not verified equipment specifications. The SOC window and conversion efficiency are separate parameters; do not multiply capacity by efficiency again. The indicated 10–100% SOC window preserves the approved usable capacity. It is a simplified display/accounting model, not a cell-level battery model. Prices, tariffs, VAT, grid charges, physical wheeling, licensing and real custody are outside this algorithm. Priority is an allocation rule, not an energy price. The 24-hour window, zero standing loss and priority tiers were approved in v0.2.

## 2. Quantities, timestamps and arithmetic

Use signed PostgreSQL `bigint` for Wh, token quantities and W. All quantities except signed journal deltas must be non-negative. Use Ruby `Integer` for intermediate products. Reject values outside database bounds before persistence. Never use Float for energy or tokens. Power is not energy. Convert interval power to Wh with `floor(power_w * duration_seconds / 3600)`. At the proposed power limit, the per-tick limit is 625,000 Wh.

All divisions in this document are integer floor divisions unless marked `ceil_div`. For non-negative integers, `ceil_div(a,b) = (a+b-1)/b`, with `b > 0`. No fractional token balances. Convert input kWh to Wh at the adapter boundary with a documented decimal rounding policy (floor for available supply; conservative rounding up for measured/requested load). Do not repeatedly round already-normalised observations. Record the original source units.

A delivery slot is `[start_at, start_at + 900 seconds)`. The run clock advances in UTC. Build month boundaries from local calendar midnight in `Europe/Nicosia` then convert to UTC. Generate slots in UTC between those boundaries; do not assume every local day has 96 slots. Repeated local hours have different UTC slot IDs. Missing local hours have no slot. A local month owns a slot by its start timestamp. Never use wall-clock `Time.now` for simulated month transitions.

Definitions for a pool and consumer:

```
N = nominal battery capacity, Wh
L = floor(N * min_soc_bps / 10000)
U = floor(N * max_soc_bps / 10000)
C = U - L = dispatchable capacity, Wh
S = dispatchable stored energy above the protected floor, Wh
indicated_stored_wh = L + S
indicated_soc_bps = floor((L + S) * 10000 / N)
EAT_free = available, unlocked EATs
EAT_held = sum of active reservations' Wh
EAT_supply = EAT_free + EAT_held = S
ERT_issued = lifetime issued entitlement, Wh
ERT_free = unlocked entitlement, Wh (all issuance lots)
ERT_held = sum of active reservations for this consumer
ERT_used = redeemed for delivered energy
ERT_refund_pending = locked for a refund
ERT_refunded = permanently redeemed by a confirmed refund
ERT_issued = ERT_free + ERT_held + ERT_used + ERT_refund_pending + ERT_refunded
```

Validate N > 0, 0 <= min_soc_bps < max_soc_bps <= 10000, and C > 0. Default min/max are 1000/10000 basis points; fix them for a run. EATs represent only S, not L. The protected reserve is outside the modelled energy balance; standing loss applies to S only. At S=0, the battery remains at its minimum indicated SOC.

A reservation is for a specific consumer, pool and UTC delivery slot; it references the original ERT issuance lots. The issuance month does not limit the delivery month. It is not transferable. EAT and ERT are internal accounting units, not legal securities, currency or actual electrons routed to a given address.

## 3. Storage and physical accounting

Only surplus available to the hypothetical installation may charge the pool. The source adapter must define the supply boundary. Published national curtailment is not automatically available to a 5 MWh project. If a project uses a share of national surplus, disclose the configured share and connection limits. Do not subtract consumer demand twice from a measured net-surplus dataset.

### 3.1 Charge

Define `A = eligible surplus available during this slot (Wh)`, `P_ch = floor(charge_power_w * 900 / 3600)`, `room = C-S`, `n=9`, `d=10`.

```
if room == 0 or any discharge occurred this tick: input = gain = 0
else:
    input = min(A, P_ch, ceil_div(room*d,n))
    gain = floor(input*n/d)
    if gain == 0: input = gain = 0
charge_loss = input - gain
S += gain
EAT_free += gain
unabsorbed_surplus = A - input
```

Mint exactly `gain` EATs, not `input`. Unabsorbed surplus is potential curtailment/export according to the wider energy model, not necessarily measured curtailment. No separate discharge-efficiency deduction in this simplified effective-output model. Unspent EATs remain in inventory across slots, days and months; neither midnight nor a new month changes S. Only delivery or explicit standing loss reduces EAT supply. Do not charge and discharge the same logical battery in the same tick. Existing confirmed delivery commitments take precedence over charging. If the pool delivers zero Wh in a slot, it can charge at the end of that slot. New energy becomes reservable at the next tick, not retrospectively.

### 3.2 Discharge

For a slot, `P_dis = floor(discharge_power_w * 900 / 3600)`. The sum of confirmed reservations for that slot must not exceed `P_dis`. Actual delivered Wh must also never exceed `P_dis`, eligible demand or available effective energy. To deliver `q` from an active hold, consume the oldest held lots first; atomically subtract `q` from held EAT and ERT, increase ERT_used by `q`, and reduce S by `q`. For direct spot delivery, apply the same process via an immediate reservation. Never decrease S without a corresponding energy ledger event.

### 3.3 Standing loss (optional)

At the start of each tick, before planning:

```
x = S * loss_ppm + prior_remainder
loss = min(S, floor(x / 1_000_000))
remainder = x % 1_000_000
if S - loss == 0: remainder = 0
```

Validate `0 <= loss_ppm <= 1_000_000`. Burn free EATs first. If insufficient, reduce active holds by the shortfall, in order of lowest priority first (largest number), latest delivery slot first, then descending reservation ID. Reduce held EAT and ERT by the same amount; return the ERT to the original lot free balance (release newest held lots first). Record the impairment explicitly. Keep zero-quantity reservations open until their delivery slot closes. Partially impaired reservations remain active for the reduced amount and retain impairment history. Decrease S by the full loss. Do not silently substitute energy or charge for undelivered energy. The default loss rate is zero; test the impairment path regardless. Disclose to consumers that forced loss can impair a confirmed reservation.

### 3.4 Energy balance

For every committed tick:

```
S_end = S_start + charge_gain - standing_loss - delivered_total
charge_input = charge_gain + charge_loss
0 <= S_end <= C
0 <= charge_input <= charge_limit
0 <= delivered_total <= discharge_limit
charge_input == 0 OR delivered_total == 0
EAT_supply_end == S_end
```

National energy generation, gross load and the pool balance are distinct metrics. Record input and output separately for the wider scenario. Never claim that modelled storage eliminated all national curtailment.

## 4. Monthly entitlement and priority policy

Issue each approved monthly ERT budget once per consumer/month, with a unique business key, after its funding is confirmed (or an explicitly authorised non-cash grant exists). Store the original purchase value, payer, currency, funding reference, issue timestamp, and issuance priority in an immutable issuance lot. Each funded mid-month purchase creates a new lot and increases eligible consumption immediately. Changes to the recurring budget take effect at the next month boundary. An ERT has no expiry. The current consumer priority applies to new reservations, regardless of the original issuance month; snapshot the priority on each reservation. For the prototype, subscription start/end and priority changes are explicit dated scenario events, effective at the next month boundary. No new issuance without confirmed funding or authorised grant.

At month close, close overdue delivery slots; do not burn or reissue unspent ERTs or EATs. Existing free ERT balances carry over automatically. At the first tick of a new month, create a monthly usage record with the configured budget snapshot and zero used/held Wh, and add the new funded budget exactly once if due. An inactive subscription does not forfeit existing ERTs; it stops new monthly issuance but retains the right to consume or refund existing ERTs. The planning window stops at month end; do not create cross-month holds in this prototype. A refund can be requested at any time, independent of month boundaries.

For each consumer and delivery month, let M be the recurring budget snapshot (not an independent limit), D be delivered Wh in that month, H be the sum of active held Wh for that month, and B be the eligible free ERT balance across all lots. Effective monthly entitlement at the current instant is `A = D + H + B`. Remaining eligible consumption is `H + B`; uncommitted headroom is `B`. Do not persist A as an independent limit. A hold moves quantity from B to H; release/impairment reverses this; delivery moves quantity from H to D. These operations preserve A. Funded issuance increases A; locking free credits for a refund decreases A; refund rejection restores A; confirmation does not decrease A a second time. Pending and refunded credits are not eligible. Use the delivery month, not lot issuance month, for usage accounting. Example: a customer with 600,000 Wh newly issued and 100,000 Wh carried can consume 700,000 Wh in the month. After delivery of 600,000 Wh, 100,000 Wh remains eligible, subject to physical supply and priority.

Each lot maintains `issued_wh`, `free_wh`, `held_wh`, `used_wh`, `refund_pending_wh`, `refunded_wh`. The sum of the five state balances equals `issued_wh`. Select free lots FIFO by `(issued_at, lot_uuid)`. A hold stores the exact lot quantities. A refund uses the same FIFO rule unless an explicit lot is supplied. Never refund held or consumed ERTs; a consumer may first cancel an undelivered hold to free its tokens. A refund returns the original funded value, not the current tariff. A non-cash community grant may be returned (tokens cancelled) but cannot create a cash refund; a paid municipal lot is refundable to its original payer. This grant-versus-funded distinction was approved in v0.2. See section 8 for exact monetary arithmetic.

The municipal tier has preferential access to uncommitted EATs and power. It cannot confiscate ordinary consumers' already confirmed holds. Priority applies only when making new reservations or allocating uncommitted spot energy. For the same tier, use proportional allocation rather than first-come-first-served. Existing reservations may be reduced only by delivery-slot closure, cancellation, under-consumption or explicit physical impairment. Price preferences are separate from the priority policy.

## 5. Statistical demand forecast and monthly pacing

Inputs are non-negative Wh per consumer per slot, measured or simulated demand before supply constraints. Do not learn from delivered Wh alone: supply shortages would suppress demand forecasts. Every observation carries source, quality and `available_at`; the forecast may use only completed slots with `available_at <= current simulated time`. In historical replay, use availability metadata relative to the replay timeline, not the wall-clock import time. If a dataset was published later, mark it as retrospective data; do not present the forecast as a real-time historical prediction if it uses data unavailable then.

### 5.1 Forecast function

For each consumer and target UTC slot:

1. Convert target to local time. Find valid observations from the previous 56 days relative to planning time with the same local weekday and quarter-hour. Exclude the current and future slots. If at least 4 observations exist, use their integer median (even sample count: floor of the mean of the two middle values).
2. Otherwise use the median of valid observations of the same local quarter-hour in the same 56-day window, if at least 4 exist.
3. Otherwise use a configured consumer profile for that weekday/quarter-hour (Wh).
4. If no valid profile exists, return zero and flag `forecast_unavailable`. Never fabricate observations.

Both local occurrences of a repeated hour can contribute observations; UTC IDs remain unique. Zero is a valid observed demand. Missing is not zero. Forecast inputs must be labelled observed, modelled or fallback. Future weather-dependent improvements are outside this proposal; a street-light adapter can supply a profile derived from authorised aggregate telemetry, but does not own the allocation policy.

For the current slot use its actual requested demand when available (not next slot data); the simulator may have that slot's realised load input at tick start. For future slots use the forecast. Live integrations can only submit information already available. If no realised consumption input exists, use the documented simulated load fallback and label it modelled; do not treat a forecast or a sensor-based demand estimate as verified metered consumption. The prototype settles actual **simulated delivered consumption**, not physical meter readings. Requested demand can exceed delivered consumption when the battery or entitlement is insufficient. Record the difference as unmet demand; do not redeem ERTs or EATs for it.

### 5.2 Monthly budget distribution

At planning time, for each consumer calculate the expected demand for the remaining slots of its current month. For slot `s` let:

```
D_s = current-slot request or future forecast
H_s = active confirmed hold for that consumer and slot
R_s = max(0, D_s - H_s)
F = sum(R_s) over all remaining slots of the current month
B = consumer's eligible free ERT balance
T = min(B,F)
```

Distribute `T` over the remaining month in proportion to `R_s`, using the largest-remainder function in section 6.1, with UTC timestamp ascending as the stable tie key. The result `Q_s` is the proposed incremental reservation budget for each slot. It satisfies `0 <= Q_s <= R_s` and `sum(Q_s) = T`. If F is zero, all Q are zero. Recalculate at every tick after releasing unused current holds and processing standing losses. Do not create a ledger entry for the monthly planning vector. Only hard holds have economic effect.

This pacing is a forecast-based policy, not a rigid daily quota. A larger monthly budget produces a larger paced target for the same demand and eligible balance, until demand or the balance is limiting. For example, for uniform remaining daily demand of 20 kWh across 30 days, a 300 kWh budget paces 10 kWh/day and a 600 kWh budget paces 20 kWh/day, before shared constraints. For the prototype, pace all eligible free ERTs, including carried credits, over remaining forecast demand; the recurring budget remains the baseline target in the absence of carryover. Current-slot spot demand may exceed the paced amount if uncommitted inventory, ERT and discharge capacity remain after forecast-backed reservations. Neither spot nor reserved delivery may exceed the available entitlement. Actual allocation depends on demand, priority and shared physical limits.

### 5.3 Daily budget feedback and reservation versus consumption

Use the remaining eligible entitlement, including carryover and new purchases, to calculate an indicative average daily target. At each local day boundary, let `B` be free ERTs, `H` be ERTs held for delivery in remaining slots of the current month, and `d` be the number of local calendar days remaining in the month, including the new current day. Then:

```
remaining_wh = B + H
average_daily_target_wh = remaining_wh / d   # exact rational for explanation; integer floor for display if needed
base_daily_wh = remaining_wh.div(d)
extra_wh = remaining_wh % d
```

For a uniform demand illustration, distribute `extra_wh` one Wh at a time to the earliest `extra_wh` days. The vector sums to `remaining_wh`. Do not double-count H: the actual incremental slot planning algorithm in section 5.2 uses only B and subtracts existing holds from requested demand. The daily formula is an explanatory baseline, not a second allocation algorithm or a daily cap. Nonuniform forecasts, existing commitments and supply constraints change actual reservation quantities. A demand forecast smaller than the entitlement must not cause artificial demand. Calculate targets again after each committed delivery, refund or issuance when needed for display; recompute the slot reservation vector at the next tick. The number of remaining days follows the local calendar; 23/25-hour days retain their actual UTC slot counts. At month close the old month's target is no longer applicable.

Example: consumer B starts a 30-day month with 600,000 Wh and no carryover. With uniform sufficient demand, the indicative daily target is 20,000 Wh. If the first day delivers 30,000 Wh (10,000 above target), the remaining entitlement is 570,000 Wh; the next 29-day baseline is 570,000/29 Wh per day (approximately 19.655 kWh). The integer vector is five days of 19,656 Wh and 24 days of 19,655 Wh. If only 10,000 Wh is delivered, 590,000 Wh remains: 24 days of 20,345 Wh and five days of 20,344 Wh (approximately 20.345 kWh/day). If a consumer had 100,000 Wh of carried credits plus a 600,000 Wh newly funded budget, delivery of 600,000 Wh leaves 100,000 Wh available for delivery, refund or further rollover.

A reservation locks entitlement but does not spend it. At the delivery slot, redeem only the quantity actually delivered to satisfy the realised load. For demand above the hold, attempt additional allocation from free EAT/ERT balances and unused discharge capacity, in the approved priority order. The extra delivery reduces the same remaining entitlement. For demand below the hold, unlock the excess: no energy disappears, no ERT is spent and no revenue is recognised for that excess. Future confirmed holds remain protected; forecast updates modify new incremental reservations rather than automatically confiscating existing commitments. There is no separate daily hard cap, no negative ERT balance and no automatic issuance for excess demand.

For efficiency, prepare the 672 possible weekday/quarter-hour forecast buckets once per consumer/tick and reuse them across the month. Remaining-month vectors are bounded by a calendar month (about 3,000 slots). A cache must be invalidated by newly available observations or profile changes. Do not build a general optimisation or ML engine.

## 6. Allocation algorithm

### 6.1 Deterministic largest remainder

Inputs: non-negative integer requests `r_i`, integer capacity `K >= 0`, unique stable keys. Return integers `a_i`.

```
R = sum(r_i)
if R == 0 or K == 0: return all zeros
K = min(K,R)
for each i:
    a_i = (K*r_i) / R
    rem_i = (K*r_i) % R
left = K - sum(a_i)
for i in descending rem_i, ascending stable key:
    if left == 0: break
    if a_i < r_i: a_i += 1; left -= 1
assert left == 0
return a_i
```

Results: `sum(a_i)=min(K,R)` and `0 <= a_i <= r_i`. Consumer stable keys are immutable scenario consumer UUID strings (lexicographic order), not insertion order. Slot keys are UTC timestamps. Use exact integer products. Examples are in section 11.

### 6.2 Rolling hard reservations

Run this after standing loss, entitlement issuance, and trimming current-slot holds to actual eligible requests. The window includes current slot and up to 95 subsequent slots in the same month. Retain all existing future holds, even if a forecast decreases. A future cancellation explicitly releases both token types. No reservation may exceed its consumer's eligible free ERT, the pool's free EAT or the slot's unused discharge capacity.

```
for priority in ascending order:
    for slot in window, UTC ascending:
        K = min(EAT_free, discharge_limit - total_active_hold_for_slot)
        if K == 0: continue
        for each consumer in priority group:
            request_i = min(Q_i_slot, ERT_free_i)
        a = largest_remainder(requests, K, consumer_uuid)
        for each consumer with a_i > 0, UUID ascending:
            create_or_increase_hold(consumer, slot, a_i)
            EAT_free -= a_i; EAT_held += a_i
            ERT_free_i -= a_i; ERT_held_i += a_i
            monthly_held_i += a_i
```

Use the original Q vector computed for this tick. Its total is already bounded by the starting free ERT; additionally check the updated balance. Slots share one EAT inventory. A Wh reserved for tomorrow cannot be allocated tonight, even if tomorrow's demand is only forecast. Higher priority future demand can therefore reserve energy ahead of lower priority current demand. This is intentional. The finite horizon limits hoarding; an existing confirmed lower-priority hold remains protected. Do not reserve against expected future charging.

### 6.3 Current-slot delivery and spot allocation

Before planning, for each current active hold, release `max(0, hold_wh - actual_requested_wh)` from newest held lots first (only one hold per consumer/slot). If actual demand is missing, do not treat it as observed zero; use the documented scenario fallback request, or zero with `demand_unavailable` and no claim of fulfilled demand. After planning, deliver all current holds up to actual requested Wh. A correctly planned current slot has enough inventory and power; failure of this condition is an invariant violation, not a reason to silently truncate.

Then run a spot pass for each priority tier in ascending order. This pass is independent of the paced target: a consumer can receive more than its forecast-backed hold or average daily target. It spends the consumer's remaining free ERTs and the pool's free EATs only when delivery occurs. For example, with a 20,000 Wh hold and 30,000 Wh actual demand, deliver 20,000 Wh from the hold and attempt 10,000 Wh of extra delivery. If only 4,000 Wh of additional eligible supply is available, deliver 24,000 Wh total and record 6,000 Wh unmet. Redeem exactly 24,000 Wh of each token type, never 30,000 Wh.

```
K = min(EAT_free, discharge_limit - delivered_total_this_slot)
request_i = min(max(0, actual_demand_i - already_delivered_i), ERT_free_i)
a = largest_remainder(requests, K, consumer_uuid)
for each positive a_i: create immediate hold and redeem a_i atomically
```

After the spot pass close all due reservations. If a consumer receives less than requested, record unmet demand and a reason (no ERT, no unreserved energy, power limit, or combination). Future holds are never touched for spot allocation. If there was no discharge, execute charge as in section 3.1. Record zero deliveries as no settlement obligation. Use one aggregate delivered event per consumer/slot, summing reserved and spot delivery, to prevent charging twice. Include tariff reference only; the financial subsystem computes EUR amounts separately.

### 6.4 Tick sequence (authoritative)

1. Lock run and pool; verify expected tick, idempotency key and immutable input snapshot.
2. Advance the entitlement month if necessary without expiring balances; initialise usage counters and budget snapshots; issue funded new month budgets and due approved purchases. Process dated refund/cancellation commands in stable order before planning.
3. Apply standing loss and record any impairments.
4. Read normalised current requests; trim current holds to actual eligible demand.
5. Calculate forecasts and monthly pacing; create rolling hard reservations.
6. Redeem current holds and perform spot allocation.
7. Close due holds; record realised requested demand, actual delivered consumption and unmet demand; update monthly delivered and held counters. Only delivered consumption reduces remaining eligible entitlement. The next tick uses the updated balances to recalculate incremental reservation targets.
8. If no discharge, absorb eligible surplus; mint EATs for net gain.
9. Verify invariants and energy conservation; persist tick result and financial/blockchain outbox events.
10. Advance simulation clock by 900 seconds and commit. Publish UI updates after commit.

A failed tick rolls back everything. No external RPC, HTTP request or Turbo broadcast is permitted inside the tick transaction. Batch playback is a sequence of committed ticks, not a different algorithm. On pause/resume, restart at the first uncommitted slot. On reset, create a new run and namespace; do not rewrite the ledger of the old run.

## 7. Data structures and transaction contract

Use Rails migrations, Active Record models, service objects, PostgreSQL constraints and Minitest. All rows are scoped to a simulation run. Use UUID primary keys (or bigint internal IDs with immutable UUID business keys). Foreign keys must prevent cross-run references; use composite keys or explicit composite constraints. All timestamps are UTC `timestamptz` or Rails UTC datetime values. Use bigint for quantities, cents and sequence numbers. Use enum/check constraints for states. All records that influence a simulation tick must be versioned or immutable after use. Names below are proposed table names, not existing code.

| Table | Required fields (in addition to ID and timestamps) | Keys and rules |
|---|---|---|
| `simulation_runs` | `scenario_key`, `clock_at`, `tick_seconds`, `status`, `next_event_sequence` | Clock advances only on commit; status ready/running/paused/completed |
| `energy_pools` | `run_id`, `nominal_capacity_wh`, `min_soc_bps`, `max_soc_bps`, `capacity_wh`, `stored_wh`, `eat_free_wh`, `eat_held_wh`, `charge_limit_w`, `discharge_limit_w`, `efficiency_n`, `efficiency_d`, `loss_ppm`, `loss_remainder` | One per run; stored = free + held; 0 <= stored <= capacity; capacity derived from fixed SOC limits |
| `energy_consumers` | `run_id`, `consumer_uuid`, `category`, `priority`, `monthly_budget_wh`, `subscription_active`, `profile_version` | Unique run/consumer UUID; priority nonnegative |
| `consumer_monthly_usages` | `run_id`, `consumer_id`, `local_month`, `budget_snapshot_wh`, `delivered_wh`, `held_wh` | Unique run/consumer/local_month; budget snapshot immutable after month starts; usage is reconciled to lot balances, not capped by budget |
| `entitlement_lots` | `run_id`, `consumer_id`, `issued_at`, `issuance_month`, `issuance_key`, `issued_wh`, `free_wh`, `held_wh`, `used_wh`, `refund_pending_wh`, `refunded_wh`, `principal_cents`, `payer_ref`, `funding_ref`, `currency`, `funding_kind`, `issued_priority` | Unique run/issuance_key; issued > 0; principal >= 0; quantity conservation; EUR only; funding_kind paid/grant |
| `reservations` | `run_id`, `pool_id`, `consumer_id`, `slot_at`, `priority_snapshot`, `held_wh`, `delivered_wh`, `released_wh`, `impaired_wh`, `state` | Unique run/pool/consumer/slot; states active/fulfilled/partially_fulfilled/released/impaired; terminal rows cannot be reopened except same-tick spot increment before slot closure |
| `reservation_lots` | `reservation_id`, `lot_id`, `held_wh`, `delivered_wh`, `released_wh`, `impaired_wh` | Unique reservation/lot; lot and consumer must match |
| `demand_observations` | `run_id`, `consumer_id`, `slot_at`, `requested_wh`, `available_at`, `source_ref`, `quality` | Unique run/consumer/slot for selected canonical input; quality observed/modelled/fallback; source traceable |
| `tick_inputs` | `run_id`, `slot_at`, `input_digest`, `surplus_wh`, `canonical_payload` | Unique run/slot; frozen before execution; JSONB payload includes demand/source identifiers |
| `tick_results` | `run_id`, `slot_at`, `input_digest`, `start_wh`, `end_wh`, `charge_input_wh`, `charge_gain_wh`, `charge_loss_wh`, `standing_loss_wh`, `delivered_wh` | Unique run/slot; immutable |
| `deliveries` | `run_id`, `consumer_id`, `slot_at`, `requested_wh`, `delivered_wh`, `unmet_wh`, `funded_value_cents`, `reason_codes` | Unique run/consumer/slot; requested = delivered + unmet |
| `refund_requests` | `run_id`, `consumer_id`, `request_key`, `requested_wh`, `principal_cents`, `payer_ref`, `state`, `external_ref`, `payload_digest` | Unique run/request_key; states pending/submitted/confirmed/rejected/unknown; one original payer per request |
| `refund_lots` | `refund_request_id`, `lot_id`, `quantity_wh`, `value_cents` | Unique request/lot; immutable allocation |
| `energy_events` | `run_id`, `sequence`, `event_key`, `slot_at`, `kind`, `pool_id`, `consumer_id`, `lot_id`, `reservation_id`, `quantity_wh`, `payload` | Unique run/sequence and run/event_key; append-only; deterministic replay |
| `integration_outbox` | `run_id`, `event_key`, `destination`, `payload`, `status`, `attempt_count`, `external_ref` | Unique run/event_key/destination; no network calls in ledger transaction |

Enforce non-negative balances and row conservation with DB checks. Validate cross-row sums at tick commit and after refund or cancellation commands. Monthly delivered and held counters must equal the sum of deliveries and active holds in the corresponding delivery month; update atomically under the run lock. Include monthly usage rows in the lock order after consumers and before lots. Foreign keys, uniqueness and row locks are required; model validations alone are insufficient. Keep source telemetry and financial journal tables in their corresponding modules, not duplicate copies in the energy engine. Use event payload version 1 and document every event's fields in its implementation issue.

### 7.1 State changes

| Event | EAT change | ERT change | Other effect |
|---|---|---|---|
| Charge | Mint free `q` | None | Stored +q |
| Issuance | None | Mint free `q` in new lot | Confirmed principal or grant |
| Hold | Free -q; held +q | Free -q; held +q | Link exact lots to slot; monthly held +q |
| Release reservation | Held -q; free +q (still stored) | Held -q; free +q | Monthly held -q; no delivery or energy loss |
| Delivery | Held -q; burn q | Held -q; used +q | Stored -q; monthly held -q, delivered +q; recognize funded value |
| Free storage loss | Free -q; burn q | None | Stored -q |
| Held storage loss | Held -q; burn q | Held -q; free +q | Stored -q; monthly held -q; impairment |
| Day rollover | None | None | Inventory remains stored |
| Month rollover | None | None | New monthly budget snapshot/counters; new funded lot if due |
| Refund request | None | Free -q; pending +q | Lock original principal |
| Refund confirmed | None | Pending -q; refunded +q | Confirm monetary settlement |
| Refund rejected | None | Pending -q; free +q | Restore entitlement; no monetary release |

Reservation states are derived at slot close: fulfilled if all committed Wh were delivered without release or impairment; partially_fulfilled if positive delivery plus release/impairment; impaired if zero delivery and positive impairment; released otherwise. Keep a reservation with zero held Wh active until its delivery slot closes, so that a new valid hold can reuse it. Record every impairment/release in the journal. Only slot closure sets a terminal state.

### 7.2 Concurrency and idempotency

All balance-changing commands use one `ActiveRecord::Base.transaction`. Obtain `SELECT ... FOR UPDATE` on the run first, then pool, consumers in UUID order, monthly usage rows by consumer/month, lots in FIFO order and reservations in slot/UUID order. Every writer follows this order, including refund callbacks. The run lock intentionally serialises mutations within a run; different runs can proceed independently. For hackathon-scale data, do not introduce distributed locks or separate message brokers.

For a repeated request key and identical digest, return the committed result without changing balances. If the same key has a different digest, reject with conflict. A duplicate tick returns its existing result; an out-of-order new tick is rejected. Generate stable keys from run UUID, event type, slot or command ID, consumer and lot as appropriate. Assign event sequence under the run lock. External retries use the same stable reference. If a provider has no idempotency or transaction lookup, do not automatically retry an unknown payment outcome.

## 8. Refund and prepaid financial accounting

The proposal assumes a prepaid energy entitlement: a paid lot contains an original refundable energy principal, distinct from any disclosed payment service charge. The purchase is not earned revenue on receipt. The financial ledger records a prepaid liability until delivery or refund. No additional energy principal is charged at delivery; separately agreed network/service charges, if any, are outside this proposal. A grant has zero cash principal. Prices and fees require approval; the default demonstration refunds the full unused principal with no deduction. Only the original payer can receive a refund. Requests that span multiple payers must be split into one command per payer. Refunds are simulated by default during accelerated playback; external BoC sandbox settlement is explicitly selected and separately reconciled.

### 8.1 Exact integer valuation

For a lot of `W = issued_wh > 0` and `V = principal_cents >= 0`, define the cumulative value `value(x) = floor(V*x/W)` for integer `0 <= x <= W`.

For each irreversible disposition (delivery or confirmed refund), allocate a contiguous portion of the lot's not-yet-valued Wh. To keep an asynchronous refund's monetary amount fixed, allow at most one pending refund per lot and **exclude the entire affected lot from new reservations and delivery until the refund resolves**. Before accepting a refund, require no active holds on that lot; a consumer may explicitly cancel eligible holds first. Other lots continue operating. This deliberate prototype constraint simplifies exact cent accounting and avoids concurrent valuation conflicts. Do not freeze an entire consumer or run. The free tokens in a frozen lot remain free for accounting but are not eligible for allocation or another refund.

```
X = used_wh + refunded_wh
q = Wh being delivered or requested for refund
assert X + q <= W
amount_cents = value(X+q) - value(X)
```

The refund amount is computed at request creation and persisted. Confirmation moves pending to refunded; rejection restores free without increasing X. Delivery increments used and recognizes the calculated amount. The formula guarantees that the final cumulative delivery value plus confirmed refunds equals exactly V when all Wh are disposed. This spreads rounding over the whole lot. A partial operation may be worth zero cents; preserve the fractional economic balance via the cumulative function. A zero-cent refund needs explicit consumer confirmation; the recommended UI batches small amounts, not a forced forfeiture. Grant cancellation is an internal zero-value terminal operation. For real payments, minimum transfer amounts and fees are provider-dependent and require confirmation. If an external refund cannot meet its minimum, keep the ERTs free and allow the customer to aggregate a larger request. No refund of energy already consumed. No refund based on a later market price.

When allocating, replace `ERT_free_i` in sections 5–6 with the sum of free Wh of eligible (non-frozen) lots. When computing monthly pacing, use only eligible balances. Refund execution is asynchronous: pending locks are durable; confirmed settlement burns ERTs; definitive rejection releases them; timeout/unknown retains locks until reconciled. Never automatically release an unknown payment outcome. At most one pending refund per lot is enforced by the same run lock plus transaction validation.

### 8.2 Financial journal interface

| Event | Debit | Credit |
|---|---|---|
| Confirmed prepaid funding | Designated bank/custody cash asset | Customer prepaid liability |
| Delivered paid energy | Customer prepaid liability | Energy sales revenue |
| Confirmed refund | Customer prepaid liability | Designated bank/custody cash asset |
| Pending refund | No principal posting; reclassify liability only if financial design requires it | No cash movement |

These are illustrative account roles, not a determination that Energy X legally controls custodian assets. Finance issues must establish the correct reporting entity and journal structure. Every posting is balanced, uses cents and has a unique business event key. Investor profit distribution uses recognised net revenue, not gross prepaid receipts. Energy allocation, ERT valuation and finance events commit together in PostgreSQL; external settlement remains asynchronous. At any point for a funded lot: `recognized_cents + confirmed_refund_cents + outstanding_principal_cents = principal_cents`.

## 9. Blockchain decision

For the hackathon, use PostgreSQL for EAT/ERT balances, not a second writable token supply. A local Anvil EVM may anchor ordered energy events or batch commitments, separately from the project ownership-token contract. No consensus or smart contract execution is required for internal allocation. An EAT cannot be transferred or redeemed through an independent wallet interface. This avoids split-brain ownership between SQL and EVM.

Proposed audit contract: authorized writer only; `anchor(run_id_hash, sequence, event_hash)` accepts exactly next sequence for that run and emits the event; repeated same sequence/hash is treated as already recorded by the adapter, different hash is rejected. Canonical event JSON: fixed keys, UTF-8, sorted keys recursively, integer quantities encoded as decimal strings, timestamps UTC ISO 8601, no personal data. Hash with SHA-256; encode as bytes32 for the contract. Compute digest from canonical payload including previous event hash (zero hash for first event). Anvil resets require a new deployment identifier and re-anchoring, not rewriting SQL events. Use transactional outbox and independently query chain receipts. Demo UI distinguishes committed operational event from anchored event. Blockchain audit can detect subsequent discrepancies against an anchored history; it cannot establish that the simulator or meter was truthful or replace conservation checks.

If later approved to put EATs or ERTs on-chain, choose exactly one authoritative ledger per token and define asynchronous settlement, failures and reconciliation before implementation. Do not implement this alternative in parallel during the hackathon.

## 10. Rails service boundaries and issue sequencing

| Service / contract | Input | Output |
|---|---|---|
| `Energy::LargestRemainder.call` | requests keyed by stable key, capacity_wh | allocations keyed by stable key |
| `Energy::Forecast.call` | consumer, target slot, as_of | forecast_wh and provenance |
| `Energy::MonthlyPacing.call` | eligible free balance, remaining requests/holds | incremental slot budget vector (no redemption) |
| `Energy::DailyTarget.call` | free and held eligible ERT Wh, remaining local calendar days | indicative daily target as quotient/remainder; no ledger mutation |
| `Energy::Charge.call` | pool, surplus_wh, delivered_wh | input/gain/loss/unabsorbed Wh |
| `Energy::Entitlements` | issue, lock, release, redeem commands | lot-level balance movements and valuation |
| `Energy::Reserve.call` | pool, consumer, slot, quantity_wh | confirmed hold with lot breakdown |
| `Energy::Refunds` | request, confirm, reject, mark unknown | durable request state and financial event |
| `Energy::Tick.call` | run_id, expected slot, input digest | immutable tick result |
| `Energy::Reconcile.call` | run_id | exact invariant report; no mutation |
| `Energy::OutboxDispatch` | committed outbox row | adapter result; no ledger writes outside commands |

Suggested dependency order (not yet issues): foundation and constraints first; independent pure arithmetic/forecast tests, consumer profiles and input adapters in parallel; entitlement lots and finance interface; reservation and storage services; refunds and tick orchestration; reconciliation and integration tests; UI and optional blockchain audit. Worktree-specific DB setup and pinned stack are supplied in the common issue header. Workers use focused Minitest tests, observe expected red, implement, run green, commit/push. No stubs in production; fixture-backed replay is a functional mode. Coordinator validates and merges serially into dev; manual verification before promotion to main. No scope expansion, TODOs, dead code or incidental refactors.

## 11. Acceptance test vectors

All quantities are Wh unless indicated. Use small integer fixtures where practical; distinguish domain tests from full simulation tests. Exact expected results are mandatory.

| ID | Input | Expected output |
|---|---|---|
| A01 | requests A=5 B=3 C=2; capacity 7 | A=4 B=2 C=1 |
| A02 | A=1 B=1 C=1; capacity 2; stable A<B<C | A=1 B=1 C=0 |
| A03 | capacity 10; requests 2 and 3 | 2 and 3; no over-allocation |
| A04 | all requests zero or capacity zero | all zero |
| F01 | same-weekday valid historical [100,300,200,400] | median 250 |
| F02 | fewer than 4 matching weekday observations; matching quarter-hour [0,100,200,300] | median 150; zero included |
| F03 | no valid observations or profile | 0, forecast_unavailable |
| P01 | remaining request [100,200,300]; free 300 | [50,100,150] |
| P02 | remaining request [100,200,300]; free 900 | [100,200,300] |
| P03 | remaining requests [100,200,300]; free 300; delivered 100, held 100 | [50,100,150]; incremental total 300 |
| P04 | budget 300, delivered 250, held 50, free ERT 500; remaining demand and energy >=500 | up to 500 additional Wh eligible despite reaching recurring budget via delivery and holds |
| P05 | 30 equal daily requests of 20,000; free ERT 300,000 vs 600,000; no carryover | paced daily totals 10,000 vs 20,000 |
| C01 | empty pool, surplus 1,000,000; power 2.5 MW | input 625,000; gain 562,500; loss 62,500; unabsorbed 375,000 |
| C02 | S=4,499,999, C=4,500,000; surplus 100 | input 2; gain 1; loss 1; S=4,500,000 |
| C03 | pool full or positive delivery this tick | no charge or EAT mint |
| C04 | surplus 1; empty pool; efficiency 9/10 | input 0; gain 0; unabsorbed 1 |
| C05 | nominal 5,000,000; min 1000 bps, max 10000 bps; S=0 | displayed stored 500,000; SOC 1000 bps; EAT supply 0; C=4,500,000 |
| C06 | same nominal and minimum; max 8000 bps; S=3,500,000 | displayed stored 4,000,000; SOC 8000 bps; no further charge; C=3,500,000 |
| C07 | S=1000; no demand, charging or loss; advance day/month | S and EAT supply unchanged at 1000 |
| R01 | pool free 100; municipal demand 60, private demand 80, sufficient ERT/power; same slot | municipal 60, private 40 |
| R02 | pool 100, existing private hold 70; municipal request 80; same slot | private 70, municipal 30 |
| R03 | current slot power limit 100; pool 300; two same-tier requests 80 each | 50 each; power headroom zero |
| R04 | current private request 100; future municipal forecast 80; free 100; sufficient ERT and pacing | future municipal hold 80; current private delivers 20 |
| R05 | hold 80, actual demand 50 | release 30 to both original balances, burn/deliver 50; EAT supply decreases 50 |
| R06 | current hold 20,000; realised demand 30,000; free EAT and ERT each >=10,000; spare discharge >=10,000; no competing demand | deliver 30,000; burn 30,000 of each token; no unmet demand |
| R07 | same as R06, but only 4,000 free EAT; other consumers have protected future holds | deliver 24,000; burn 24,000 of each; unmet 6,000; future holds unchanged |
| R08 | current hold 20,000; realised demand 30,000; free ERT 0; sufficient free EAT/power | deliver 20,000; unmet 10,000; no negative balance or issuance |
| R09 | current hold 20,000; realised demand 10,000; no charging/loss | deliver 10,000; unlock remaining 10,000 of both tokens; S decreases only 10,000 |
| R10 | current hold 20,000; realised demand 0; no charging/loss | deliver/burn 0; unlock 20,000 of both; S and EAT supply unchanged; no revenue |
| P07 | 600,000 opening entitlement; day 1 delivers 30,000; 29 days remain | remaining 570,000; baseline 19,655 Wh, remainder 5; five days 19,656 and 24 days 19,655 |
| P08 | 600,000 opening entitlement; day 1 delivers 10,000; 29 days remain | remaining 590,000; baseline 20,344 Wh, remainder 24; 24 days 20,345 and five days 20,344 |
| P09 | free ERT 550,000; future held ERT 20,000; 29 days remain | remaining eligible 570,000; same baseline as P07; incremental pacing uses only 550,000 free Wh, not 570,000 |
| P10 | prior 600,000 entitlement; hold 20,000 then cancel without delivery/refund | remaining entitlement stays 600,000; no token burn or revenue |
| L01 | stored 100, free EAT 10, active holds 90; loss 20 | free EAT 0; held 80; ERT free +10; stored 80 |
| E01 | prior lot free 120; new funded monthly lot 200 | free 320; no burn or expiry; duplicate issuance unchanged |
| E02 | old lot free 120; new lot 200; hold 150 | old lot held 120; new lot held 30 |
| E03 | E02 hold delivers 100, releases 50 | old lot used 100/free 20; new lot free 200; held 0 |
| E04 | paid lot 1000 Wh, 30 cents; already used 400 Wh | recognized 12 cents; free 600 Wh, outstanding 18 cents |
| E05 | E04 refund request 250 Wh | pending 250; free 350 frozen; amount 7 cents; confirm: refunded 250, free 350 eligible, liability 11 cents |
| E06 | E05 definitive rejection instead | free 600; pending/refunded 0; recognized 12; liability 18 cents |
| E07 | E05 unknown result or duplicate callback | pending remains locked until confirmed/rejected; never pay twice |
| E08 | E05 confirmed then use remaining 350 Wh | additional revenue 11 cents; total revenue 23, refunds 7, liability zero |
| E09 | lot 3 Wh, principal 10 cents, three sequential dispositions of 1 Wh | valuations 3,3,4 cents; sum 10 |
| E10 | lot has active holds; refund requested from that lot | reject until holds cancelled or delivered; no balances change |
| E11 | grant 100 Wh, zero principal; approved return 50 | refunded/cancelled 50; no cash payout |
| E12 | lot from different payer in one request | reject or explicitly split before executing; no wrong-payee payment |
| E15 | carried 120, new funded lot 200; ample power/demand | maximum delivery this month 320; after delivery of 200, 120 remains eligible for delivery, rollover or refund |
| E16 | effective entitlement 200, delivered 100, held 60, free 40; cancel 20 | held 40, free 60; effective entitlement 200; stored energy unchanged |
| E17 | budget 600,000; opening carryover 100,000; new funded issuance 600,000; delivered 600,000; held 0 | free 100,000; may deliver another 100,000; maximum total 700,000 |
| E18 | E17; lock 40,000 free Wh for refund | free 60,000; effective entitlement 660,000; confirmation leaves entitlement unchanged; rejection instead restores 700,000 |
| P06 | three equal remaining slot requests of 300,000; new funded budget 600,000; carryover 100,000; no holds | [233,334,233,333,233,333]; total paced target 700,000 |
| E13 | two concurrent requests reserve 80 each against free EAT 100 | combined holds <=100; no negative balance |
| E14 | refund and reserve simultaneously target same eligible ERT | serial order under run lock; no overlap or negative balance |
| T01 | tick exception after hold creation | transaction rollback; clock, journal, balances unchanged |
| T02 | tick submitted twice with same key/digest | same result; no duplicated tokens or deliveries |
| T03 | same tick key, different digest | conflict; no change |
| T04 | reset run | new run namespace, old history unchanged |
| T05 | spring/fall local DST transition | UTC slots unique; local day 92/100 slots respectively |
| B01 | duplicate blockchain anchor same sequence/hash | adapter recognizes prior anchor; no operational balance change |
| B02 | node unavailable | SQL tick commits; outbox remains pending; demo marks unanchored |

### 11.1 End-to-end fixture (small pool)

Use capacity 900 Wh, charge/discharge limit 400 Wh/tick, efficiency 9/10, standing loss zero. Initial pool at protected floor (zero dispatchable energy). Two funded entitlement lots, M municipal 300 Wh and P private 500 Wh, with corresponding monthly budgets 300 and 500 Wh. For this fixture all future forecasts are zero; requests shown below are known at each current slot; no future holds. Monetary values excluded from this fixture.

| Tick | Eligible surplus | M request | P request | Charge input / gain | M / P delivery | Closing stored | Closing free ERT M / P |
|---|---:|---:|---:|---|---|---:|---|
| 1 | 400 | 0 | 0 | 400 / 360 | 0 / 0 | 360 | 300 / 500 |
| 2 | 400 | 0 | 0 | 400 / 360 | 0 / 0 | 720 | 300 / 500 |
| 3 | 400 | 250 | 250 | 0 / 0 | 250 / 150 | 320 | 50 / 350 |
| 4 | 0 | 100 | 300 | 0 / 0 | 50 / 270 | 0 | 0 / 80 |
| 5 | 400 | 0 | 0 | 400 / 360 | 0 / 0 | 360 | 0 / 80 |

Total charge input 1,200; conversion loss 120; delivered 720; stored 360. Verify EAT supply = 360 and ERT issued 800 = used 720 + free 80. On new month, if P receives another funded 500 Wh, P has 580 Wh in its ERT balance and may consume all 580 Wh in that month, subject to available supply; M has zero ERTs unless separately funded. A refund of P's prior 80 Wh removes only that lot's entitlement after settlement, not any EATs.

### 11.2 Property and integration checks

For seeded runs of at least 35,040 ticks (365 days at 15 minutes UTC), assert conservation, monthly delivered and held counters reconcile to deliveries and holds; entitlement lot conservation prevents overspending, protected SOC window, no negative balances, unique event keys, no over-capacity or power-limit breach, no duplicate settlement, lot-level principal reconciliation and deterministic replay given the same inputs/seed. Include month rollover, refund rejection/unknown/confirmation, zero demand, missing observations and both DST transitions. Compare batch execution with single-step execution. Check the engine remains usable without the bank, municipality or EVM connected. Do not call external sandboxes in unit tests. Record performance on actual hardware; no invented benchmark target. The coordinator runs full integration and manual demo checks.

## 12. Approval record and remaining limitations

The user approved the v0.2 decisions subject to corrections: the monthly ERT budget influences paced allocation and limits consumption only in conjunction with the additional carried or purchased entitlements; unused EATs persist as stored energy; battery discharge must stop above zero SOC. Unspent ERTs continue to carry forward and remain refundable.

The v0.5 correction confirms that a reservation is a near-future allocation forecast backed by a hold, not a consumption ceiling. Actual delivered consumption determines redemption. Above-target delivery spends the same remaining entitlement, below-target delivery preserves it, and the next planning cycle uses the updated balance. The daily average formula is indicative; section 5.2 remains the operative demand-weighted reservation algorithm. The v0.4 correction supersedes the v0.3 independent hard monthly cap: carried credits increase current-month eligible consumption. Pacing all eligible credits is retained as the implementation approach; physical availability and allocation priority still apply. The proposed SOC default is 10–100% to retain the approved 4.5 MWh usable capacity; an optional 80% upper limit changes usable capacity to 3.5 MWh. These are simulation parameters, not equipment warranties or recommendations for real battery control. No dynamic degradation modelling is required.

All other approved v0.2 decisions are retained, including 1 Wh units, 15-minute ticks, municipal priority, 24-hour inventory-backed holds, proportional ties, FIFO, original-value refunds, spot allocation within available entitlement, PostgreSQL authority and EVM audit. Real data, tariffs and provider capabilities still require verification. No real-money settlement, physical street-light control or grid delivery. Full API excerpts and implementation issue contracts will follow in Spec Kit. This revision is a document update, not a tested Rails implementation or separate-agent review. It does not create GitHub issues or alter the wider project scope.


# PostgreSQL logical schema

UUID primary keys, UTC timestamptz timestamps, snake_case columns, no additional extensions. Foreign keys retained with restrict-on-delete for recorded events. All columns required unless marked nullable. Rails uses SQL structure dump to preserve checks. Amounts/counters are bigint unless noted; Wh and cents are nonnegative except explicitly signed movements. All enumerations use text and check constraints. Shared timestamp schema and audit fields `created_at`, `updated_at` apply to every table. Every referenced FK is indexed. Local demo personas use a session allowlist of synthetic IDs. Production identity is outside scope.

| Table | Fields and foreign keys | Additional constraints |
|---|---|---|
| people | label text, role text (citizen/operator), public_key text nullable (demo chain address) | unique label; unique nonnull address |
| projects | slug text, target_cents, funding_deadline timestamptz, maturity_at timestamptz, state text, investor_share_bp integer, issuer_label text, chain_token_id bigint | unique slug/token ID; target > 0; maturity after deadline; bp 0–10000 |
| contributions | project_id, person_id, cents, status text (pending/confirmed/failed/refund_pending/refunded), event_key text, fingerprint text | unique event_key; cents > 0; target cap by project lock |
| scenarios | key text, version integer, provenance text, source_kind text (synthetic/replayed), config jsonb, sha256 text | unique key/version; positive version; immutable once in use |
| journal_batches | project_id, event_key text, currency text, kind text, fingerprint text, effective_at timestamptz, source_ref text | unique key; EUR only; immutable posted batches |
| journal_entries | journal_batch_id, line_no integer, account_code text, person_id nullable, cents signed | unique batch/line; nonzero; batch must sum zero at commit |
| periods | project_id, start_at timestamptz, end_at timestamptz, state text (open/closed), gross_cents, costs_cents, reserves_cents, investor_pool_cents, digest text nullable | unique project/start/end; no overlapping closes under project lock; end > start |
| distributions | period_id, person_id, units_snapshot, cents, status text (due/pending/paid/disputed), payment_ref text nullable | unique period/person; unique nonnull payment_ref |
| positions | project_id, person_id, units, status text (pending/active/redeemed) | unique project/person; units >= 0 |
| chain_events | project_id, event_key text, action text, payload_digest text, chain_id integer, contract_address text, tx_hash text nullable, status text (requested/unknown/confirmed/failed) | unique key; unique chain/tx when present |
| provider_operations | project_id, provider text, mode text (simulated/sandbox/read_only), event_key text, request_digest text, provider_ref text nullable, cents nullable, currency text nullable, status text, evidence jsonb | unique provider/mode/event_key; unique nonnull provider/mode/ref for payment intents; status enum created/submitted/authorized/settled/failed/unknown/disputed |
| invoices | project_id, external_ref text, cents, status text (open/batched/settled), payable_to text, active_remittance_id nullable FK | unique project/ref; positive cents |
| remittances | project_id, event_key text, expected_count integer, expected_cents, status text (draft/submitted/approved/rejected/settled), provider_operation_id nullable | unique key; positive count and cents; review batch/invoice project equality |
| remittance_items | remittance_id, invoice_id | unique batch/invoice; active claim stored as nullable invoices.active_remittance_id FK, assigned under invoice lock |
| municipal_readings | source_kind text (synthetic/observed), entity_key text, channel text, observed_at timestamptz, integer_value, unit text, fixture_digest text nullable | unique source/entity/channel/time; provenance required; nonnegative value |

## Operational allocation tables (v0.5 §7)

The following table definitions govern the energy subsystem. Add simulation_runs.scenario_id and simulation_runs.project_id FKs, immutable config_hash text and stable scenario seed identity. Add tick_results.output_digest text, unabsorbed_surplus_wh and baseline_unabsorbed_wh. Add a nullable energy_consumers.person_id FK and unique run/person when assigned, with stable consumer_uuid derived from the scenario identity. Add run_id to reservation_lots and refund_lots for cross-run composite FKs. Add nullable refund_lots.resolved_at and a partial unique index on lot_id where resolved_at IS NULL to enforce a single unresolved refund per lot. Add lot recognized_cents and confirmed_refund_cents counters with sum <= principal. Scenario input manifests contain the source boundary and estimated/observed status.

| Table | Required fields (in addition to ID and timestamps) | Keys and rules |
|---|---|---|
| `simulation_runs` | `scenario_key`, `clock_at`, `tick_seconds`, `status`, `next_event_sequence` | Clock advances only on commit; status ready/running/paused/completed |
| `energy_pools` | `run_id`, `nominal_capacity_wh`, `min_soc_bps`, `max_soc_bps`, `capacity_wh`, `stored_wh`, `eat_free_wh`, `eat_held_wh`, `charge_limit_w`, `discharge_limit_w`, `efficiency_n`, `efficiency_d`, `loss_ppm`, `loss_remainder` | One per run; stored = free + held; 0 <= stored <= capacity; capacity derived from fixed SOC limits |
| `energy_consumers` | `run_id`, `consumer_uuid`, `category`, `priority`, `monthly_budget_wh`, `subscription_active`, `profile_version` | Unique run/consumer UUID; priority nonnegative |
| `consumer_monthly_usages` | `run_id`, `consumer_id`, `local_month`, `budget_snapshot_wh`, `delivered_wh`, `held_wh` | Unique run/consumer/local_month; budget snapshot immutable after month starts; usage is reconciled to lot balances, not capped by budget |
| `entitlement_lots` | `run_id`, `consumer_id`, `issued_at`, `issuance_month`, `issuance_key`, `issued_wh`, `free_wh`, `held_wh`, `used_wh`, `refund_pending_wh`, `refunded_wh`, `principal_cents`, `payer_ref`, `funding_ref`, `currency`, `funding_kind`, `issued_priority` | Unique run/issuance_key; issued > 0; principal >= 0; quantity conservation; EUR only; funding_kind paid/grant |
| `reservations` | `run_id`, `pool_id`, `consumer_id`, `slot_at`, `priority_snapshot`, `held_wh`, `delivered_wh`, `released_wh`, `impaired_wh`, `state` | Unique run/pool/consumer/slot; states active/fulfilled/partially_fulfilled/released/impaired; terminal rows cannot be reopened except same-tick spot increment before slot closure |
| `reservation_lots` | `reservation_id`, `lot_id`, `held_wh`, `delivered_wh`, `released_wh`, `impaired_wh` | Unique reservation/lot; lot and consumer must match |
| `demand_observations` | `run_id`, `consumer_id`, `slot_at`, `requested_wh`, `available_at`, `source_ref`, `quality` | Unique run/consumer/slot for selected canonical input; quality observed/modelled/fallback; source traceable |
| `tick_inputs` | `run_id`, `slot_at`, `input_digest`, `surplus_wh`, `canonical_payload` | Unique run/slot; frozen before execution; JSONB payload includes demand/source identifiers |
| `tick_results` | `run_id`, `slot_at`, `input_digest`, `start_wh`, `end_wh`, `charge_input_wh`, `charge_gain_wh`, `charge_loss_wh`, `standing_loss_wh`, `delivered_wh` | Unique run/slot; immutable |
| `deliveries` | `run_id`, `consumer_id`, `slot_at`, `requested_wh`, `delivered_wh`, `unmet_wh`, `funded_value_cents`, `reason_codes` | Unique run/consumer/slot; requested = delivered + unmet |
| `refund_requests` | `run_id`, `consumer_id`, `request_key`, `requested_wh`, `principal_cents`, `payer_ref`, `state`, `external_ref`, `payload_digest` | Unique run/request_key; states pending/submitted/confirmed/rejected/unknown; one original payer per request |
| `refund_lots` | `refund_request_id`, `lot_id`, `quantity_wh`, `value_cents` | Unique request/lot; immutable allocation |
| `energy_events` | `run_id`, `sequence`, `event_key`, `slot_at`, `kind`, `pool_id`, `consumer_id`, `lot_id`, `reservation_id`, `quantity_wh`, `payload` | Unique run/sequence and run/event_key; append-only; deterministic replay |
| `integration_outbox` | `run_id`, `event_key`, `destination`, `payload`, `status`, `attempt_count`, `external_ref` | Unique run/event_key/destination; no network calls in ledger transaction |

Enforce non-negative balances and row conservation with DB checks. Validate cross-row sums at tick commit and after refund or cancellation commands. Monthly delivered and held counters must equal the sum of deliveries and active holds in the corresponding delivery month; update atomically under the run lock. Include monthly usage rows in the lock order after consumers and before lots. Foreign keys, uniqueness and row locks are required; model validations alone are insufficient. Keep source telemetry and financial journal tables in their corresponding modules, not duplicate copies in the energy engine. Use event payload version 1 and document every event's fields in its implementation issue.

Use checked bigint conversion after arbitrary-precision intermediate calculations. Operational lock order is run → pool → consumers → month usages → lots → reservations. If a tick posts finance, acquire the project lock last. Finance paths holding the project lock never start an energy command. A deferred journal trigger checks sum zero and at least two nonzero entries at commit. Keep posted journal content and tick results immutable.

