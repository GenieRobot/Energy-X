# Service contracts

Ruby keyword arguments. All under `app/services/energy_x/`. Amounts are integers. Each service has one owner issue; nobody else edits its file.

| Service | Owner | Entry points |
|---|---|---|
| `EnergyX::Scenario` | T102 | `.load` → frozen struct of the tables in `config/energy_x/scenario.json` |
| `EnergyX::Tick` | T102 | `.step(state, fault: false, support: false)` → `[new_state, row]`. Pure. Keys as in `sim_reference.py` |
| `EnergyX::Audit` | T104 | `.record(kind:, text:, step:)` → record · `.anchor_hour(step:)` → record or nil · `.intact?` → bool |
| `EnergyX::Prng` | T105 | `.new(uint32)` · `#next_uint32` · `#rand` (float in [0,1)) · `#state` |
| `EnergyX::Funding` | T105 | `.focus_project` · `.create_project!(category:, capacity_wh:, site:)` · `.ensure_demo_project!` · `.contribute!(project:, who:, kind:, amount_cents:, provider_operation: nil)` → contribution · `.crowd_step!(run:)` · `.finish!(run:)` |
| `EnergyX::Packs` | T106 | `.offers` · `.order!(run:, offer_id:, provider_operation: nil)` → pack order · `.crowd_step!(run:)` |
| `EnergyX::Income` | T107 | `.call(revenue_ueur:, container_steps:, units:, eleni_tokens:)` → Hash of cents |
| `EnergyX::Blackout` | T103 | `.trigger!(run:)` · `.step!(run:)` → `{fault:, support:, forced_steps:}` |
| `EnergyX::Advance` | T103 | `.call(steps:, expected_index:)` → `:ok` or `:stale` |
| `EnergyX::Seed` | T103 | `.call` → resets to step 24, runs 168 steps, no project |
| `EnergyX::ReadModel` | T108 | `.call` → snapshot Hash |
| `EnergyX::Snapshot` | T101 | `.new(hash)` · `#dig` · `#[]` |
| `EnergyX::Chain` | T110 | `.mint!(to:, token_id:, amount:)` → tx hash · `.anchor!(digest_hex:)` → tx hash · `.available?` |
| `EnergyX::ChainSync` | T129 | `.subscribe!` · `.drain(limit: 30)` → count confirmed |
| `EnergyX::Providers::Result` | T111 | Struct: `mode`, `status`, `route`, `http_status`, `reference`, `amount_cents`, `latency_ms`, `error`, `detail`, `response` |
| `EnergyX::Providers::Operation` | T111 | `.run(provider:, action:, event_key:, amount_cents: nil) { adapter call }` → `ProviderOperation` (persisted; same key returns the stored row without calling) |
| `EnergyX::Providers::Http` | T111 | `#request(method, url, headers:, body:, open_timeout: 3, read_timeout: 8)` → `[status, headers, body]`; host allowlist; no redirects |
| `EnergyX::Providers::Boc` | T112 | `.pay(amount_cents:, end_to_end_id:, details:)` → Result |
| `EnergyX::Providers::Jinius` | T114 | `.order(offer:, customer:, reference:)` → Result |
| `EnergyX::Providers::Nokia` | T115 | `.latest` → Result with `detail` (value, unit, observed_at) |
| `EnergyX::Config` | T101 | `.mode(:boc)` → `:live` or `:simulated` · `.fetch("BOC_CLIENT_ID")` · `.load_env_file!` |

## Order inside one advance request (`EnergyX::Advance.call`)

1. Transaction, `runs` row locked `FOR UPDATE`. Return `:stale` if `expected_index` ≠ `runs.step_index`.
2. `Blackout.step!` decides `fault`, `support` and whether `steps` is forced (0 during fault, 1 during restore).
3. For each step: `Tick.step`, insert `ticks` row, insert a `ledger_events` row when the row has an event, and on every fourth step `Audit.anchor_hour`.
4. `Funding.crowd_step!` then `Packs.crowd_step!` (once per request, even when `steps` is 0).
5. Commit. Then, outside the transaction, the controller publishes `energy_x.beat_committed`; chain sync drains its outbox on it.

## Notifications (`ActiveSupport::Notifications.instrument`)

| Name | Payload | Published by | Subscriber |
|---|---|---|---|
| `energy_x.project_live` | `project_id` | Funding | ChainSync creates one `chain_ops` mint row per contribution holder |
| `energy_x.hour_anchored` | `audit_seq`, `digest_hex` | Audit | ChainSync creates one `chain_ops` anchor row |
| `energy_x.beat_committed` | `step_index` | RunsController (T127), after commit | ChainSync drains up to 30 pending rows |

## Texts of ledger events (exact)

| Row event | `kind` | `text` |
|---|---|---|
| `grid_fault` | `Grid fault` | `supply lost · all loads unserved` |
| `grid_support` | `Grid support` | `<kWh> kWh to the grid operator · restoring supply` |
| `charge` | `Charge` | `+<gain Wh with separators> EAT minted · <kWh loss> kWh conversion loss` |
| `delivery` | `Delivery` | `<kWh> kWh streetlights · <kWh> kWh EnergyPass · <kWh> kWh grid export` |
| `curtail` | `Curtail` | `<kWh> kWh above the grid limit curtailed` |
| `unmet` | `Unmet` | `<kWh> kWh requested without stored energy` |

Business events: `Contribution` (`Ελένη · €250 reserved · EX-01-B`), `Live` (`<project name> goes live · +5 MWh`), `Reservation` (`Ελένη · Home evening · +150 kWh a month · lot-000002` and `<n> more customers · +<MWh> MWh a month via Jinius`).
