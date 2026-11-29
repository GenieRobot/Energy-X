# T019 · Expose independent investment and package workflows

**Release group** P0  
**Depends on** T012, T017  
**Requirement** FR-01 FR-07

## Owned paths

- `app/controllers/projects_controller.rb`
- `app/controllers/contributions_controller.rb`
- `app/controllers/packages_controller.rb`
- `app/views/projects/`
- `app/views/packages/`
- `test/integration/citizen_flows_test.rb`

## Implementation

Connect signed synthetic personas to project and package forms. Render conditions, provenance and payout/ownership status using pending or matched domain receipts. Provide independent navigation. Project detail shows share and declared risks; package detail shows prepaid, held, consumed and refunded Wh. Coordinate root routes.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/integration/citizen_flows_test.rb
```

- [ ] Verify citizen A cannot see B balance; package buyer without units purchases 300 Wh; same form event repeated books once
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Rails web surface

| Method and route | Inputs and result | Access |
|---|---|---|
| GET / | Server-rendered Nicosia scene/dashboard, equivalent text and independent navigation | demo viewer |
| GET /projects/:slug | project target, confirmed funds, conditions, owner's position and statements | viewer; owner data filtered |
| POST /projects/:slug/contributions | cents, event_key; 303 to receipt | signed-in demo citizen |
| GET /packages | configured package, owned ERT lots, balance and active hold | citizen |
| POST /packages | package key and event_key; 303 to receipt | citizen |
| POST /packages/:lot_id/refund | wh and event_key; 303 to receipt | lot owner |
| GET /runs/:id/snapshot | JSON read model of committed tick | viewer of demo run |
| PATCH /runs/:id | running/paused; 303 to dashboard | operator and CSRF guard |
| GET /ops/remittances | batches and reconciliation states | operator |
| GET /up | boot liveness | public, no domain state |

Snapshot fields `run_id`, `step_index`, `at`, `source`, `stored_wh` (dispatchable), `indicated_stored_wh`, `reserve_wh`, `capacity_wh`, `generation_wh`, `delivered_wh`, `loss_wh`, `curtailment_wh`, `baseline_curtailment_wh`, `funded_cents`, `payout_cents`, `municipal` (source, freshness, label; nullable). Use one consistent read transaction; no funds, personally identifying data or credentials in viewer snapshot. All numeric fields must be bounded to JavaScript safe integer range by serialization checks. Before first tick, use zero counters and null timestamp/step. Poll every 1s while visible using latest committed index with conditional GET; reject older responses. Scene selections use accessible buttons and focus. Count animations are presentational and obey reduced motion.

