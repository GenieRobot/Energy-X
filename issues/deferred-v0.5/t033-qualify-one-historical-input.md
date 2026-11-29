# T033 · Qualify one historical input

**Release group** P1  
**Depends on** T003  
**Requirement** FR-02

## Owned paths

- `docs/validation/historical-input.md`
- `test/fixtures/files/energy_x/historical/`

## Implementation

Review a candidate operator interval export or licensed PVGIS weather series. Record source URL, retrieval date, hash, license, coverage and missingness. Convert power samples to Wh only with defined interval semantics. Run ScenarioImport, retain raw-to-normalized mapping and label weather-derived generation estimated. Fall back to built-in fixture if no suitable source.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
git diff --check
```

- [ ] Verify 15-minute 400W observation becomes 100Wh; daily-only source cannot be silently converted to interval data
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.
