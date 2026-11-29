# T123 · Slides 6 and 7: city and grid

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/city_slide_component.rb`
- `app/components/city_slide_component.html.erb`
- `app/components/grid_slide_component.rb`
- `app/components/grid_slide_component.html.erb`
- `test/components/city_grid_components_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 318–345 and `city`, `bo` in `renderVals`
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `city`, `api.nokia`, `blackout`, `pool`, `now`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. `CitySlideComponent`, root `<div id="city">`: `BONUS ·` headline, three live tiles (lights on %, load kW, saved today kWh), three yearly tiles (MWh, € at €183/MWh, t CO₂), a reading line: `api.nokia` nil → `Presence profile is modelled`; else `Nicosia sensor · <detail>` with the mode badge and `stale` when flagged; the modelled-district note.
2. `GridSlideComponent`, root `<div id="grid" data-blackout-phase>`: headline, text, a `button_to "/run/blackout"` labelled by phase (`Simulate grid failure`, `Fault in progress`, `Restoring…`), status and detail by phase exactly as the prototype's `boView`. The full-screen darkening and the spark are driven by CSS from `data-blackout-phase` (rules in this component's template `<style>` are not allowed; add them to the hand-back as a request to T101 if missing).

## Tests first

- City with the fixture: `239` MWh, `€43,769`, `155` t, lights on `77%`.
- Grid: phase `none` shows `GRID NORMAL` and an enabled button posting to `/run/blackout`; `fault` shows `GRID FAULT` and a disabled button; `done` shows `SUPPLY RESTORED` with kWh.

## Scoped command

```sh
bin/rails test test/components/city_grid_components_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T123-slides-6-and-7-city-and` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
