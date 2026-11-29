# T111 · Provider base: result, operation record, HTTP, simulated mode

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | sonnet | 20 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-05, FR-06 |

## Owned paths

- `app/services/energy_x/providers/result.rb`
- `app/services/energy_x/providers/operation.rb`
- `app/services/energy_x/providers/http.rb`
- `app/services/energy_x/providers/simulated.rb`
- `test/services/energy_x/providers/operation_test.rb`
- `test/services/energy_x/providers/http_test.rb`

## Read first

- [integrations](../docs/integrations/README.md) (common rules)
- [service contracts](../specs/001-energy-x/contracts/services.md)
- [data model](../specs/001-energy-x/data-model.md)

## Build

1. `Providers::Result`: the struct of the service contract, with `completed?`.
2. `Providers::Operation.run(provider:, action:, event_key:, amount_cents: nil) { … }`: return the stored row for an existing (`provider`, `event_key`) without yielding; otherwise yield, time the block, persist the row from the Result (redacted response), return it. A raised transport error becomes a row with status `failed` (before any send) or `unknown` (after a send was attempted; the adapter signals this with `Providers::Http::SentError`).
3. `Providers::Http`: `Net::HTTP` wrapper with host allowlist per instance, no redirect following, timeouts 3 s and 8 s, JSON and form bodies, injectable connection factory for tests. It never logs URLs with queries, headers or bodies.
4. `Providers::Simulated.result(provider:, route:, amount_cents: nil, detail: nil)`: status `completed`, `http_status` 201, `mode` `simulated`, reference `sim-<pay|ord|tel>-%06d` from the count of that provider's operations.

## Tests first

- Same key twice: the block runs once and one row exists.
- A block raising `SentError` stores `unknown`; another error stores `failed`.
- A host outside the allowlist raises before any connection. A 302 is returned as is.
- Stored `response` drops keys matching `/token|secret|authorization|account|iban/i`.

## Scoped command

```sh
bin/rails test test/services/energy_x/providers/operation_test.rb test/services/energy_x/providers/http_test.rb
```

## Acceptance

- [ ] Green without network

## Workflow

- Branch `feature/T111-provider-base-result-ope` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
