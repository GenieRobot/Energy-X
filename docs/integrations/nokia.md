# Smart Nicosia Nokia IOC · one live reading

## How the demo uses it

The Smart City slide shows one reading from one allowlisted device: value, unit, source and age (`EnergyX::Providers::Nokia.latest`, T115). The reading is display only. Streetlight switching in the simulation stays on the modelled presence profile, and a stale, missing or failed reading changes nothing else. The slide labels the profile as modelled and the reading as `LIVE SANDBOX` or `SIMULATED`.

Sequence: login (`POST /api/auth/login` with `NOKIA_USERNAME`, `NOKIA_PASSWORD`, per the organizer's guide) → `GET /getLatestTelemetry` with `entityType`, `entityName`, `keys` from the configuration. T115 confirms the login route, the header (`X-Authorization`) and the timestamp scale against the live service and records them in `docs/validation/nokia-live.md`. A reading older than 15 minutes is shown as stale.

---

The following is the evidence page from v0.5, unchanged.

# Smart Nicosia Nokia IOC

Evidence comes from Swagger 2.0 embedded in the official initializer, with basePath `/backend/openapi`, and the organizer's explanatory document. [Swagger UI](https://nokia.smartnicosia.eu/api-docs/) · [Initializer](https://nokia.smartnicosia.eu/api-docs/swagger-ui-init.js)

| GET path (relative to base) | Query keys |
|---|---|
| /getTenantDevices | entityType, entityName (required) |
| /getLatestTelemetry | entityType, entityName (required), keys (optional string) |
| /getTelemetryRange | entityType, entityName, startTs, endTs (required, timestamps integer), keys optional |
| /object_types | none |
| /getTrafficReports | va_ids, group_by, start_date, end_date required, latter two integer |

There are 10 documented GET routes in the captured Swagger. The organizer's guide shows JWT login JSON fields username/password at `POST /api/auth/login`, token/refreshToken in response, and X-Authorization header for IOC requests. The GET Swagger has no security scheme and does not establish JWT formatting, actual login route availability on the host or timestamp scale. Use a supplied verified token and confirm header wire value with organizer before authenticated runs. The telemetry range Swagger lists optional username/password query arguments. Leave them out of the implementation. The 200 generic response has a `response` wrapper with underspecified contents. The offline fixture is a normalized Energy X reading, never a claimed provider payload.

```json
{"source":"synthetic","entity_key":"demo-lamp","channel":"traffic_count","value":12,"unit":"count","observed_at":"2026-11-27T18:00:00Z"}
```

Reduce accessible devices to a single allowlisted municipal sensor. Accept only configured source units, numeric association and timestamps. A stale or unknown response reports unavailable and leaves battery and accounting unchanged. No telemetry is interpreted as generation without an approved field/unit mapping. No actuator commands.
