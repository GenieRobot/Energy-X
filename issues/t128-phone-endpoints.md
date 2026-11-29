# T128 · Phone endpoints: payment and order

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 5 | sonnet | 30 min | [T105](t105-funding-project-contributions-crowd.md), [T106](t106-packs-offers-orders-crowd-reservations.md), [T108](t108-read-model-the-snapshot.md), [T112](t112-bank-of-cyprus-adapter-sandbox-payment.md), [T114](t114-jinius-adapter-from-the-technical-guide.md), [T125](t125-phone-shell-and-motion.md), [T126](t126-phone-screens.md) | FR-05, FR-06 |

## Owned paths

- `app/controllers/phone/payments_controller.rb`
- `app/controllers/phone/orders_controller.rb`
- `app/views/phone/payments/create.turbo_stream.erb`
- `app/views/phone/orders/create.turbo_stream.erb`
- `test/controllers/phone/payments_controller_test.rb`
- `test/controllers/phone/orders_controller_test.rb`

## Read first

- [phone contract](../specs/002-phone-overlay/contracts/phone-api.md) — implement it exactly, including the six acceptance vectors
- [service contracts](../specs/001-energy-x/contracts/services.md)

## Build

1. `Phone::PaymentsController#create` and `Phone::OrdersController#create` as specified. The provider call happens outside any database transaction. A stored operation with a linked contribution or order is not processed twice.
2. Responses replace the phone result or offers (with a fresh `event_key`), the phone log, the page panel and the status line.

## Tests first

- The six acceptance vectors of the phone contract, with the adapters replaced by recorders (`Providers::Boc.stub(:pay, …)` from Minitest).
- The response of a completed payment contains `LIVE SANDBOX` when the recorded Result has mode `live` and `SIMULATED` when `simulated`.

## Scoped command

```sh
bin/rails test test/controllers/phone/payments_controller_test.rb test/controllers/phone/orders_controller_test.rb
```

## Acceptance

- [ ] Green without network

## Workflow

- Branch `feature/T128-phone-endpoints-payment` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
