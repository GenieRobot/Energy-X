# T115 · Nokia IOC adapter: one live reading

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P1 | 3 | sonnet | 25 min | [T111](t111-provider-base-result-operation-record-http-simul.md) | FR-06 |

**External gate:** Live check needs Nokia IOC credentials. Without it, deliver everything the unit tests cover and say so in the hand-back.

## Owned paths

- `app/services/energy_x/providers/nokia.rb`
- `test/services/energy_x/providers/nokia_test.rb`
- `test/fixtures/files/energy_x/nokia/`
- `docs/validation/nokia-live.md`

## Read first

- [Nokia document](../docs/integrations/nokia.md)

## Build

1. `Providers::Nokia.latest` → Result with `detail` `<key> <value> · observed <HH:MM> UTC` and `response` `{value:, unit:, observed_at:, stale:}`. Simulated mode returns the synthetic reading of the evidence page (`traffic_count 12`).
2. Live mode: login, then `GET /getLatestTelemetry` for the configured entity and key; a reading older than 15 minutes sets `stale: true`. Accept only numeric values.
3. The reading is fetched at most once per 60 s (store through `Providers::Operation.run` with an `event_key` of the current minute).
4. `docs/validation/nokia-live.md`: confirmed login route, header and timestamp scale; one normalized reading.

## Tests first

- Simulated: completed, mode `simulated`.
- Live with a scripted connection: login then telemetry; value parsed; an old timestamp gives `stale: true`; a non-numeric value gives status `failed`.
- Two calls in the same minute make one request pair.

## Scoped command

```sh
bin/rails test test/services/energy_x/providers/nokia_test.rb
```

## Acceptance

- [ ] Green without network

## Workflow

- Branch `feature/T115-nokia-ioc-adapter-one-li` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
