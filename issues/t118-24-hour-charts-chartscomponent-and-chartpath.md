# T118 · 24-hour charts: ChartsComponent and ChartPath

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | sonnet | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/charts_component.rb`
- `app/components/charts_component.html.erb`
- `test/components/charts_component_test.rb`
- `app/services/energy_x/chart_path.rb`
- `test/services/energy_x/chart_path_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 148–179, `chart()` 836–843 and the `charts:` block inside `renderVals`
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `history`, `grid_limit_wh_per_step`, `pool`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. `app/services/energy_x/chart_path.rb` (owned here): `ChartPath.new(rows, height:, max:)` with `#area(lower, upper)` (lambdas over a row → SVG path string, upper edge forward, lower edge back), `#line(fn)`, `#hline(value)`, `#grid`. Width 404, x = `i × 404 / 95`, y = `height − 1 − min(v, max) / max × (height − 4)`, one decimal.
2. Root `<div id="charts">` at right 16, top 96, width 440, title `LAST 24 H`, four charts: **Solar output · MW** (bands: to grid `#4CC38A` = gen − excess; battery charging `#4FC3F7`; curtailed `#E0603F`; dashed limit line at `grid_limit_wh_per_step`; max 937,500; legend `to grid`, `battery charging`, `curtailed`, `┄ grid limit`); **Energy distribution from storage · MW** (streetlights `#C9921C`, EnergyPass packs `#6A9BEA`, grid export incl. support `#4CC38A`, unmet hatched; max `max(160000, pool.power_w / 4)`); **Pool state of charge** (line `#3FD0C9`, max 100); **Energy price index · modelled, not market data** (line `#F4F8FA`, max 200). Each shows the current value at the right.
3. No hover behaviour.

## Tests first

- `ChartPath#area` on three known rows returns the expected path string (write the expectation by hand from the formulas).
- Renders four `<svg>` with role `img`, the limit line path `M0 40.0H404` for height 64, and the four legends.
- With an empty history it renders without error.

## Scoped command

```sh
bin/rails test test/components/charts_component_test.rb test/services/energy_x/chart_path_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T118-24-hour-charts-chartscom` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
