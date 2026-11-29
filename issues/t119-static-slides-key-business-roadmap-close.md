# T119 · Static slides: key, business, roadmap, close

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/key_slide_component.rb`
- `app/components/key_slide_component.html.erb`
- `app/components/business_slide_component.rb`
- `app/components/business_slide_component.html.erb`
- `app/components/roadmap_slide_component.rb`
- `app/components/roadmap_slide_component.html.erb`
- `app/components/close_slide_component.rb`
- `app/components/close_slide_component.html.erb`
- `test/components/static_slides_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 180–190 (key), 390–435 (business), 436–448 (roadmap), 449–458 (close), and the `market:` and `road:` lists in `renderVals`
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: none)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. Four components without arguments, each one root element with the prototype's position and copy. Business: the money-flow graphic and the four numbers (`306 GWh`, `+20.9%`, `7.6%` investor IRR per container, `€20k` a year for Energy X). Roadmap: seven milestones, no animation. Texts are literal in the templates.
2. No `opacity` or `pointer-events` inline; the page wraps each in its slide section.

## Tests first

- Key: headline `No roof?` and the three tiles INCLUSION, EFFICIENCY, CLIMATE.
- Business: `How the money flows`, `€1M`, `€98k`, `€200k revenue`, `7.6%`; the word `grant` does not appear.
- Roadmap: seven items ending with `World domination (joke)`.
- Close: `Energy X is the key to` and `I still don’t own a roof`.

## Scoped command

```sh
bin/rails test test/components/static_slides_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T119-static-slides-key-busine` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
