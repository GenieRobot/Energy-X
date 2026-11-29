# T117 · Pool column: PoolComponent

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/pool_component.rb`
- `app/components/pool_component.html.erb`
- `test/components/pool_component_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 95–147
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `pool`, `now`, `today`, `eleni`, `packs`, `api.jinius`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. Root `<div id="pool">` at left 16, top 96, width 340, with four boxes: battery pool (spec line, SOC ring with `stroke-dasharray` `(stored/capacity above floor) × 305.4`, indicated kWh, EAT supply, PV linked, mode, power bar: discharge left in `#6A9BEA`, charge right in `#4FC3F7`); `TODAY · MWh` with six tiles in this order: Stored, Curtailed, Unmet, Streetlights, EnergyPass, To grid; Ελένη's row (`reserved energy left`, `<kwh> of <kwh> kWh · <tokens> tokens`); `JINIUS API · LAST RESPONSE` with the mode badge, the response line, and `EnergyPass reserved · <customers> customers · <MWh, one decimal> MWh a month`.
2. With `api.jinius` nil the response line reads `no request yet · reserve a pack on the phone` and the badge is omitted.

## Tests first

- Six tile labels in order with fixture values.
- Ring dash value computed from the fixture.
- Jinius box shows the fixture's reference and `SIMULATED`; with `api.jinius` nil it shows the waiting text.

## Scoped command

```sh
bin/rails test test/components/pool_component_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T117-pool-column-poolcomponen` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
