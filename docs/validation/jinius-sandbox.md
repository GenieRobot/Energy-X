# Jinius integration environment · live evidence

Status: **PARTLY CONFIRMED LIVE.** Token, reads, directory lookup and the adapter's live path up to the create were run on 2026-11-29 against `https://api.integration.platform.cy` with our own client. A successful invoice create is **not yet confirmed**: it needs our own legal entity's identifiers (portal only) and an agreed recipient entity. No secrets, tokens or client ids are recorded here.

## Direct calls (2026-11-29, ~12:20 UTC)

| Call | HTTP | Result |
|---|---|---|
| `POST /oauth/token` (client_credentials) | 200 | Bearer, `exp - iat` = 300 s; claims `iss` `…/auth/realms/platform-integration`, `scope` "profile email", a `legalEntity` id; no VAT/TIN/registration claim |
| `GET /v3/invoices/receivable?page=1&pageSize=5` | 200 | `{"documents":[],"pageResponse":{"currentPage":1,"totalPages":1,"totalItems":0}}` |
| `GET /v3/legalEntities?VatNumber=10346191X&CompanyRegistrationNumber=HE346191` | 200 | one entity, `DUMMY` (another team's test entity, identifiers from their public fixtures) |
| `GET /v3/legalEntities/{our legalEntity claim}`, `/v3/legalEntities/me`, `/current`, `/v3/me`, `/v3/businessUnits`, `/v3/settings` | 403 | empty body: our own identifiers cannot be read through the API |
| `POST /v3/invoices`, full body, placeholder issuer `00000000X`/`00000000X`, recipient DUMMY | 404 | `{"StatusCode":"NotFound","Detail":"Could not find a legal entity with the provided taxation fields"}`; nothing created |

## Adapter runs (`bin/rails runner`, `ENERGY_X_DB_SLUG=jlive`, `ENERGY_X_JINIUS_MODE=live`, through `Providers::Operation.run`)

| When (UTC) | Configuration | Stored operation |
|---|---|---|
| 2026-11-29 12:28:45 | real credentials, no issuer/recipient identifiers | `failed`, no request sent, error names the six `JINIUS_ISSUER_*` / `JINIUS_RECIPIENT_*` variables |
| 2026-11-29 12:28:54 | real credentials, placeholder issuer, DUMMY recipient | `POST /oauth/token` 200, `POST /v3/invoices` **404** → `refused`, http_status 404, error `Jinius invoice refused: HTTP 404 NotFound`, no reference, nothing reserved |

`bin/rails energy_x:jinius:status` (12:28 UTC): `GET /v3/invoices/receivable → 200 · 0 document(s)`.

## To finish the confirmation

1. Set two of `JINIUS_ISSUER_VAT_NUMBER`, `JINIUS_ISSUER_TAX_ID_NUMBER`, `JINIUS_ISSUER_COMPANY_REGISTRATION_NUMBER` (our entity, portal company details) and two of the `JINIUS_RECIPIENT_*` identifiers in `.env.local`.
2. Run one reservation in live mode; expect `POST /v3/invoices` 2xx then `GET /v3/invoices/{id}` 200, the operation `completed` with the Jinius id as reference.
3. `bin/rails energy_x:jinius:status` shows the document (id, `EX-<event key>`, status, 0.00 EUR). Record the run here.
4. If Jinius refuses a €0 invoice, the 400 detail says so: record it; the reservation then needs a nominal amount decided by the owner.
