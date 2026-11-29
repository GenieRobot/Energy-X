# T027 · Verify municipal credentials and channel mapping

**Release group** Credential gate  
**Depends on** T022, T023  
**Requirement** FR-08

## Owned paths

- `docs/validation/nokia-live.md`

## Implementation

Obtain authorized read permissions and confirmed JWT header format, device name, telemetry channel and units. Discover device, read latest and a short bounded range, record format/time scale/availability and bind one mapping after review. If no eligible energy telemetry exists, label the available metric for what it measures.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
git diff --check
```

- [ ] Verify one observed reading validated end to end, or the documented credential/data gate remains pending
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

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

