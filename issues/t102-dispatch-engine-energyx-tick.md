# T102 · Dispatch engine: EnergyX::Tick

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 1 | sonnet | 35 min | none | FR-02, FR-03 |

## Owned paths

- `config/energy_x/scenario.json`
- `test/fixtures/files/energy_x/vectors.json`
- `app/services/energy_x/scenario.rb`
- `app/services/energy_x/tick.rb`
- `test/services/energy_x/scenario_test.rb`
- `test/services/energy_x/tick_test.rb`

## Read first

- [dispatch rules](../docs/algorithms/dispatch.md)
- [reference implementation](../docs/reference/sim_reference.py) — port it line by line
- [vectors](../docs/validation/vectors.json)
- [service contracts](../specs/001-energy-x/contracts/services.md)

## Build

1. Starts at minute 0 beside T101: plain Ruby, no Rails, no database. Copy `docs/reference/scenario.json` to `config/energy_x/scenario.json` and `docs/validation/vectors.json` to `test/fixtures/files/energy_x/vectors.json`. Tests use `require "minitest/autorun"` and `require_relative` on the two service files; paths are resolved from `__dir__`, not `Rails.root`. The files must also load under Rails autoloading (module `EnergyX`, one constant per file).
2. `EnergyX::Scenario.load`: frozen object with `gen_wh`, `light_req_wh`, `price_eur_mwh`, `pack_weight` (96 integers each) and the constants of `scenario.json`.
3. `EnergyX::Tick.new_state` and `EnergyX::Tick.step(state, fault: false, support: false)` → `[new_state, row]` with string keys identical to the reference (`step`, `day`, `stored`, `units`, `pack_wh`, `ert`, `ert_issued`, `ert_used`, the `d_*` counters, `gain_total`, `delivered_total`, `revenue_ueur`, `container_steps`, `support_wh`). Never mutate the input. Integers only; Ruby integer division matches Python `//` for the non-negative values used; keep the explicit `spare > 0` guard.
4. `EnergyX::Tick.pack_req(pack_wh, slot)`.
5. Row `event` is one of `grid_fault`, `grid_support`, `charge`, `delivery`, `curtail`, `unmet` or nil; `day_closed` is present on the step that crosses midnight.

## Tests first

- One test per vector in the fixture: `v1_seed_prerun`, `v2_battery_no_packs` (both days, the three rows, the end totals), `v3_battery_with_packs` (three days, three rows, end totals including `ert` 136140), `v4_blackout` (fault row, four support rows of 625000 Wh, `support_wh` 2500000, `stored` 414400), `v5_pack_req_90mwh` (all 96 values), `city_saved_per_day_wh` 655275.
- Invariant test over 1,000 steps with packs: `stored == gain_total - delivered_total`, `ert_issued == ert + ert_used`, `charge_in_wh <= excess_wh`, `0 <= stored <= 4_500_000 × units`.
- Purity test: the input state is unchanged after `step`.

## Scoped command

```sh
ruby test/services/energy_x/scenario_test.rb && ruby test/services/energy_x/tick_test.rb
```

## Acceptance

- [ ] Every number in the vectors is reproduced exactly
- [ ] No Float appears in any state or row value

## Workflow

- Branch `feature/T102-dispatch-engine-energyx` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
