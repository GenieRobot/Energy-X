# T124 · Deck: slides, bottom bar, cues, free play

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | sonnet | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/deck_component.rb`
- `app/components/deck_component.html.erb`
- `app/components/status_line_component.rb`
- `app/components/status_line_component.html.erb`
- `app/components/night_caption_component.rb`
- `app/components/night_caption_component.html.erb`
- `app/javascript/controllers/deck_controller.js`
- `test/components/deck_component_test.rb`
- `test/system/deck_test.rb`

## Read first

- [web contract](../specs/001-energy-x/contracts/web.md) (page structure, slide cues, data attributes)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 549–578 (bottom bar), 313–317 (night caption), `cues()` 583–596, `go()` 814–825, `openPanel()` 826–835
- [pitch script](../docs/pitch/script.md) for camera cues

## Build

1. `DeckComponent`: the bottom bar content after the status line: `‹`, label `<n> / 10 · <title>`, ten dot buttons, `›`, `Reset` (`button_to "/run/reset"`), and the free-play switcher (USER: Phone, Project page · ADMIN: New project, Pool, Ledger · PITCH: Business, Smart City, Blackout) shown only in free mode. It carries the slide table as a JSON data attribute.
2. `StatusLineComponent`: `<div id="status-line">` with `LEDGER` and `snapshot.last_event`. `NightCaptionComponent`: the slide-4 caption (static text).
3. `deck_controller.js`: values `slide` (1–10), `mode` (`story`, `free`), `panel`. `next`, `prev`, `goto`; past slide 10 enters free mode; `‹` in free mode returns to slide 10. On every change: set the data attributes on `#demo`, dispatch `twin:cue`, dispatch `phone:open` or `phone:close` per the cue table, tell the clock the slide's window (`clock:window` event with `{from, to}` hours or null), and when entering a slide after `fund` while `#project-page[data-project-status=funding]`, submit a POST to `/run/finish_funding`. On slide 4 the caption is hidden while the phone is open (`data-phone-state=open` on `#phone`).
4. Switch the background image by slide: `close` for key, waste, fund; `day` for ledger, biz; `night` for night, city, grid, road, close; in free mode by the hour from `#hud[data-minute]`.

## Tests first

- Component: ten dots with accessible labels `Go to slide n: <title>`, the label `1 / 10 · Solar for everyone`.
- System (with `with_rendered_component_path`, wrapping the component in a `#demo` element with a stand-in `#hud` and `#project-page`): `›` moves 1 → 2 and updates the label and `data-deck-slide-value`; ten `›` then one more enters free mode and shows the switcher; a `twin:cue` event fires with the slide id; `phone:open` fires on slide 3 with `{app: "home", left: 70}` and on slide 4 with `{app: "jinius", left: 590}`.

## Scoped command

```sh
bin/rails test test/components/deck_component_test.rb && bin/rails test:system test/system/deck_test.rb
```

## Acceptance

- [ ] Green
- [ ] No timer in this controller

## Workflow

- Branch `feature/T124-deck-slides-bottom-bar-c` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
