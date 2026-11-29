# T120 · Slide 2: WasteSlideComponent

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 3 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md), [T118](t118-24-hour-charts-chartscomponent-and-chartpath.md) | FR-09 |

## Owned paths

- `app/components/waste_slide_component.rb`
- `app/components/waste_slide_component.html.erb`
- `app/components/waste_bars_component.rb`
- `app/components/waste_bars_component.html.erb`
- `test/components/waste_slide_component_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 191–235 and `wasteBars`, `wasteChart`, `wasteNow` in `renderVals`
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `history`, `curtailed_24h_wh`, `grid_limit_wh_per_step`, `now`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. `WasteBarsComponent` (static, left box): five bars 3.3, 13.4, 29, 47, 65% labelled 2022, 2023, 2024, 2025, Jan–May 2026; heights `round(p / 65 × 160)` px; the last bar `#FF8A6B`; headline and source lines as in the prototype.
2. `WasteSlideComponent` (live, right box, root `<div id="waste-live">`): title `Curtailment right now`, sub-line `one 3.6 MW solar park · grid takes at most 1.44 MW · simulated`, the solar chart 572 × 90 (viewBox `0 0 404 90`, `preserveAspectRatio="none"`) built with `EnergyX::ChartPath` (same three bands and limit line as T118), its legend, and four numbers for the last 24 h: curtailed MWh; lost market value `€ round(MWh × 183)`; extra CO₂ permits `€ round(MWh × 49)`; extra CO₂ `MWh × 0.65` t with one decimal. Compute with integers: cents = `wh × 183 / 10000`.
3. Both boxes sit at top 150.

## Tests first

- Bars: five values and labels.
- Live box with the fixture: the four numbers computed from `curtailed_24h_wh`; for 12,455,010 Wh they read `12.46`, `€2,279`, `€610`, `8.1 t`.
- The limit path is present.

## Scoped command

```sh
bin/rails test test/components/waste_slide_component_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T120-slide-2-wasteslidecompon` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
