# T116 · Top bar: HudComponent and logo

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 20 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/hud_component.rb`
- `app/components/hud_component.html.erb`
- `test/components/hud_component_test.rb`
- `app/assets/images/energy-x-logo.svg`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 66–94
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `run`, `now`, `today`, `pool`, `projects`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. Add `app/assets/images/energy-x-logo.svg` from `docs/reference/energy-x-logo.svg` with fill `#F4F8FA` (owned by this issue).
2. Root `<div id="hud" style="display:contents" data-step-index data-minute data-units>` containing: the logo (140 × 30) with `<live> live · <funding> funding` under it; five tiles `SOLAR NOW` (`mw(now.gen_wh)` MW), `STORED TODAY` (`mwh(today.charge_in_wh)`, colour `#4FC3F7`), `CURTAILED TODAY`, `DEMAND SERVED` (`mw` of lights + packs + export + support), `PRICE INDEX` (`now.price_eur_mwh`, unit `modelled`); a spacer; the `SIMULATION` badge; clock `run.clock` with `Day <day+1> · <phase>`.
3. The play and speed buttons are not part of this component (T127 renders them after it).

## Tests first

- Renders `id="hud"`, `data-step-index` and `data-minute` from the fixture.
- Shows the five tile labels and the fixture's values formatted by the helpers.
- Contains the logo with `aria-label="Energy X"`.

## Scoped command

```sh
bin/rails test test/components/hud_component_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T116-top-bar-hudcomponent-and` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
