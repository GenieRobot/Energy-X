# T106 · Packs: offers, orders, crowd reservations

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 3 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md), [T104](t104-audit-hash-chain-and-hourly-anchor.md) | FR-05 |

## Owned paths

- `app/services/energy_x/packs.rb`
- `test/services/energy_x/packs_test.rb`

## Read first

- [dispatch rules](../docs/algorithms/dispatch.md) (beats: pack crowd)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 708–715 (`packCrowd`) and 786–801 (`phoneOrder`)
- [service contracts](../specs/001-energy-x/contracts/services.md) (business event texts)

## Build

1. `Packs.offers`: the three offers of `config/energy_x/offers.json`.
2. `Packs.order!(run:, offer_id:, provider_operation: nil)`: unknown offer raises; create a `pack_orders` row of kind `you` with `lot_ref` `lot-%06d`; add the pack's Wh to `runs.state` `ert`, `ert_issued` and `pack_wh`; `pack_customers += 1`; `pack_seeded = true`; audit record `Reservation` and the ledger event with the exact text.
3. `Packs.crowd_step!(run:)`: the rule of the dispatch document, using the run's PRNG; one `pack_orders` row of kind `crowd` per call and one ledger event `<n> more customers · +<MWh> MWh a month via Jinius`.

## Tests first

- Order `pkg-home-150kwh`: entitlement 150,000 Wh, reserved 150,000 Wh, one audit record, lot `lot-000001`.
- Crowd does nothing before an order or with zero units. With one unit it reaches exactly 90,000,000 Wh within 12 calls and then stops.
- Unknown offer raises and writes nothing.

## Scoped command

```sh
bin/rails test test/services/energy_x/packs_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T106-packs-offers-orders-crow` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
