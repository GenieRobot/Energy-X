# T025 · Package deployment and rollback procedure

**Release group** P0  
**Depends on** T024  
**Requirement** FR-10

## Owned paths

- `docs/deployment.md`
- `Dockerfile`
- `.github/workflows/ci.yml`

## Implementation

Provide one repeatable local/demo deployment for pinned runtime and DB. Bind local test chain and run repeatable DB migrations. Document backup restore of DB and matching Anvil state, migration smoke, startup, liveness, rollback image/ref and preserving pending provider/chain outcomes. No remote deploy in issue scope.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test
bin/rails test:system
curl --fail http://127.0.0.1:3000/up
```

- [ ] Verify clean machine boots with no provider creds and completes demo; rollback restores a matched DB and chain snapshot
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.
