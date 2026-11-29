# T108 · Read model: the snapshot

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 4 | sonnet | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md), [T103](t103-run-advance-seed-and-blackout.md), [T105](t105-funding-project-contributions-crowd.md), [T106](t106-packs-offers-orders-crowd-reservations.md), [T107](t107-income-statement.md), [T104](t104-audit-hash-chain-and-hourly-anchor.md) | FR-09 |

## Owned paths

- `app/services/energy_x/read_model.rb`
- `test/services/energy_x/read_model_test.rb`

## Read first

- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 844–1005 (`renderVals`: phase, mode, checks, providers, city)
- [finance](../docs/algorithms/finance.md)

## Build

1. `EnergyX::ReadModel.call` builds the Hash of the snapshot contract in one read transaction from `runs`, the last 96 `ticks`, the focus project with its newest 8 contributions, `pack_orders` totals, the last `provider_operations` row per provider, the newest 5 audit records, the newest 10 ledger events.
2. `run.phase` and `pool.mode` by the prototype's rules. `checks`: conservation and entitlement from the state, hash chain from `Audit.intact?`. `providers`: configured modes from `EnergyX::Config`, the chain as `live` or `simulated` (off). `city`: from the scenario tables and the current slot; yearly constants 239,175,375 Wh, 4,376,909 cents, 155,463 kg.
3. Before any project exists `project` has status `none`, name `No project yet`, zeros and an empty feed.

## Tests first

- On a seeded run the key set, recursively for Hash values, equals the fixture's key set (array elements compared by their first element).
- After `Seed`, `curtailed_24h_wh` is 12,455,010 and `project.status` is `none`.
- After a project goes live and a pack is ordered: `pool.units` 1, `eleni.ert_issued_wh` 150,000, `api.boc` nil when no operation exists and filled when one does.
- The whole snapshot survives `JSON.generate` and contains no Float.

## Scoped command

```sh
bin/rails test test/services/energy_x/read_model_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T108-read-model-the-snapshot` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
