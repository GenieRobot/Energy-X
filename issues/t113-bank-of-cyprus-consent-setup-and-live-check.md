# T113 · Bank of Cyprus consent setup and live check

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 4 | sonnet | 25 min | [T112](t112-bank-of-cyprus-adapter-sandbox-payment.md) | FR-06 |

**External gate:** Needs Bank of Cyprus sandbox credentials and a person at a browser, once. Without it, deliver everything the unit tests cover and say so in the hand-back.

## Owned paths

- `app/services/energy_x/providers/boc_consent.rb`
- `lib/tasks/energy_x_boc.rake`
- `test/services/energy_x/providers/boc_consent_test.rb`
- `docs/validation/boc-sandbox.md`

## Read first

- [Bank of Cyprus document](../docs/integrations/boc.md) steps 1–4
- [research R5, R7](../specs/001-energy-x/research.md)

## Build

1. `BocConsent`: create a subscription (payments limit at least €1,000, currency EUR), build the authorize URL, exchange the code, activate the subscription (PATCH), return the subscription id.
2. `bin/rails energy_x:boc:connect`: runs the steps, prints the consent URL, reads the code (or the full redirect URL) from standard input, writes `BOC_SUBSCRIPTION_ID=` to `.env.local`. Prints no secret.
3. `bin/rails energy_x:boc:verify`: one live payment of €1.00 through `Providers::Operation.run`, prints mode, status, HTTP status, latency and reference.
4. `docs/validation/boc-sandbox.md`: date, environment, which token the payment calls needed, the granted limit, the `authCode` behaviour, the normalized result of the verify run. No secrets.

## Tests first

- With a scripted connection: subscription request carries the limit; the authorize URL carries client id, redirect URI, scope and subscription id; the code exchange and the PATCH are sent in order; the id is returned.

## Scoped command

```sh
bin/rails test test/services/energy_x/providers/boc_consent_test.rb
```

## Acceptance

- [ ] Unit test green
- [ ] A person ran `connect` and `verify` against the sandbox and the evidence page is filled

## Workflow

- Branch `feature/T113-bank-of-cyprus-consent-s` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
