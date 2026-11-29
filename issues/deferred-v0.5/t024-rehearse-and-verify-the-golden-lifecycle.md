# T024 · Rehearse and verify the golden lifecycle

**Release group** P0  
**Depends on** T016, T018, T019, T020, T023  
**Requirement** FR-01 FR-02 FR-03 FR-04 FR-05 FR-06 FR-07 FR-08 FR-09 FR-10

## Owned paths

- `lib/tasks/demo.rake`
- `db/seeds.rb`
- `config/routes.rb`
- `test/system/energy_x_demo_test.rb`
- `docs/validation/demo-evidence.md`

## Implementation

Seed two synthetic investors and a paid 200000 Wh package at 3600 cents principal. Replay the deterministic battery flow, value delivered consumption from prepaid principal, trace matched payouts and retire the local token issue. Show independent package rollover/refund, municipal telemetry provenance and the approved simulated procurement batch. Keep final routes and seed ownership with coordinator.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails energy_x:demo
bin/rails test:system
bin/rails test test/system/energy_x_demo_test.rb
```

- [ ] Verify 200000 Wh baseline surplus, 180000 Wh delivered, 1148 cent pool and 689/459 cent payouts; final supply zero
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Acceptance and demo runbook

## Required offline acceptance

- Fresh PostgreSQL 18.7 DB, correct isolated name; one older integration DB migration smoke.
- Run simulation twice from immutable seed. Save canonical SHA-256, source label and matching total. Pause and resume with simultaneous advance attempts. Simulate rollback after staged energy movement and verify no partial tick.
- Use a 5 MWh/2.5 MW configuration. Input the 200 kWh surplus and 190 kWh later demand. Display 180 kWh dispatchable inventory above the 500 kWh reserve, 180 kWh delivered, 20 kWh conversion loss, 10 kWh unserved and 200 kWh avoided curtailment relative to the matched baseline.
- Fund 100,000 simulated cents as 60,000 and 40,000. Confirm exact cap, issue once and check chain receipt units. Use a separate expired campaign scenario to test refund and no units. Recognize 3,240 cents from a 3,600-cent prepaid lot with 180 of 200 kWh delivered; show costs of 1,600 cents including reserves, investor pool 1,148 cents and payouts 689/459 cents. Verify uncertain state on a failed correlation, and burn only after matched final settlement.
- Independently show a 300 Wh package at 10 cents, an unused rollover and partial refund. Use a separate small lot to exercise partial-refund pending, unknown, confirmed and rejected states.
- Approve the simulated 355-cent two-invoice remittance. A mismatched total is rejected. Show a fixture-labelled municipal reading and a fresh/stale signal. Test keyboard and textual scene usage.
- Inspect logs for secrets, provider mode and object-level authorization. Offline CI opens no provider network connection.

## Pitch, 5–6 minutes

| Time | Screen and claim |
|---|---|
| 0:00–0:45 | Cyprus curtailment problem and one identifiable battery funded by citizens |
| 0:45–1:30 | Confirm simulated project contributions and view two local-chain holdings |
| 1:30–3:00 | Run the twin through surplus and evening demand; contrast storage and no-storage baseline |
| 3:00–4:10 | Show cash waterfall and matched payout; trace local evidence and demonstrate retirement |
| 4:10–5:00 | Show municipal provenance and remittance status, including one sandbox result only if verified |
| 5:00–5:40 | Explain the intended operator, settlement time/traceability KPI and steps to a regulated pilot |

Prepare a 4–5-slide pitch, business model canvas, sample data/readme and repeatable offline walkthrough for the submission repository. As listed in the organizer sources, F1 is Friday 27 November 2026 by 19:00, mandatory mentoring 19:30–20:30, F2 Sunday 29 November 14:00–15:00 and pitches Sunday 16:30–19:30 in Nicosia. The technical/integration and business/impact categories each carry 40% and innovation carries 20%. [Agenda](https://bochackathon.net/en/agenda/)

## Evidence format

Record requirement and task, commit SHA, environment mode, UTC time, test command and result, normalized output and artifact checksum. Save separate evidence pages for authenticated checks. Mark a blocked check pending with reason and owner. Present all golden values as simulated.

