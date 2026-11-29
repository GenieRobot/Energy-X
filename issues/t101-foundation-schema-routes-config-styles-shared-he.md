# T101 · Foundation: schema, routes, config, styles, shared helpers

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 1 | opus | 25 min | none | FR-01, FR-11 |

## Owned paths

- `Gemfile`
- `Gemfile.lock`
- `config/database.yml`
- `config/routes.rb`
- `config/initializers/energy_x.rb`
- `config/energy_x/plan.json`
- `config/energy_x/names.json`
- `config/energy_x/offers.json`
- `.env.example`
- `.gitignore`
- `db/migrate/*_create_energy_x_tables.rb`
- `db/schema.rb`
- `app/models/run.rb`
- `app/models/tick.rb`
- `app/models/project.rb`
- `app/models/contribution.rb`
- `app/models/pack_order.rb`
- `app/models/provider_operation.rb`
- `app/models/audit_record.rb`
- `app/models/ledger_event.rb`
- `app/models/chain_op.rb`
- `app/services/energy_x/config.rb`
- `app/services/energy_x/snapshot.rb`
- `app/components/application_component.rb`
- `app/assets/stylesheets/energy_x.css`
- `app/views/layouts/application.html.erb`
- `test/test_helper.rb`
- `test/fixtures/files/energy_x/snapshot.json`
- `test/models/energy_x_schema_test.rb`
- `test/services/energy_x/config_test.rb`
- `test/services/energy_x/snapshot_test.rb`
- `test/components/application_component_test.rb`

## Read first

- [data model](../specs/001-energy-x/data-model.md)
- [web contract](../specs/001-energy-x/contracts/web.md)
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md)
- [quickstart](../specs/001-energy-x/quickstart.md)
- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 10–42 (all CSS)

## Build

1. Add `view_component` to the Gemfile, pinned to the version bundler resolves; commit the lockfile. Record the turbo-rails version in the hand-back and whether `method: :morph` is available.
2. One migration creating the nine tables of the data model with every constraint and unique index listed there. Thin models: associations and inclusion validations only.
3. `config/database.yml`: database names `energy_x_<ENERGY_X_DB_SLUG>_development` and `_test`; raise at boot in development and test when the slug is missing.
4. `config/routes.rb`: every route of the web contract, exactly as listed. Controllers are built by other issues.
5. Copy `plan.json`, `names.json`, `offers.json` from `docs/reference/` to `config/energy_x/`, and the snapshot fixture to `test/fixtures/files/energy_x/`. (`scenario.json` and the vectors are copied by T102.)
6. `EnergyX::Config`: `.load_env_file!` reads `KEY=value` lines from `.env.local` into `ENV` without overriding existing values (called from the initializer, skipped in test); `.fetch(name)`; `.mode(provider)` returns `:live` only if `ENERGY_X_<PROVIDER>_MODE=live`, else `:simulated`; `.chain_live?`. `.env.example` lists every variable of the quickstart with empty values. `.gitignore` gains `.env.local` and `docs/integrations/source/`.
7. `EnergyX::Snapshot`: wraps the snapshot Hash; `#dig(*keys)` and `#[]` accept strings or symbols.
8. `ApplicationComponent < ViewComponent::Base` with the five display helpers of the snapshot contract.
9. `energy_x.css`: the prototype's CSS copied as is (`.hx`, `.gl`, `.fd`, pulse and spark keyframes, `.sel`, all `.ph*` rules and keyframes), plus the slide-visibility rules and the `#pool`/`#charts` rules of the web contract, plus a 1600 × 900 `#demo` stage.
10. Layout: the prototype's Google Fonts link (Inter, Rajdhani, JetBrains Mono) with system fallbacks, the stylesheet, importmap tags, `<body>` background `#4E6B7E`.

## Tests first

- Schema test: all nine tables exist; inserting a second `runs` row with slug `demo` fails; a duplicate (`provider`, `event_key`) fails; `raised_cents > goal_cents` fails; duplicate `chain_ops.dedupe_key` fails.
- Config test: `.mode(:boc)` is `:simulated` by default and `:live` with the variable set; `.load_env_file!` does not override an existing variable.
- Snapshot test: the fixture loads; `snapshot.dig("pool", "stored_wh")` equals `snapshot[:pool]["stored_wh"]`.
- Helper test: `mwh(4250000) == "4.25"`, `mw(625000) == "2.50"`, `kwh(136140) == "136"`, `eur(-12397) == "−€124"`, `eur(100000000) == "€1,000,000"`, `mode_badge("live") == "LIVE SANDBOX"`.

## Scoped command

```sh
bin/rails test test/models/energy_x_schema_test.rb test/services/energy_x/config_test.rb test/services/energy_x/snapshot_test.rb test/components/application_component_test.rb
```

## Acceptance

- [ ] `bin/rails db:prepare` works with a slug and fails clearly without one
- [ ] `bin/rails routes` lists the nine routes of the web contract
- [ ] The four test files are green

## Workflow

- Branch `feature/T101-foundation-schema-routes` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
