# Bank of Cyprus PSD2 sandbox validation

Date: 29 Nov 2026. Environment: `https://sandbox-apis.bankofcyprus.com/df-boc-org-sb/sb/psd2` and the sandbox signing helper `…/df-boc-org-sb/sb/jwssignverifyapi/sign`, with the portal app and the already active subscription from 28 Nov 2026. No secret, token or account number is recorded here.

Status: token, sign and initiate CONFIRMED LIVE. Execute NOT YET RUN by the adapter (it needs the bank approval in a browser; it was run successfully with `CPLT` by hand on 28 Nov 2026 with the same steps).

## What was verified live on 29 Nov 2026

| Step | Request | Result |
|---|---|---|
| Client token | `POST /oauth2/token`, form `grant_type=client_credentials`, `scope=TPPOAuth2Security`, client id and secret | 200, `access_token`, `expires_in` |
| Sign | `POST …/jwssignverifyapi/sign`, headers `Content-Type`, `tppId` | 200, `payload` and `signatures` |
| Initiate | `POST /v1/payments/initiate`, client token, headers `journeyId`, `timeStamp`, `loginTimeStamp`, `customerDevice`, `customerIp`, `customerSessionId`; body is the sign output | 200, `payment.paymentId` returned (€250.00, `energy_x:boc:prepare` code path) |
| Without `loginTimeStamp` | same | 400 `apic-ia-coe-400` "Mandatory Field loginTimeStamp Missing" |
| Accounts | `GET /v1/accounts` with client token and `subscriptionId` | 200, 6 accounts |
| Subscription | `GET /v1/subscriptions/{id}` | 200 |

## Routes of the kit that do not exist

The kit's create and approve path (`docs/integrations/boc.md` steps 6–7) returned on 29 Nov 2026:

| Request | Result |
|---|---|
| `POST /v1/payments` (with and without `client_id`/`client_secret` query) | 404 `apicoa404` "No resources match requested URI" |
| `POST /v1/payments/{id}/authorize` | 404 "No resources match requested URI" |
| `GET /v1/payments/{id}/status` | route exists (400, code `015` "No Records for payment Id" for an unknown id) |

The adapter therefore uses initiate → bank approval → execute.

## Flow used by the demo

1. Before the pitch, `bin/rails "energy_x:boc:prepare[250]"`: client token → sign → initiate; stores payment id, amount and time in `tmp/boc_prepared.json` (git-ignored, mode 600) and prints the consent URL `…/oauth2/authorize?response_type=code&redirect_uri=https://localhost/&scope=UserOAuth2Security&client_id=…&paymentid=…`.
2. A person opens the URL once (no reload, back or second tab, else `error=badstate`), logs in with the sandbox user 999999 / 112233, OTP 123456, confirms, and copies the `https://localhost/?code=…` redirect.
3. `bin/rails "energy_x:boc:confirm[<redirect URL or code>]"`: `grant_type=authorization_code`, `scope=UserOAuth2Security`, `redirect_uri=https://localhost/`; stores the user token and its expiry in the same file. `bin/rails energy_x:boc:status` shows amount, approval and expiry.
4. On **Invest**, `Providers::Boc.pay` finds the approved, unexpired payment with the same amount, removes the file, and calls `POST /v1/payments/{paymentId}/execute` with the user token once. `CPLT` with a `refNumber` → `completed`, reference = `refNumber`, payment id kept in `response`, route `POST /v1/payments/{id}/execute`. A 4xx → `refused`; a timeout or any other answer → `unknown` with the payment id; never retried.
5. Without an approved payment for that amount, `pay` initiates a new payment and returns `pending` (route `POST /v1/payments/initiate`, reference = payment id, detail "bank approval outstanding…"). It never reports success for it.

## Answers to the kit's open points

| Point | Answer |
|---|---|
| Which token | Client-credentials token for sign and initiate; the user token (from the payment consent) for execute |
| Header set | Initiate: `Authorization`, `Content-Type`, `journeyId`, `timeStamp`, `loginTimeStamp`, `customerDevice`, `customerIp`, `customerSessionId`. Execute: `Authorization`, `Content-Type`, `journeyId`, `timeStamp`. No `subscriptionId`, `originUserId`, `tppId` or query credentials on payment calls |
| Payment limit | Not needed by this flow: the payment is approved one by one in the consent screen |
| `authCode` | Not used. The `authorize` route with `authCode` does not exist. `BOC_AUTH_CODE` stays in `.env.example` but is unused |

## Variables

Live mode needs `ENERGY_X_BOC_MODE=live` and `BOC_BASE_URL`, `BOC_SIGN_URL`, `BOC_CLIENT_ID`, `BOC_CLIENT_SECRET`, `BOC_TPP_ID` (sandbox value `singpaymentdata`, the sign helper's TPP id), `BOC_DEBTOR_ACCOUNT`, `BOC_CREDITOR_ACCOUNT` (creditor bank `BCYPCY2N`). Missing any of them falls back to simulated. `BOC_SUBSCRIPTION_ID` and `BOC_AUTH_CODE` are not used by the payment flow.

## Not yet verified

- Execute through the adapter (needs steps 2–3 by the owner).
- How long an initiated payment stays executable after approval; the user token's `expires_in` is the only expiry the adapter checks.
