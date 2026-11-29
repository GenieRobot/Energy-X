# T011 · Persist offline payment lifecycle

**Release group** P0  
**Depends on** T002  
**Requirement** FR-01 FR-05 FR-08

## Owned paths

- `app/services/energy_x/settlement.rb`
- `app/services/energy_x/providers/simulated_payment.rb`
- `test/services/simulated_payment_test.rb`

## Implementation

Implement Settlement.submit, authorize, status and persisted simulator states created, submitted, authorized, settled, failed, unknown and disputed. Use deterministic test controls with explicit operator actions; restart continues pending state. Verify positive integer cents, EUR and equivalent fingerprint. External amount/ref are evidence while downstream finance owns journals.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/services/simulated_payment_test.rb
```

- [ ] Verify 355 EUR cents progresses through distinct states; failure and timeout stay distinct; duplicate submit returns same row
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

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

