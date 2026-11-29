# T021 · Implement documented Bank of Cyprus transport

**Release group** P0 documentation-backed  
**Depends on** T011  
**Requirement** FR-08

## Owned paths

- `app/services/energy_x/providers/boc.rb`
- `test/fixtures/files/energy_x/boc/`
- `test/services/boc_contract_test.rb`

## Implementation

Implement single payment consent/accounts/sign/create/authorize/status flow per excerpt below using an injected Net::HTTP transport. Explicit TLS host allowlist and redacted logging. Gate actual transport until T026. Keep fixture identity mode distinct and exercise the actual request builders. Unknown outcomes remain persisted; never auto-repeat mutations.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/services/boc_contract_test.rb
```

- [ ] Verify contract fixture achieves CPLT for amount 3.55 EUR and exact ID; malformed amount or unknown status does not settle
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Bank of Cyprus PSD2 · single sandbox payment

**Evidence:** official 29-request Postman collection and V3 guide. [Collection](https://drive.google.com/file/d/1b-5WpcgvoAhzagQNY88kmV2yunUG2i9E/view) · [Environment](https://drive.google.com/file/d/1SATRAqqmK6R6tvT-Ta4m1dPfbKnp90n6/view) · [Guide](https://goo.gl/hSci2A) · [Portal](https://developer.bankofcyprus.com/)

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

