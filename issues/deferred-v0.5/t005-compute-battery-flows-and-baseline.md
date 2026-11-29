# T005 · Compute battery flows and baseline

**Release group** P0  
**Depends on** T002  
**Requirement** FR-03

## Owned paths

- `app/services/energy_x/battery.rb`
- `app/models/energy_pool.rb`
- `db/migrate/*_create_battery_states.rb`
- `test/services/battery_test.rb`

## Implementation

Implement v0.5 §3 battery functions with output-side stored_wh, one charge efficiency and standing loss remainder. Add EnergyPool table and checks: S = EAT free + held and 0 <= S <= C. Keep pure arithmetic independent of DB. The integration task owns ledger writes.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails generate migration CreateBatteryStates
bin/rails test test/services/battery_test.rb
```

- [ ] Verify C01–C07 and L01. A 200000 Wh input creates 180000 dispatchable Wh; the 500000 Wh reserve is excluded from EAT supply.
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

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

