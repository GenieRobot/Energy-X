# T105 · Funding: project, contributions, crowd

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 3 | sonnet | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md), [T104](t104-audit-hash-chain-and-hourly-anchor.md) | FR-04 |

## Owned paths

- `app/services/energy_x/prng.rb`
- `app/services/energy_x/funding.rb`
- `test/services/energy_x/prng_test.rb`
- `test/services/energy_x/funding_test.rb`

## Read first

- [dispatch rules](../docs/algorithms/dispatch.md) (beats: funding crowd)
- [data model](../specs/001-energy-x/data-model.md) (wallet, token id, project code)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 723–766 (`investor`, `buy`, `fund`, `finishFunding`)
- [service contracts](../specs/001-energy-x/contracts/services.md)

## Build

1. `EnergyX::Prng`: mulberry32 with 32-bit masking; `#next_uint32`, `#rand`, `#state`.
2. `Funding.create_project!(category:, capacity_wh:, site:)`: next sequence, code, slug, name (`Solar-side battery · <site>` for B, `Grid-side battery · <site>` for C), goal 20,000,000 cents per MWh, status `funding`, sets `runs.state["focus_project_id"]`, audit record `ProjectCreated`. `Funding.ensure_demo_project!` creates `EX-01-B` (5 MWh, site `Next to PV plant 1`) if no focus project exists. `Funding.focus_project`.
3. `Funding.contribute!(project:, who:, kind:, amount_cents:, provider_operation: nil)`: under a project lock; refuse unless `funding` and `amount_cents <= goal - raised`; create the contribution with wallet and audit record `Purchase` (`<who> · <euros> <code> · funds to BoC custody`); kind `you` sets `seeded` and adds the euros to `runs.state["eleni_tokens"]`, and writes the ledger event `Contribution`. Reaching the goal: status `live`, audit record `Mint` (`ERC-1155 <code> · <euros> tokens to <n> holders`), ledger event `Live`, `runs.state["units"] += capacity_wh / 5_000_000`, publish `energy_x.project_live`.
4. `Funding.crowd_step!(run:)`: three purchases when the focus project is `funding` and `seeded`, using names from `config/energy_x/names.json` and the PRNG state in the run. `Funding.finish!(run:)`: purchases until live (at most 400).

## Tests first

- PRNG: seed 20261128 gives the five values of `vectors.json` → `prng.first5_uint32`.
- Crowd does nothing before a `you` contribution. After one of 25,000 cents it reaches exactly 100,000,000 cents within 12 `crowd_step!` calls, never above; `holders_count` equals the number of contributions; status `live`; `units` 1; one `Mint` audit record; one `energy_x.project_live` notification.
- A contribution above the remaining amount, or after `live`, raises a refusal and writes nothing.
- `finish!` on an unseeded project makes it live.
- Wallets are 42 characters and equal for equal names.

## Scoped command

```sh
bin/rails test test/services/energy_x/prng_test.rb test/services/energy_x/funding_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T105-funding-project-contribu` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
