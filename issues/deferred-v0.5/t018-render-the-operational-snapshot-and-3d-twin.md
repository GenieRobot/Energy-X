# T018 · Render the operational snapshot and 3D twin

**Release group** P0  
**Depends on** T002  
**Requirement** FR-03 FR-07 FR-10

## Owned paths

- `app/controllers/runs_controller.rb`
- `app/services/energy_x/snapshot.rb`
- `app/views/dashboard/index.html.erb`
- `app/javascript/controllers/twin_controller.js`
- `vendor/javascript/three.module.js`
- `vendor/javascript/three.core.js`
- `vendor/javascript/three.LICENSE`
- `test/system/twin_test.rb`

## Implementation

Implement Snapshot.call(run_id:). Stage a reviewed route registration for the coordinator to wire at merge. Use verified Three.js 0.180.0 module plus local license, coordinate importmap and routes. Build three selectable procedural nodes in a simple geographically oriented scene with fictional placement, battery fill and day/night time. Fetch consistent polling snapshots; render textual controls and WebGL fallback. Work from committed mock read contract first. Wire to persistence after T009 and T023 (integration dependencies).

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test:system
bin/rails test test/system/twin_test.rb
```

- [ ] Verify an older poll cannot overwrite step 2; 180000 Wh dispatchable, 680000 Wh indicated including reserve; keyboard works with or without WebGL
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

