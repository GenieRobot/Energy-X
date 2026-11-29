# T126 · Phone screens: home, BoC-style, Jinius-style

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-10 |

## Owned paths

- `app/components/phone/home_screen_component.rb`
- `app/components/phone/home_screen_component.html.erb`
- `app/components/phone/boc_screen_component.rb`
- `app/components/phone/boc_screen_component.html.erb`
- `app/components/phone/jinius_screen_component.rb`
- `app/components/phone/jinius_screen_component.html.erb`
- `app/components/phone/log_component.rb`
- `app/components/phone/log_component.html.erb`
- `test/components/phone/screens_test.rb`

## Read first

- [phone spec](../specs/002-phone-overlay/spec.md)
- [phone contract](../specs/002-phone-overlay/contracts/phone-api.md) (forms, texts per status)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 467–536 (the three screens)
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `project`, `eleni`, `api`)

## Build

1. `Phone::HomeScreenComponent`: `Ελένη’s phone`, two icon buttons (`BoC` / `Invest · mock`, `Jinius` / `Market · mock`) with `data-action="phone#app"`, and the footer sentence about API requests. Shown when `#phone[data-phone-app=home]`.
2. `Phone::BocScreenComponent(snapshot:, event_key:)`: header, `Mock app · requests go to the Bank of Cyprus API · Ελένη (demo)`, mode badge from `api.boc` (omitted when nil), `<div id="phone-boc-progress">` (project name, code, bar, percent, raised of goal), a form to `/phone/boc/payments` with three radio amounts styled as chips (250 checked), the hidden `event_key`, and the submit `Invest` whose label follows the checked amount (`data-turbo-submits-with="Sending…"`); `<div id="phone-boc-result">` with the result card per the contract.
3. `Phone::JiniusScreenComponent(snapshot:, event_keys:)`: header, `Mock app · requests go to the Jinius API · Energy X EnergyPass`, mode badge, `<div id="phone-jinius-offers">` with one card per offer (name, description, `€0 now · market price for what you use · unused part refundable`, tag `Reserved · <lot>` when ordered, a `button_to "/phone/jinius/orders"` `Reserve` / `Reserve again` with its own `event_key`), and `Your reserved energy <kwh> kWh`.
4. `Phone::LogComponent(line1:, line2:, ok:)`: the two-line strip content, red `#FFB59E` when not ok.

## Tests first

- Home: both icon buttons have accessible names.
- BoC: three radios, 250 checked, hidden `event_key`, form action `/phone/boc/payments`; with the fixture the result card reads `Confirmed · €250 · DEMO-PAY-0001`; with `api.boc` nil there is no badge and no card.
- Jinius: three forms to `/phone/jinius/orders` with distinct `event_key` values; `Your reserved energy` shows the fixture's kWh.
- Log: red when `ok: false`.

## Scoped command

```sh
bin/rails test test/components/phone/screens_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T126-phone-screens-home-boc-s` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
