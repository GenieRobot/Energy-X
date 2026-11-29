# T125 · Phone shell and motion

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | sonnet | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-10 |

## Owned paths

- `app/components/phone_component.rb`
- `app/components/phone_component.html.erb`
- `app/javascript/controllers/phone_controller.js`
- `app/javascript/controllers/phone_motion_controller.js`
- `test/components/phone_component_test.rb`
- `test/system/phone_test.rb`

## Read first

- [phone spec](../specs/002-phone-overlay/spec.md)
- [phone plan](../specs/002-phone-overlay/plan.md)
- [motion contract](../specs/002-phone-overlay/contracts/motion.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 459–548 (structure) and the `.ph*` CSS at 26–41

## Build

1. `PhoneComponent`: root `<div id="phone" class="ph" role="dialog" aria-label="Phone mockup with two mock apps" data-phone-state="hidden" data-phone-app="home">` with the body, 24 depth layers, the face, a screen area that yields its content (the three screens come from T126 through a slot), the two-line log strip `<div id="phone-log">` and the **Home** and **Put away** buttons.
2. `phone_controller.js`: listens for `phone:open` (`{app, left}`) and `phone:close` on `document`; sets state, app and `left`; **Home** sets app `home`; **Put away** and Escape (keydown inside the phone) close; app icon buttons (`data-action="phone#app" data-phone-app-param`) switch the app. Classes `ph-rise`, `ph-drop`, `ph-hidden` follow the state.
3. `phone_motion_controller.js`: exports `PHONE_MOTION` with every value of the motion contract and writes the durations as CSS custom properties on the phone.
4. Initial log text: `No request sent yet` / `Requests go to the Bank of Cyprus and Jinius APIs`.

## Tests first

- Component: role, label, initial state `hidden`, 24 layers, two bottom buttons with text.
- System (component path): dispatching `phone:open` with `{app: "boc", left: 70}` makes the phone `open`, app `boc`, `left: 70px`; Escape closes it; `PHONE_MOTION.rise[0].ms == 280`, `.tilt.ms == 820`, `.drop.ms == 340`; Tab reaches **Home** and **Put away**.

## Scoped command

```sh
bin/rails test test/components/phone_component_test.rb && bin/rails test:system test/system/phone_test.rb
```

## Acceptance

- [ ] Green
- [ ] No timer and no network call in the phone controllers

## Workflow

- Branch `feature/T125-phone-shell-and-motion` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
