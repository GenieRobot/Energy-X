# T129 · Chain wiring: mint on funding, anchor each hour

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 4 | sonnet | 25 min | [T110](t110-chain-client-over-json-rpc.md), [T103](t103-run-advance-seed-and-blackout.md), [T105](t105-funding-project-contributions-crowd.md), [T104](t104-audit-hash-chain-and-hourly-anchor.md) | FR-08 |

## Owned paths

- `app/services/energy_x/chain_sync.rb`
- `config/initializers/energy_x_chain_sync.rb`
- `test/services/energy_x/chain_sync_test.rb`

## Read first

- [chain document](../docs/integrations/chain.md)
- [service contracts](../specs/001-energy-x/contracts/services.md) (notifications)
- [data model](../specs/001-energy-x/data-model.md) (`chain_ops`)

## Build

1. `ChainSync.subscribe!` (called from the initializer): on `energy_x.project_live` create one `chain_ops` mint row per contribution (`dedupe_key` `mint:<contribution id>`, payload wallet, token id, euros); on `energy_x.hour_anchored` one anchor row (`anchor:<audit seq>`); on `energy_x.beat_committed` call `drain`.
2. `ChainSync.drain(limit: 30)`: return 0 at once unless `Chain.available?`; for each pending row call `Chain.mint!` or `Chain.anchor!`, store hash and block, status `confirmed`; on `Chain::Error` increment `attempts` and mark `failed` after three.

## Tests first

- A live project with 23 contributions creates 23 mint rows; publishing the notification twice creates no more.
- `drain` with a recording chain confirms rows in id order, at most `limit`; a second `drain` sends nothing for confirmed rows.
- Chain unavailable: `drain` returns 0 and rows stay `pending`. Three errors mark a row `failed`.

## Scoped command

```sh
bin/rails test test/services/energy_x/chain_sync_test.rb
```

## Acceptance

- [ ] Green without Anvil

## Workflow

- Branch `feature/T129-chain-wiring-mint-on-fun` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
