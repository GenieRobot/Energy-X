# Nokia IOC live validation

Status: NOT CONFIRMED LIVE. No Nokia credentials were available when T115 was built. The adapter follows the documented operations; every item below marked "assumed" must be checked on the first authenticated run.

| Item | Implemented as | Status |
|---|---|---|
| Login route | `POST {NOKIA_BASE_URL}/api/auth/login`, JSON `{username, password}`, token in `token` | assumed (organizer guide) |
| Auth header | `X-Authorization: Bearer <token>` | assumed (header name documented, `Bearer` prefix not) |
| Telemetry | `GET {NOKIA_BASE_URL}/backend/openapi/getLatestTelemetry?entityType=&entityName=&keys=` | documented in Swagger |
| Response shape | `{"response": {"<key>": [{"ts": <int>, "value": "<number>"}]}}` (wrapper optional) | assumed |
| Timestamp scale | `ts` above 1e11 is epoch milliseconds, otherwise seconds | assumed |
| Staleness | observed more than 15 minutes before the call | implemented |

`NOKIA_BASE_URL` is the host origin (a trailing `/backend/openapi` is tolerated). Only the host of that URL is allowed.

## Normalized reading (offline fixture, not a provider payload)

```json
{"source":"synthetic","entity_key":"demo-lamp","channel":"traffic_count","value":12,"unit":"count","observed_at":"2026-11-27T18:00:00Z"}
```

Replace this section with one real normalized reading after the first live run.
