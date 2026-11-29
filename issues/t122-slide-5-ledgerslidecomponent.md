# T122 · Slide 5: LedgerSlideComponent

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/ledger_slide_component.rb`
- `app/components/ledger_slide_component.html.erb`
- `test/components/ledger_slide_component_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 346–389 and `inc`, `plan`, `chain`, `checks`, `providers` in `renderVals`
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `income`, `eleni`, `audit`, `checks`, `providers`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. Root `<div id="ledger">`, three columns. Left `What the battery earned · live`: period line `<container days, one decimal> container-days so far · costs pro rata from the central plan`, nine rows (energy delivered, revenue, `Operation & maintenance`, insurance, end-of-life recycling reserve, PV park owner (10%), Energy X management fee, Energy X revenue share with the text switching on zero, to investors), Ελένη's share in euros with two decimals, the note about sunny days.
2. Middle `Per container per year · central plan`: the nine rows of `config/energy_x/plan.json` as text, then `Energy X takes its 8% revenue share only above a 5% investor IRR.`
3. Right `Proof on chain`: the audit records (kind, `#seq`, text, first 32 hash characters), the three checks with `OK` or `FAIL`, the provider chips `<name> · <LIVE SANDBOX|SIMULATED>`.

## Tests first

- Fixture: revenue `€974`, to investors `€566`, `Operation & maintenance` present, `O&M (3%` absent, `Investor IRR` `7.6%`, no `grant`.
- Three checks read `OK`; a snapshot with one `ok: false` reads `FAIL`.
- Four provider chips with their modes.

## Scoped command

```sh
bin/rails test test/components/ledger_slide_component_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T122-slide-5-ledgerslidecompo` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
