# Phone contract · forms, streams and provider calls

## Forms

| Form | Fields | Route |
|---|---|---|
| Amount buttons (BoC-style app) | `amount_eur` ∈ {50, 250, 1000} (the tapped submit button's value; tapping submits at once), `event_key` | POST `/phone/boc/payments` |
| Reserve (Jinius-style app), one per offer | `offer_id` ∈ `pkg-home-150kwh`, `pkg-home-300kwh`, `pkg-biz-1mwh`, `event_key` | POST `/phone/jinius/orders` |

`event_key`: `SecureRandom.hex(8)`, 16 characters, rendered into the form and renewed in every response. The demo citizen is fixed: `Ελένη Γεωργίου`, shown as `Ελένη (you)` in feeds.

## Payment (`Phone::PaymentsController#create`, T128)

1. Validate `amount_eur`; find the focus project. No project → log `Declined · no open project`. Every tap is a separate payment (new `event_key` per response) for the full tapped amount, also when the project is funded/live or the remaining amount is smaller: the bank is always called and a `completed` result adds the full amount to Ελένη's tokens. There is no "goal reached" decline.
2. `Providers::Operation.run(provider: "boc", action: "payment", event_key:, amount_cents:) { Providers::Boc.pay(amount_cents:, end_to_end_id: event_key, details: "Energy X #{project.code}") }` — outside any transaction.
3. If the operation's status is `completed`: `Funding.contribute!(project:, who: "Ελένη (you)", kind: "you", amount_cents:, provider_operation:)` when the amount fits under the goal, otherwise `Funding.take_over!(project:, who:, amount_cents:, provider_operation:)`: in one transaction it reduces crowd contributions (largest first, zero rows deleted) by the part that does not fit, writes Ελένη's full contribution, keeps `raised_cents` at the goal, adds the tokens, writes the audit record and ledger event `… · allocation taken over from the crowd`, and (project already live) adds a pending `mint:<contribution id>` chain row. The project stays `live`. Both set `seeded`. Any other status: no contribution.
4. Respond with streams.

| Status | Phone result card | Phone log (line 1 · line 2) |
|---|---|---|
| `completed` | `Reserved · €250 · <reference>` / `Held in custody at Bank of Cyprus until the project is funded` | `POST Bank of Cyprus API · /v1/payments → 201 Created` · `payment <reference> · held in custody` |
| `pending`, `unknown` | warning card `Not completed · <status>` with `HTTP <status> · <reference> · <mode badge>` | `Bank of Cyprus API · pending — check before retrying` · `<reference or event_key>` (red) |
| `refused`, `failed` | same warning card | `Bank of Cyprus API · <http status> <error>` · `No payment made · nothing changed` (red) |

Page line (`project-page`, "BANK OF CYPRUS API · LAST RESPONSE", with mode badge): `201 Created · payment <reference> · €250.00 · held in custody until funded`, and after the project is live `… · confirmed · 250 tokens minted`.

## Order (`Phone::OrdersController#create`, T128)

1. Validate `offer_id`.
2. `Providers::Operation.run(provider: "jinius", action: "order", event_key:) { Providers::Jinius.order(offer:, customer: "Ελένη Γεωργίου", reference: event_key) }`.
3. If `completed`: `Packs.order!(run:, offer_id:, provider_operation:)` — adds the pack's Wh to Ελένη's entitlement and to the reserved total, creates lot `lot-<6 digits>`, writes an audit record and a ledger event, and switches the pack crowd on.
4. Respond with streams.

| Status | Offer card | Phone log |
|---|---|---|
| `completed` | tag `Reserved · <lot>` (newest lot of that offer, for every offer Ελένη reserved, from `packs.mine`), button `Reserve again`; reserving again adds another reservation | `POST Jinius API · order → 201` · `<reference> · <lot> · shown in the Energy X app` |
| other | unchanged | `Jinius API · <status>` · `Nothing reserved` (red) |

Page box (`pool`, "JINIUS API · LAST RESPONSE", with mode badge): `201 · <reference> · Home evening 150 kWh · <lot>` and `EnergyPass reserved · <customers> customers · <MWh> MWh a month`.

## Idempotency

`provider_operations` is unique on (`provider`, `event_key`). A repeated key returns the stored operation; the provider is not called again, and no second contribution or order is created (the controllers check `provider_operation_id`).

## Acceptance vectors (request tests, adapters replaced by recorders)

1. Payment €250, project funding and unseeded → one operation `completed`, one contribution of 25,000 cents, project `seeded`, streams target `phone-boc-result`, `phone-log`, `project-page`, `status-line`.
2. Same `event_key` again → still one operation and one contribution; the adapter recorder saw one call.
3. Payment when the project is `live` → one operation, Ελένη's tokens rise by the full amount, `raised_cents` unchanged at the goal, crowd contributions shrink by the same total, normal success card and log.
3a. Several payments on a funding project accumulate in Ελένη's tokens; a payment above the remaining amount is taken in full, the excess taken over from the crowd. A non-completed provider result writes nothing and leaves the form usable.
4. Adapter returns `unknown` → no contribution, log shows pending text.
5. Order `pkg-home-150kwh` → one pack order of 150,000 Wh, `runs.state` entitlement 150,000, `pack_seeded` true.
6. Order with an unknown offer → 422, no operation.
