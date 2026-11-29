# T032 · Display an illustrative portfolio comparison

**Release group** P1  
**Depends on** T024  
**Requirement** FR-07

## Owned paths

- `app/services/energy_x/portfolio_preview.rb`
- `app/views/portfolios/show.html.erb`
- `test/services/portfolio_preview_test.rb`

## Implementation

`EnergyX::PortfolioPreview.value(positions:, liabilities_cents:, outstanding_units:)` returns total marked assets, liabilities, net asset value and rational NAV per unit. Keep illustrative statement separate from project ledger and no duplicate look-through ownership claim. Reject zero supply.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/services/portfolio_preview_test.rb
```

- [ ] Verify 1000 and 700 cents assets less 200 liabilities = 1500 NAV; 100 units gives 15 cents per unit
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.
