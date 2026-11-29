# T127 · Demo page, run endpoints and clock

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 5 | opus | 40 min | [T103](t103-run-advance-seed-and-blackout.md), [T108](t108-read-model-the-snapshot.md), [T116](t116-top-bar-hudcomponent-and-logo.md), [T117](t117-pool-column-poolcomponent.md), [T118](t118-24-hour-charts-chartscomponent-and-chartpath.md), [T119](t119-static-slides-key-business-roadmap-close.md), [T120](t120-slide-2-wasteslidecomponent.md), [T121](t121-slide-3-projectpagecomponent.md), [T122](t122-slide-5-ledgerslidecomponent.md), [T123](t123-slides-6-and-7-city-and-grid.md), [T124](t124-deck-slides-bottom-bar-cues-free-play.md), [T125](t125-phone-shell-and-motion.md), [T126](t126-phone-screens.md) | FR-01, FR-09 |

## Owned paths

- `app/controllers/demo_controller.rb`
- `app/controllers/runs_controller.rb`
- `app/views/demo/show.html.erb`
- `app/views/runs/_streams.turbo_stream.erb`
- `app/helpers/live_panels_helper.rb`
- `app/javascript/controllers/clock_controller.js`
- `test/controllers/runs_controller_test.rb`
- `test/controllers/demo_controller_test.rb`
- `test/system/clock_test.rb`

## Read first

- [web contract](../specs/001-energy-x/contracts/web.md) (all of it)
- [service contracts](../specs/001-energy-x/contracts/services.md) (order inside one advance request, notifications)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 44–65 (background, dark overlays, spark) and 617–629 (the timer loop)

## Build

1. `DemoController#show`: `Funding`-independent; builds the snapshot and renders the page structure of the web contract: `#twin` with the three images from `app/assets/images/twin/` (a solid `#4E6B7E` background when a file is missing), night overlay, fault overlay and spark, the top bar (`HudComponent` plus static play/pause and 1× 4× 16× buttons), one `<section data-slide>` per slide with its components (slide 2: bars + live box; slide 3: project page; slide 4: pool, charts, night caption; slide 5: ledger; 6: city; 7: grid; 8–10 and 1: static), the phone with its three screens and fresh `event_key`s, the bottom bar (`StatusLineComponent` + `DeckComponent`). The stage scales to the window with one transform.
2. `LivePanelsHelper#live_panel_streams(snapshot)`: the turbo streams for every id marked "in advance streams" in the web contract, with morph when available.
3. `RunsController`: `advance` (calls `Advance.call`; on `:stale` responds 409 with the streams; after commit publishes `energy_x.beat_committed`); `reset` (`Seed.call`); `blackout` (`Blackout.trigger!`); `finish_funding` (`Funding.ensure_demo_project!` then `Funding.finish!`). All respond with the streams. Opening slide 3 needs the project: `advance` calls `Funding.ensure_demo_project!` when the request carries `slide=3` or higher.
4. `clock_controller.js`: every 450 ms while playing, POST `advance` with `steps`, `expected_index` and the current slide, apply the stream response with `Turbo.renderStreamMessage`, then copy `data-step-index`, `data-minute`, `data-units` from `#hud` and the blackout phase from `#grid` onto `#demo`. One request in flight at a time. `steps` = 12 while outside the slide window received by `clock:window`, else the chosen speed. Play/pause and speed buttons set `data-clock-speed` on `#demo` for CSS.

## Tests first

- Request: `advance` with the right index returns 200, content type turbo-stream, and targets `hud`, `pool`, `charts`, `waste-live`, `project-page`, `ledger`, `city`, `grid`, `status-line`, `phone-boc-progress`; the run moved by `steps`.
- Request: a stale index returns 409 and the run did not move. `steps=99` is clamped to 16. `slide=3` creates the demo project once.
- Request: `reset` returns the run to step 192; `blackout` sets the phase; `finish_funding` makes the project live.
- Request: `GET /` is 200 and contains one section for each of the ten slide ids, `#phone`, `#hud`, the ten dots.
- System: opening `/`, the clock text changes within 2 s; pause stops it; 16× moves faster than 1×.

## Scoped command

```sh
bin/rails test test/controllers/runs_controller_test.rb test/controllers/demo_controller_test.rb && bin/rails test:system test/system/clock_test.rb
```

## Acceptance

- [ ] Green
- [ ] The page runs end to end with all providers simulated

## Workflow

- Branch `feature/T127-demo-page-run-endpoints` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
