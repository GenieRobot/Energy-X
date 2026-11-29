# Data model · v0.6

Nine tables, all created by T101 in one migration. `bigint` for Wh and micro-euro, `integer` for counts and cents under 2³¹, `jsonb` only where stated. Timestamps on every table.

| Table | Columns | Constraints |
|---|---|---|
| `runs` | `slug` string, `step_index` integer, `state` jsonb | One row, `slug = "demo"`, unique. `state` holds every key of the reference state plus `prng`, `focus_project_id`, `blackout` (`phase`, `n`), `pack_customers`, `pack_seeded`, `eleni_tokens` |
| `ticks` | `run_id`, `step` integer, `gen_wh`, `excess_wh`, `charge_in_wh`, `gain_wh`, `lights_wh`, `packs_wh`, `export_wh`, `support_wh`, `unmet_wh`, `stored_wh` bigint, `soc_pct` integer, `price_eur_mwh` integer, `event` string null | Unique (`run_id`, `step`) |
| `projects` | `code` string, `slug` string, `name`, `category` (`B`, `C`), `site`, `capacity_wh` bigint, `goal_cents` bigint, `raised_cents` bigint, `holders_count` integer, `status` (`funding`, `live`), `seeded` boolean, `token_id` integer | Unique `slug`, unique `token_id`. Check `raised_cents <= goal_cents` |
| `contributions` | `project_id`, `who` string, `kind` (`you`, `citizen`, `company`, `institution`), `amount_cents` bigint, `wallet` string(42), `provider_operation_id` null, `audit_seq` integer | Check `amount_cents > 0` |
| `pack_orders` | `kind` (`you`, `crowd`), `customers` integer, `offer_id` string null, `wh_month` bigint, `lot_ref` string, `provider_operation_id` null | Unique `lot_ref` |
| `provider_operations` | `provider` (`boc`, `jinius`, `nokia`), `action`, `event_key`, `mode` (`live`, `simulated`), `status` (`completed`, `pending`, `refused`, `unknown`, `failed`), `route`, `http_status` integer null, `reference` null, `amount_cents` bigint null, `latency_ms` integer, `error` null, `detail` null, `response` jsonb | Unique (`provider`, `event_key`). `response` is redacted: no tokens, secrets, account numbers |
| `audit_records` | `seq` integer, `kind`, `text`, `step` integer, `prev_hash` string(64), `hash` string(64) | Unique `seq`, unique `hash` |
| `ledger_events` | `step` integer, `kind`, `text` | Index on `id` desc |
| `chain_ops` | `kind` (`mint`, `anchor`), `dedupe_key` string, `payload` jsonb, `status` (`pending`, `confirmed`, `failed`), `tx_hash` null, `block_number` integer null, `attempts` integer | Unique `dedupe_key` (`mint:<contribution id>` or `anchor:<audit seq>`) |

Rules:

- **Audit hash:** `hash = SHA256("#{prev_hash}|#{seq}|#{kind}|#{text}|#{step}")`, hex. The first record uses 64 zeros as `prev_hash`, kind `Genesis`, text `Energy X audit chain started`.
- **Hour anchor:** on every fourth step, if ledger events were written since the last anchor: `digest = SHA256(texts joined by "|")`, an audit record of kind `Anchor` with text `Ledger events HH:MM–HH:MM · digest <first 12 hex>`, and the `energy_x.hour_anchored` notification.
- **Wallet:** `"0x" + first 40 hex of SHA256("energy-x:" + who)`. Demo addresses only.
- **Token id:** the project's sequence number (1 for `EX-01-B`). One token is one euro: `amount = amount_cents / 100`.
- **Project code:** `EX-<2-digit sequence>-<category>`; slug is the code downcased. The demo project: `EX-01-B`, name `Solar-side battery · Next to PV plant 1`, site `Next to PV plant 1`, 5 MWh, goal 100,000,000 cents.
- **Models** (T101) are thin: associations, the enumerations above as string inclusion validations, no callbacks.
