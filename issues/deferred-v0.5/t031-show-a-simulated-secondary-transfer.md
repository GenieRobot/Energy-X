# T031 · Show a simulated secondary transfer

**Release group** P1  
**Depends on** T024  
**Requirement** FR-06 FR-07

## Owned paths

- `app/services/energy_x/secondary_preview.rb`
- `test/services/secondary_preview_test.rb`

## Implementation

`EnergyX::SecondaryPreview.transfer(holdings:, seller:, buyer:, units:, cents:)` validates positive quantity/price and seller holdings. Store demo-only result under separate fixture namespace or return presentation DTO, with unchanged total and split future modelled rights. No production exchange or core chain transfer.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/services/secondary_preview_test.rb
```

- [ ] Verify 60/40 units becomes 50/50 on transfer of 10; an already closed 689/459 statement remains fixed
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.
