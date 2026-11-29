# T103 · Run advance, seed and blackout

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 3 | sonnet | 35 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md), [T102](t102-dispatch-engine-energyx-tick.md), [T104](t104-audit-hash-chain-and-hourly-anchor.md) | FR-01 |

## Owned paths

- `app/services/energy_x/advance.rb`
- `app/services/energy_x/blackout.rb`
- `app/services/energy_x/seed.rb`
- `db/seeds.rb`
- `test/services/energy_x/advance_test.rb`
- `test/services/energy_x/blackout_test.rb`
- `test/services/energy_x/seed_test.rb`

## Read first

- [service contracts](../specs/001-energy-x/contracts/services.md) (order inside one advance request, event texts)
- [dispatch rules](../docs/algorithms/dispatch.md) (beats)
- [data model](../specs/001-energy-x/data-model.md)

## Build

1. `EnergyX::Seed.call`: delete all rows of the nine tables, create the `demo` run with `Tick.new_state` plus `prng: 20261128`, `blackout: {phase: "none", n: 0}`, `pack_customers: 0`, `pack_seeded: false`, `eleni_tokens: 0`, `focus_project_id: nil`; write the `Genesis` audit record; run 168 steps through `Advance` internals so `ticks` holds them. `db/seeds.rb` calls it.
2. `EnergyX::Advance.call(steps:, expected_index:)`: the five-step order of the service contract. Clamp `steps` to 0–16. Insert one `ticks` row per step; insert a `ledger_events` row with the exact kind and text table when the row has an event; call `Audit.anchor_hour(step:)` when the new step index is divisible by 4. Call `EnergyX::Funding.crowd_step!(run:)` and `EnergyX::Packs.crowd_step!(run:)` once per call. Save `runs.state` and `step_index`.
3. `EnergyX::Blackout.trigger!(run:)` sets phase `fault` unless a blackout is running and writes the ledger event `Grid fault · line failure · supply lost · city dark`. `Blackout.step!(run:)` advances the machine once per beat as in the dispatch rules and returns `{fault:, support:, forced_steps:}`; at the end of `restore` it writes an audit record `Anchor · Grid support event · <kWh> kWh delivered to the grid operator`.

## Tests first

- Seed: `step_index` 192, 168 tick rows, curtailed over the last 96 rows 12,455,010 Wh, one audit record.
- Advance 96 steps in calls of 4: tick rows are contiguous and unique; totals equal `Tick` run directly.
- Stale index returns `:stale` and writes nothing. Two threads calling with the same `expected_index`: exactly one returns `:ok`.
- Events: a charging step writes `Charge` with `+562,500 EAT minted · 63 kWh conversion loss`-style text; an hour with events writes one `Anchor` audit record.
- Blackout: after `trigger!`, six calls advance no step; the following calls advance one step each with support until four have run or the battery is empty; then phase `done`, then `none` after twelve calls. Use a run with one live unit and stored energy.

## Scoped command

```sh
bin/rails test test/services/energy_x/advance_test.rb test/services/energy_x/blackout_test.rb test/services/energy_x/seed_test.rb
```

## Acceptance

- [ ] `bin/rails db:seed` leaves the run at step 192
- [ ] No network or chain call happens inside the transaction

## Workflow

- Branch `feature/T103-run-advance-seed-and-bla` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
