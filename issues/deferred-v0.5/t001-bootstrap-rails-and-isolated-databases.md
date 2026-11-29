# T001 · Bootstrap Rails and isolated databases

**Release group** P0  
**Depends on** None  
**Requirement** FR-10

## Owned paths

- `mise.toml`
- `.ruby-version`
- `Gemfile`
- `Gemfile.lock`
- `config/database.yml`
- `lib/tasks/environment.rake`
- `test/integration/environment_test.rb`

## Implementation

Own the initial generated Rails baseline and version files. Set the Gemfile Rails dependency to exact = 8.1.4.1 after generation. Use Ruby 3.4.13 and PostgreSQL 18.7 (server_version_num 180007), UTC and UTF8. Use SQL schema format. Build database names from ENERGY_X_DB_SLUG matching lowercase ASCII letters/digits/underscore and 1–32 characters. Reject DATABASE_URL for local dev/test and verify current_database() and client encoding before writes. Production uses a dedicated database and encrypted deployment secrets. Keep generated application test dependencies pinned in Gemfile.lock. Provide a local operator/demo-persona config with synthetic users, CSRF and signed sessions.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
gem install rails -v 8.1.4.1
rails _8.1.4.1_ new . --database=postgresql --javascript=importmap --skip-solid --skip-git --skip-docker
bin/rails db:prepare
bin/rails energy_x:verify_environment
bin/rails test test/integration/environment_test.rb
```

- [ ] Verify slug t001_a and RAILS_ENV=test select energy_x_t001_a_test, missing/invalid slug and unexpected server version fail early
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Quickstart

The following commands apply after the corresponding tasks land. Install mise, Git, Ruby build libraries and PostgreSQL server/client 18.7 on macOS or Linux. A pinned 18.7 container is acceptable if the local install cannot hold that patch. Use a local PostgreSQL role with CREATEDB for development only. Rails initially verifies server version using `SHOW server_version_num` (180007), UTF8 and UTC.

From the reviewed repository create a worktree per task. Substitute the coordinator's base SHA, suffix and free port. Use a fresh shell per worker.

```sh
git worktree add -b work/T004 ../energy-x-t004 BASE_SHA
cd ../energy-x-t004
unset DATABASE_URL
export ENERGY_X_DB_SLUG=t004_a
export ENERGY_X_MODE=offline
export PORT=3104
mise trust
mise install
mise exec -- ruby -v
mise exec -- bundle install
mise exec -- bin/rails db:prepare
RAILS_ENV=test mise exec -- bin/rails db:prepare
mise exec -- bin/rails energy_x:verify_environment
RAILS_ENV=test mise exec -- bin/rails energy_x:verify_environment
mise exec -- bin/rails test
mise exec -- bin/rails server -b 127.0.0.1 -p "$PORT"
```

Expected database names are `energy_x_t004_a_development` and `energy_x_t004_a_test`. The bootstrap task must reject missing or invalid slugs, a DATABASE_URL override in local worktrees, or an unexpected DB/server. Never reset the shared integration database. Use a new scenario run to repeat the demo without deleting journals.

For the chain lane, install the verified Foundry release, start `anvil --host 127.0.0.1 --port 8545 --chain-id 31337` (choose a separate port per worktree), run `cd chain && forge test`, and use the reviewed local deployment task. Demo addresses and private keys stay local and disposable.

Run `bin/rails energy_x:demo` then inspect the app and run `bin/rails test:system` after T024. Run a separate opt-in provider command only after the listed gate, using a separate worktree DB, with sanitized output. Deployment and rollback are T025; package import itself needs only ZIP extraction.

