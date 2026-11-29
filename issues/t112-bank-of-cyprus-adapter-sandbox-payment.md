# T112 · Bank of Cyprus adapter: sandbox payment

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 3 | opus | 40 min | [T111](t111-provider-base-result-operation-record-http-simul.md) | FR-05, FR-06 |

## Owned paths

- `app/services/energy_x/providers/boc.rb`
- `test/services/energy_x/providers/boc_test.rb`
- `test/fixtures/files/energy_x/boc/`

## Read first

- [Bank of Cyprus document](../docs/integrations/boc.md) — the mapping at the top and the evidence below it
- [operations inventory](../docs/integrations/operations.json)

## Build

1. `Providers::Boc.pay(amount_cents:, end_to_end_id:, details:)` → Result. Simulated mode (default): `Providers::Simulated.result(provider: "boc", route: "POST /v1/payments", amount_cents:)`.
2. Live mode: token → sign → create → authorize → status, exactly as the document's steps 1 and 5–7, with debtor, creditor, subscription and auth code from `EnergyX::Config`. Amount as a decimal with two places built from integer cents. No retry on create or authorize; status GET retried at most twice.
3. Map the outcome as in the document. `completed` requires a matching payment id, amount and currency in the status response. Anything after the create was sent and not confirmed is `unknown` via `SentError`.
4. Result `route` is always `POST /v1/payments`; `reference` is the provider's payment id; `response` holds status code and payment id only.
5. Fixtures are fictional and follow the field names of the evidence page.

## Tests first

- Simulated mode returns a completed Result with mode `simulated` and makes no connection.
- Live mode with a scripted connection: five requests in order to the right paths; the sign request body carries debtor, creditor, amount `250.00`, `endToEndId`; the Result is `completed` with the fixture's payment id.
- Status `PNDG` → `pending`. Create answering 400 → `refused` with the status code. Timeout on authorize → `unknown`. Amount mismatch in the status → `unknown`.
- No secret, token or account number appears in the Result or in captured log output.

## Scoped command

```sh
bin/rails test test/services/energy_x/providers/boc_test.rb
```

## Acceptance

- [ ] Green without network
- [ ] Open points listed in the document are answered in the hand-back or passed to T113

## Workflow

- Branch `feature/T112-bank-of-cyprus-adapter-s` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
