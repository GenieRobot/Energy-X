# T130 · Golden demo: scripted run and walkthrough test

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 6 | opus | 30 min | [T127](t127-demo-page-run-endpoints-and-clock.md), [T128](t128-phone-endpoints.md), [T129](t129-chain-wiring-mint-on-funding-anchor-each-hour.md) | FR-11 |

## Owned paths

- `lib/tasks/energy_x_demo.rake`
- `test/integration/energy_x_demo_test.rb`
- `test/system/demo_walkthrough_test.rb`

## Read first

- [demo runbook](../docs/validation/demo.md) — the nine automated steps and the system test
- [pitch script](../docs/pitch/script.md)

## Build

1. `bin/rails energy_x:demo`: the nine steps of the runbook against the service layer, all providers simulated, chain off; prints one line per step and exits non-zero on the first mismatch.
2. `test/integration/energy_x_demo_test.rb`: the same nine steps as assertions.
3. `test/system/demo_walkthrough_test.rb`: open `/`; slide 1 shows `No roof?`; `›` to slide 2 shows `Curtailment right now`; slide 3: the phone is open, the page shows `Open · waiting for the first investor`; tap `Invest · mock`, submit `Invest €250`; the page shows `Created · payment` and within 10 s `Funded`; slide 4: tap `Reserve` on `Home evening`; the pool shows `EnergyPass reserved`; slide 5 shows three `OK`; slide 7: the button starts a fault and `SUPPLY RESTORED` appears within 15 s; slides 8–10 show `How the money flows`, `Roadmap`, `Energy X is the key to`; one more `›` shows the free-play switcher.

## Tests first

- The integration test and the system test as described; both run with no credentials and no network.

## Scoped command

```sh
bin/rails test test/integration/energy_x_demo_test.rb && bin/rails test:system test/system/demo_walkthrough_test.rb && bin/rails energy_x:demo
```

## Acceptance

- [ ] All three commands succeed on `develop` after merge

## Workflow

- Branch `feature/T130-golden-demo-scripted-run` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
