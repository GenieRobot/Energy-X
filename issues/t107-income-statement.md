# T107 · Income statement

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 15 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-02 |

## Owned paths

- `app/services/energy_x/income.rb`
- `test/services/energy_x/income_test.rb`

## Read first

- [finance](../docs/algorithms/finance.md)
- [vectors](../docs/validation/vectors.json) → `v6_income`

## Build

1. `EnergyX::Income.call(revenue_ueur:, container_steps:, units:, eleni_tokens:)` with the formulas of the finance document and the yearly amounts from `config/energy_x/plan.json`. Integer cents only.

## Tests first

- `v6_income.input` gives `v6_income.output` exactly.
- Zero units and zero revenue give all zeros.
- Below the hurdle the share is 0; above it the share is capped at 8% of revenue.

## Scoped command

```sh
bin/rails test test/services/energy_x/income_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T107-income-statement` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
