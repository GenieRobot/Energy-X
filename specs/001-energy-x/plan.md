# Implementation plan · 001-energy-x · v0.6

## Technical context

Rails 8.1 skeleton (Ruby 3.4.13 via mise, PostgreSQL 18.7, Propshaft, importmap, turbo-rails, stimulus-rails, Minitest). Added by T101: `view_component`. Local chain: Foundry (anvil, forge, cast), Solidity 0.8.30, OpenZeppelin 5.x as pinned source. HTTP to providers uses `Net::HTTP`. No Redis, Action Cable, Node or frontend framework.

## Architecture

```
Browser (GET /)
├── background art slot  #twin            (3 concept-art images now; 3D scene later)
├── top bar              #hud             + static clock controls
├── slide overlays       10 components    shown by CSS from data-deck-slide on <main>
├── live panels          #pool #charts #waste-live #project-page #ledger #city #grid #status-line
├── phone                #phone           PhoneComponent + three screens
└── Stimulus             clock (advance loop) · deck (slides, cues, free play) · phone · phone-motion
        │ POST /run/advance every 450 ms            │ POST /phone/boc/payments, /phone/jinius/orders
        ▼                                           ▼
RunsController ── EnergyX::Advance ── EnergyX::Tick (pure)        Phone::PaymentsController / OrdersController
        │            ├─ Funding.crowd_step, Packs.crowd_step            │ Providers::Boc / Providers::Jinius  (network, outside transactions)
        │            ├─ Blackout.step                                    ├─ Funding.contribute / Packs.order   (transaction)
        │            └─ Audit.anchor_hour → chain_ops (pending)          └─ turbo streams
        ├─ ChainSync.drain  (after commit: mint, anchor on Anvil)
        └─ ReadModel → Snapshot → components → turbo streams
PostgreSQL: runs · ticks · projects · contributions · pack_orders · provider_operations · audit_records · ledger_events · chain_ops
```

Rules:

1. **The engine is pure.** `EnergyX::Tick.step(state, fault:, support:)` takes and returns plain hashes of integers. `EnergyX::Advance` owns locking and persistence.
2. **One snapshot.** `EnergyX::ReadModel.call` builds the hash in [contracts/snapshot.md](contracts/snapshot.md) in one read transaction. Components receive `snapshot:` and nothing else.
3. **The clock is the presenting browser.** Each advance request carries `steps` (0–16) and `expected_index`. One request is one "beat": the server advances the steps, runs one crowd step for funding and for packs, one blackout step, then drains the chain outbox.
4. **Providers.** One adapter per provider behind the same result type. Mode comes from configuration; a missing configuration or a transport failure in `live` mode never fakes success. Simulated mode is a separate, labelled code path.
5. **Decoupling.** Services publish `ActiveSupport::Notifications` events listed in [contracts/services.md](contracts/services.md); chain sync subscribes. No service edits another service's file.

## Waves and timebox (180 minutes)

A wave is the set of issues whose dependencies are all in earlier waves. "Earliest finish" adds the time boxes along the longest dependency chain and assumes no waiting for a worker and no merge time.

| Wave | Issues | Earliest finish |
|---|---|---|
| 1 | T101 foundation · T102 dispatch engine (plain Ruby, no Rails) · T109 contract | 0:25 / 0:35 |
| 2 | T104 T107 T110 T111 · components T116–T119 T121–T123 · T124 deck · T125 T126 phone | 0:45–0:55 |
| 3 | T103 run advance · T105 funding · T106 packs · T112 BoC · T114 Jinius · T115 Nokia · T120 | 1:15–1:25 |
| 4 | T108 read model · T113 BoC consent · T129 chain wiring | 1:50 |
| 5 | T127 page and run endpoints · T128 phone endpoints | 2:30 |
| 6 | T130 golden demo | 3:00 |
| 7 | T131 live verification and rehearsal | 3:20 |
| P1 | T132 admin project · T133 3D mount | only if time remains |

Critical path: T101 → T104 → T103 → T108 → T127 → T130, 180 minutes of time boxes with nothing spare. **By the time boxes alone, T131 does not fit in three hours.** The plan holds only if workers beat their time boxes or start against the contracts before their dependencies merge (allowed; see [COORDINATOR.md](../../COORDINATOR.md)): T103 and T108 can be written against [contracts/services.md](contracts/services.md) and [contracts/snapshot.md](contracts/snapshot.md), T127 against the component names in [contracts/web.md](contracts/web.md). The live checks of T113 and T131 need no page and can run from 1:50. The cut order is in the coordinator file.

## Constitution check

Server-side simulation in PostgreSQL (item 2). Integer engine checked against vectors (3). Provider modes recorded and shown (4). Chain limited to mint and anchor (5). One new gem (6). Mock apps labelled (7). One issue per agent with owned paths (8).
