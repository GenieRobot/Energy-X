# T015 · Reconcile local chain receipts

**Release group** P0  
**Depends on** T012, T014  
**Requirement** FR-06

## Owned paths

- `app/services/energy_x/chain.rb`
- `app/models/position.rb`
- `app/models/chain_event.rb`
- `lib/tasks/chain.rake`
- `db/migrate/*_create_chain_registry.rb`
- `test/services/chain_test.rb`

## Implementation

Implement Chain.publish/reconcile and energy_x:chain_deploy using local Foundry tools, a reviewed contract address and secret material from local environment. Request event before send. On ambiguous timeout reconcile receipt/log by bytes32 event digest before retry. Confirm receipt chain/contract/log/balance, then mark position active under project lock. T016 owns maturity orchestration.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails generate migration CreateChainRegistry
(cd chain && forge test)
bin/rails test test/services/chain_test.rb
```

- [ ] Verify RPC chain 1 rejected; duplicate mint event yields one active position; unknown stays pending until matching receipt arrives
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Funding, investment and settlement

## Funding

Project states `open → funded → operating → maturing → closed` or `open → expired`. Commit only before deadline, under project lock, with positive EUR cents and sum of pending and confirmed <= target. Confirmation books debit simulated escrow cash, credit contribution liability. A definitively failed payment frees headroom. Funding requires exact target in confirmed funds. Under lock, approved commissioning releases funds by debit contribution liability and credit escrow cash (disbursement), with units issued by separate durable chain operations. Expiry cancels pending commitments; any late confirmed cash is immediately refunded through a compensating ledger entry, linked to the provider transaction. Refund cannot exceed amounts confirmed. Campaigns are funded separately per project. On-chain unit count is one integer unit per contributed cent so fractional subscriptions represent exact project shares.

## Energy and distribution

For ERT delivery recognize prepaid principal under v0.5 §8. For an irreversible disposal of q Wh from a lot with W issued Wh and V cents, where X = previously used plus confirmed refunded Wh, value it as floor(V × (X+q)/W) − floor(V × X/W). A pending refund freezes that lot before the remaining free Wh can be reserved and is not a completed disposal. Post delivery revenue as prepaid liability debit and energy sales revenue credit in the same tick. Settlement never charges a second energy principal. Acquisition cost is the half-up cent result of total charger intake Wh × input cents/kWh ÷ 1,000 per close window.

Net = revenue − purchased energy − operating costs − fees − reserve funding. If net <= 0, pay zero and retain shortfall. Investor pool = floor(max(0, net) × investor share bp / 10000). Allocate floor(pool × holder units / total units), then award leftover cents in descending remainder order, stable holder ID ascending for ties. Snapshot eligible confirmed ownership before close and persist it with the period. Backdated transfer cannot change a closed statement. Reject a positive investor pool when no active confirmed ownership exists. For charge costs, store acquisition tariff in the immutable scenario and sum tick intake × acquisition tariff over the close window. Report shortfalls in the period trace. Post debit distribution expense and credit payable per holder, then debit payable and credit simulated cash only after matched settlement. Money journal entries sum to zero with debit positive, credit negative; each journal includes >=2 nonzero entries for one project and one currency. Persist eligible cost and reserve entries separately. Reserve allocation is shown distinctly from operating expenses. Refund, reconciliation and payout events carry a unique key and immutable amount.

The v4.1 model gives 20,000,000 cents gross, 6,000,000 cents costs/reserves, 70% investor share, investor pool 9,800,000 cents. A 0.1% holder receives 9,800 cents. This illustrates the formula and is not a promised return. Golden operational demo uses 180,000 Wh delivered from a 200,000 Wh prepaid lot at 3,600 cents principal and 200,000 Wh input at 5 cents/kWh, 400 cents opex and 200 cents reserves. Gross 3,240 cents, acquisition 1,000, distributable 1,640, investor pool 1,148, two holders at 60/40 receive 689/459 cents. Paid lot liability remaining is 360 cents.

## Chain and maturity

Allowlist local RPC host and chain ID 31337. Local operator creates project ID and capped issue supply. Mint only after release; chain consumes opaque bytes32 event IDs per transition, and DB reconciliation requires successful receipt, correct chain and contract, expected event and balance. Record distribution digest of canonical project/period, holder and cents ledger snapshot with no PII; ledger persists EUR. Disable ordinary transfers in core; allow mint and burn. At maturity settle outstanding payouts and final proceeds under the agreed waterfall, then approve burn for each position. Failed/unknown payout prevents burn. Reconcile supply after burn, then close the project under lock. No automatic rollover into replacement assets.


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


# Shared service contracts

Ruby keyword arguments. Each write returns an immutable receipt with event_key, outcome and relevant entity IDs. Stable outcomes are `accepted`, `pending`, `rejected`, `conflict`, `unknown`, `blocked`. Return the persisted receipt for the same key and fingerprint. Use HTTP 422 for invalid input, 409 for key/state conflicts, 404 for hidden or missing resource. Normalized amounts use integers and timestamps use UTC ISO8601. Project/run/person IDs must agree on ownership. Callers never supply their own privileged role or payment confirmation.

| Service | Entry points |
|---|---|
| EnergyX::ScenarioImport | `call(io:, manifest:)` → immutable scenario with row counts and digest |
| EnergyX::Runner | `set_state(run_id:, state:)`; `advance(run_id:, expected_index:)` → tick receipt |
| EnergyX::Battery | `charge(config:, stored_wh:, surplus_wh:, delivered_wh:)`; `standing_loss(stored_wh:, loss_ppm:, remainder:)` → output-side Wh and loss |
| EnergyX::Allocate | `plan(run_id:, slot_at:, requests:)`; `deliver(run_id:, slot_at:, requests:)` → holds and per-consumer committed delivery after spot allocation |
| EnergyX::Forecast | `call(consumer_id:, target_slot:, as_of:)` → integer Wh and provenance |
| EnergyX::Entitlements | `issue(run_id:, consumer_id:, funding:, issuance_key:)`; lock/release/redeem by exact reservation lot; month usage reconciled in same transaction |
| EnergyX::Packages | `purchase(consumer_id:, wh:, cents:, event_key:)`; `refund(consumer_id:, lot_id:, wh:, event_key:)`; `resolve_refund(request_id:, operation_id:)` |
| EnergyX::Journal | `post(project_id:, event_key:, kind:, effective_at:, source_ref:, lines:)`; lines contain account_code, optional person_id, signed cents |
| EnergyX::Funding | `commit(project_id:, person_id:, cents:, event_key:)`; `confirm(contribution_id:, payment_ref:)`; `release(project_id:, event_key:)`; `expire(project_id:, at:)` |
| EnergyX::Distribution | `close(project_id:, start_at:, end_at:, event_key:)`; `reconcile(distribution_id:, operation_id:)` |
| EnergyX::Settlement | `submit(project_id:, event_key:, cents:, currency:, purpose:, counterparty_ref:)`; `authorize(operation_id:, approval_ref:)`; `status(operation_id:)` |
| EnergyX::Chain | `publish(project_id:, event_key:, action:, payload:)`; `reconcile(event_key:)` |
| EnergyX::Remittance | `submit(project_id:, invoice_ids:, expected_count:, expected_cents:, event_key:)`; `decide(batch_id:, approved:)`; `reconcile(batch_id:, operation_id:)` |
| EnergyX::Municipal | `devices(entity_type:, entity_name:)`; `latest(entity_type:, entity_name:, keys:)`; `range(entity_type:, entity_name:, start_ts:, end_ts:, keys:)` |

Services named for domain behavior have no provider-specific payloads. Payment DTO contains op ID, status, expected and matched amount, and privacy-safe provider reference. Municipal adapters return readings only after authorized device/channel/unit mappings validate. Persistence invariants and fields are in the [data model](../specs/001-energy-x/data-model.md).

