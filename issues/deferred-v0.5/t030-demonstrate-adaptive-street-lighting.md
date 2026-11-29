# T030 · Demonstrate adaptive street lighting

**Release group** P1  
**Depends on** T024  
**Requirement** FR-03 FR-08

## Owned paths

- `app/services/energy_x/street_lighting.rb`
- `test/services/street_lighting_test.rb`

## Implementation

`EnergyX::StreetLighting.demand_wh(count:, night:, fresh:, full_w:)` models one 900-second circuit. Day zero, night stale or count >=10 full, otherwise 50% brightness and ceil(full_w/8) Wh. Send the result only to a separate optional scenario. Compare constant full-night baseline.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/services/street_lighting_test.rb
```

- [ ] Verify 400 W night with count 3 consumes 50 Wh against 100 Wh baseline; stale returns 100 Wh; no actuator
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.
