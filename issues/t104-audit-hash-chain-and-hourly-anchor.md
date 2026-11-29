# T104 · Audit hash chain and hourly anchor

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 20 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-07 |

## Owned paths

- `app/services/energy_x/audit.rb`
- `test/services/energy_x/audit_test.rb`

## Read first

- [data model](../specs/001-energy-x/data-model.md) (audit hash, hour anchor)
- [service contracts](../specs/001-energy-x/contracts/services.md) (notifications)

## Build

1. `EnergyX::Audit.record(kind:, text:, step:)`: next `seq`, `prev_hash` of the last record (64 zeros for the first), hash as defined, inside the caller's transaction with a lock on the last record.
2. `EnergyX::Audit.anchor_hour(step:)`: if ledger events exist with an id above the one covered by the previous anchor, compute the digest, write the `Anchor` record with the text of the data model, publish `energy_x.hour_anchored`, return the record; otherwise nil.
3. `EnergyX::Audit.intact?`: recompute every hash in order.

## Tests first

- Three records chain correctly; the known hash of `Genesis` equals `Digest::SHA256.hexdigest("#{'0'*64}|1|Genesis|Energy X audit chain started|24")`.
- Changing one record's text makes `intact?` false.
- `anchor_hour` with new ledger events writes one record and publishes one notification; called again without new events it returns nil.

## Scoped command

```sh
bin/rails test test/services/energy_x/audit_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T104-audit-hash-chain-and-hou` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
