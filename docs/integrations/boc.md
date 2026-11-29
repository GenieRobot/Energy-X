# Bank of Cyprus PSD2 sandbox · the first investment

## How the demo uses it

When Ελένη taps **Invest** on the phone, the server makes one sandbox payment:

| Field | Value |
|---|---|
| Debtor | `BOC_DEBTOR_ACCOUNT` (the demo citizen's sandbox account) |
| Creditor | `BOC_CREDITOR_ACCOUNT` (the Energy X demo custody account) |
| Amount | The chosen amount in EUR (50, 250 or 1000) |
| `endToEndId` | The `event_key` of the request (shortened to what the sandbox accepts) |
| `paymentDetails` | `Energy X EX-01-B` |

Sequence per payment (`EnergyX::Providers::Boc.pay`, T112): token (step 1 below) → sign (step 5) → create (step 6) → authorize (step 7) → status (step 7). The result maps to: `CPLT` → `completed`; `PNDG` after authorize → `pending`; a 4xx refusal → `refused`; timeout after create → `unknown`. Amount, currency and payment id must match before the result counts as `completed`. The route shown on the phone and the page is `POST /v1/payments`.

The one-time setup (`bin/rails energy_x:boc:connect`, T113) does steps 1–3: creates the subscription with a payment limit of at least €1,000, prints the consent URL, waits for the code, exchanges it, activates the subscription and writes `BOC_SUBSCRIPTION_ID` to `.env.local`. It needs a person and a browser, once, before the pitch.

Open points for T112/T113 to settle against the sandbox and record in `docs/validation/boc-sandbox.md`: whether payment calls take the client-credentials token or the user token; the exact header set; the payment limit the sandbox grants; the value of `authCode` in the sandbox.

---

The following is the evidence page from v0.5, unchanged.

# Bank of Cyprus PSD2 · single sandbox payment

**Evidence:** official 29-request Postman collection and V3 guide. [Collection](https://drive.google.com/file/d/1b-5WpcgvoAhzagQNY88kmV2yunUG2i9E/view) · [Environment](https://drive.google.com/file/d/1SATRAqqmK6R6tvT-Ta4m1dPfbKnp90n6/view) · [Guide](https://goo.gl/hSci2A) · [Portal](https://developer.bankofcyprus.com/)

### Several prepared payments

The live flow needs one bank approval per payment, so payments are prepared ahead of the pitch and each Invest tap executes one of them.

| Command | What it does |
|---|---|
| `energy_x:boc:prepare[euros]` | Initiates a payment, appends it to the prepared list and prints its consent URL and payment id |
| `energy_x:boc:confirm[code or redirect URL, payment id]` | Exchanges the code, marks that entry approved; the id may be omitted when exactly one entry is initiated |
| `energy_x:boc:status` | Lists id, amount, state, expiry and whether each entry is usable now |
| `energy_x:boc:clear` / `clear[all]` | Drops expired approved entries / everything |

The list is a JSON file (default `tmp/boc_prepared.json`, mode 600, atomic writes; `BOC_PREPARED_PATH` moves it, for example onto a volume). `Boc.pay` picks the oldest approved, unexpired entry with exactly the requested amount, removes it under a file lock before sending, then executes it once. With no match it initiates a new payment, returns `pending` and does not store it.

## Flow and contract

Sandbox PSD2 root from the guide is `https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/psd2`. Hard-allowlist that HTTPS host and validated prefix; redirects are rejected except for the explicitly user-driven consent. The collection includes PROD in its filename. Confirm the portal-approved environment with test app before any request.

1. POST form `/oauth2/token`, grant_type=client_credentials, scope=TPPOAuth2Security with configured client ID/secret.
2. POST `/v1/subscriptions` with bearer, registered client query credentials and account/payment permissions. Example shape `{"accounts":{"transactionHistory":true,"balance":true,"details":true,"checkFundsAvailability":false},"payments":{"limit":1,"currency":"EUR","amount":5}}`. Limits are sample settings and require portal validation.
3. GET `/oauth2/authorize` in browser (guide), response_type=code, redirect_uri, scope=UserOAuth2Security, client_id and subscriptionid. Use a registered callback and one-time local consent session, correlate state where provider supports it. Exchange code with form POST `/oauth2/token` using grant_type=authorization_code, scope=UserOAuth2Security, code and registered redirect URI where required. PATCH `/v1/subscriptions/{subscriptionId}` with activated account selections, status ACTV and agreed permissions. Collection also lists GET `/v1/subscriptions/accounts/{subscriptionId}` and GET `/v1/subscriptions/{subscriptionId}`.
4. GET `/v1/accounts`, GET `/v1/accounts/{accNumber}/balance`, GET `/v1/accounts/{accNumber}/statement` (guide/collection show startDate/endDate as DD/MM/YYYY and maxCount). Use consented account, bearer and subscription ID.
5. POST JSON to `/df-boc-org-sb/sb/jwssignverifyapi/sign` on the same host, using explicit provider-app signing headers documented in the collection (x-ibm-client-id, tppId, env). Typical input keys are debtor, creditor, transactionAmount, endToEndId, paymentDetails, terminalId, branch, executionDate, valueDate. Example with fictional IDs follows.
6. POST `/v1/payments` with signing output shape `{"payload":"<signed-payload>","signatures":[{"protected":"<protected>","signature":"<signature>"}]}`. Retain the payment ID, normalized amount, transaction time and reference. Guide describes PNDG after create.
7. POST `/v1/payments/{PmtId}/authorize` with `{"transactionTime":"<returned-time>","authCode":"<operator-code>"}`. Then GET `/v1/payments/{PmtId}/status`. The guide treats CPLT as completed. There is no additional execute call in this path. Capture unknown statuses as unknown evidence. Confirm amount, currency and payment ID before ledger settlement.

```json
{"debtor":{"bankId":"","accountId":"DEMO-DEBTOR"},"creditor":{"bankId":"","accountId":"DEMO-CREDITOR"},"transactionAmount":{"amount":3.55,"currency":"EUR","currencyRate":""},"endToEndId":"DEMO-355","paymentDetails":"Energy X sandbox demo","terminalId":"","branch":"","executionDate":"","valueDate":""}
```

Common account/payment request headers in collection include Authorization, subscriptionId, originUserId, tppId, journeyId and timeStamp. Injection happens at transport boundary. Use registered query credentials only for those requests documented with them. Suppress URL queries and bodies in logs. Remain conservative about required header casing/metadata and SCA until portal-confirmed. Document mismatch between guide and collection examples rather than combining assumptions.

Redacted status subset `{"paymentId":"DEMO-PAY","status":{"code":"CPLT"},"transactionAmount":{"amount":3.55,"currency":"EUR"},"endToEndId":"DEMO-355"}`. Convert decimal string representation exactly to 355 cents. Empty/malformed payload or wrong matching fields stays disputed. Use bounded GET retries (two with backoff), separate connect/read timeouts, no automatic retries on create/authorize. Timeout after submission uses correlation lookup/manual reconciliation; no duplicate create. Documented rows outside this single-payment demo appear in the static inventory. Sandbox proves only the tested operations.
