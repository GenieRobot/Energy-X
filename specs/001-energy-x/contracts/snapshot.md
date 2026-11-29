# Snapshot contract

`EnergyX::ReadModel.call` returns one Hash with string keys (JSON-safe). `EnergyX::Snapshot.new(hash)` wraps it for components: `snapshot.dig("pool", "stored_wh")` and `snapshot[:pool]` both work. Units: Wh, cents, watts, percent as integers. The complete example every component test renders from is [docs/reference/snapshot.fixture.json](../../../docs/reference/snapshot.fixture.json) (T101 copies it to `test/fixtures/files/energy_x/snapshot.json`).

| Key | Fields | Notes |
|---|---|---|
| `run` | `step_index`, `day`, `clock` (`"HH:MM"`), `phase` | `phase`: `grid fault`, `grid support`, `charging`, `discharging`, `full · curtailing`, `idle` |
| `now` | `gen_wh`, `excess_wh`, `charge_in_wh`, `gain_wh`, `lights_wh`, `packs_wh`, `export_wh`, `support_wh`, `unmet_wh`, `price_eur_mwh` | The last committed step |
| `pool` | `units`, `capacity_wh`, `power_w`, `floor_wh`, `stored_wh`, `soc_pct`, `mode`, `pv_label` | `stored_wh` is dispatchable energy above the floor. `mode`: `GRID SUPPORT`, `CHARGING`, `DISCHARGING`, `IDLE` |
| `today` | `charge_in_wh`, `curtailed_wh`, `unmet_wh`, `lights_wh`, `packs_wh`, `grid_wh`, `delivered_wh` | Reset at midnight |
| `history` | 96 rows of `step`, `gen_wh`, `excess_wh`, `charge_in_wh`, `lights_wh`, `packs_wh`, `export_wh`, `support_wh`, `unmet_wh`, `soc_pct`, `price_eur_mwh` | Oldest first. Fewer than 96 rows only before the seed pre-run |
| `curtailed_24h_wh` | integer | Σ(`excess_wh` − `charge_in_wh`) over `history` |
| `grid_limit_wh_per_step` | 360000 | For the limit line |
| `projects` | `live`, `funding` | Counts |
| `project` | `slug`, `code`, `name`, `category`, `site`, `capacity_wh`, `goal_cents`, `raised_cents`, `holders`, `status` (`none`, `funding`, `live`), `seeded`, `pct`, `feed` | The focus project. `feed`: newest 8 of `who`, `kind` (`you`, `citizen`, `company`, `institution`), `amount_cents`, `audit_seq`, `hash8` |
| `eleni` | `tokens`, `ert_wh`, `ert_issued_wh` | The demo citizen |
| `packs` | `customers`, `reserved_wh_month`, `mine` | All reservations; `mine` lists Ελένη's own pack orders, oldest first, as `offer_id`, `lot_ref`, `wh_month` |
| `api` | `boc`, `jinius`, `nokia`, `open_meteo`: each `null` or `mode` (`live`, `simulated`), `route`, `http_status`, `status` (`completed`, `pending`, `refused`, `unknown`, `failed`), `reference`, `amount_cents`, `latency_ms`, `error`, optional `detail` | Last operation per provider. `nokia` adds `stale`; `open_meteo` adds `reading` (`temperature_c`, `cloud_pct`, `irradiance_wm2`, `is_day`, `observed_at`, integers) only when completed. Display only |
| `blackout` | `phase` (`none`, `fault`, `restore`, `done`), `support_wh` | |
| `income` | `container_days_x10`, `delivered_wh`, `revenue_cents`, `om_cents`, `insurance_cents`, `eol_cents`, `park_cents`, `mgmt_cents`, `share_cents`, `investors_cents`, `eleni_cents` | From `EnergyX::Income`; see [finance](../../../docs/algorithms/finance.md) |
| `city` | `lights_on_pct`, `load_w`, `saved_today_wh`, `year_saved_wh`, `year_saved_cents`, `year_co2_kg` | Yearly values are constants of the scenario |
| `audit` | newest 5 of `seq`, `kind`, `text`, `hash` | |
| `events` | newest 10 of `clock`, `kind`, `text` | Ledger events |
| `checks` | 3 of `label`, `rule`, `ok` | Conservation, entitlement, hash chain |
| `providers` | 4 of `name`, `role`, `mode` | Configured mode per provider and the chain |
| `last_event` | string | For the status line |

Display rules shared by all components (helpers in `ApplicationComponent`, T101):

| Helper | Rule | Example |
|---|---|---|
| `mwh(wh)` | two decimals, MWh | `4250000 → "4.25"` |
| `mw(wh_per_step)` | × 4, two decimals, MW | `625000 → "2.50"` |
| `kwh(wh)` | rounded, thousands separator | `136140 → "136"` |
| `eur(cents)` | no decimals, `€`, thousands separator, `−` for negatives | `-12397 → "−€124"` |
| `mode_badge(mode)` | `live → "LIVE SANDBOX"`, `simulated → "SIMULATED"` | |
