# T133 · Mount the 3D island view

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P1 | 8 | sonnet | 30 min | [T127](t127-demo-page-run-endpoints-and-clock.md) | US1 |

**External gate:** Blocked until the 3D scene is delivered. Without it, deliver everything the unit tests cover and say so in the hand-back.

## Owned paths

- `app/javascript/controllers/twin_controller.js`
- `vendor/javascript/twin/`
- `test/system/twin_test.rb`

## Read first

- [web contract](../specs/001-energy-x/contracts/web.md) (`#twin`, `twin:cue`)
- [pitch script](../docs/pitch/script.md) (camera per slide)

## Build

1. When the 3D scene is delivered as an ES module with `mount(element)` and `cue({slide, camera, timeOfDay})`: pin it in the importmap under `vendor/javascript/twin/`, mount it into `#twin`, forward `twin:cue` events and the minute of day from `#hud`. If WebGL is unavailable or the module fails to load, leave the images in place.

## Tests first

- System: with a stand-in module exposing `mount` and `cue`, a slide change calls `cue` with the slide id; a module that throws on `mount` leaves the images visible.

## Scoped command

```sh
bin/rails test:system test/system/twin_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T133-mount-the-3d-island-view` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
