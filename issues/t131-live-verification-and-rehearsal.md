# T131 · Live verification and rehearsal

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 7 | sonnet | 20 min | [T130](t130-golden-demo-scripted-run-and-walkthrough-test.md), [T113](t113-bank-of-cyprus-consent-setup-and-live-check.md) | FR-06 |

**External gate:** Needs a person, the credentials and Anvil. Without it, deliver everything the unit tests cover and say so in the hand-back.

## Owned paths

- `lib/tasks/energy_x_verify.rake`
- `docs/validation/rehearsal.md`
- `test/tasks/energy_x_verify_test.rb`

## Read first

- [demo runbook](../docs/validation/demo.md) — "By hand before the pitch"
- [quickstart](../specs/001-energy-x/quickstart.md)

## Build

1. `bin/rails energy_x:verify`: for each provider whose mode is `live`, run one operation (`Boc.pay` €1.00, `Jinius.order` of the first offer, `Nokia.latest`) through `Providers::Operation.run` and print provider, mode, status, HTTP status, latency, reference; check `Chain.available?` and one `anchor!`. Print a one-line verdict per provider. No secrets in the output.
2. `docs/validation/rehearsal.md`: the table of the runbook's hand checks with result, date and commit SHA, filled in by the person who walked the demo, including the measured duration of the ten slides.

## Tests first

- With every mode simulated and the chain off, the task prints four lines marked `simulated` or `off` and exits 0.

## Scoped command

```sh
bin/rails test test/tasks/energy_x_verify_test.rb
```

## Acceptance

- [ ] Unit test green
- [ ] A person walked the runbook and the rehearsal page is filled

## Workflow

- Branch `feature/T131-live-verification-and-re` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
