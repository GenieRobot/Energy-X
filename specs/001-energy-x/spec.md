# Feature specification · Energy X pitch demo

**Status** Defined · **Date** 2026-11-29 · **Version** 0.6 · supersedes 0.5

## Summary

One Rails page at `GET /` is both the pitch and the product demo. A simulation of one solar park and its battery runs on the server in 15-minute steps. Ten slides overlay it. On two slides a phone rises with two mock apps; their buttons make the server call the Bank of Cyprus and Jinius sandbox APIs, and the responses appear on the page. After the last slide the app stays usable (free play).

The acceptance reference for every screen is the prototype in [docs/reference/prototype](../../docs/reference/prototype/Main.dc.html). The spoken script and timings are in [docs/pitch/script.md](../../docs/pitch/script.md). Hard limit for the pitch: 4 minutes.

## The ten slides

| # | Id | Title | What it must show | Live data |
|---|---|---|---|---|
| 1 | `key` | Solar for everyone | Key icon, headline, three tiles: inclusion, efficiency, climate | none |
| 2 | `waste` | Wasted sun | Left: curtailment bars 2022–Jan–May 2026 (3.3, 13.4, 29, 47, 65%). Right: live solar chart with the grid-limit line, green below, red above; curtailed MWh, lost market value, extra CO₂ permits and tonnes for the last 24 h | history, `curtailed_24h_wh` |
| 3 | `fund` | Crowdfunding | Right: public project page (percent, raised, holders, status, last Bank of Cyprus API response, live purchase feed). Phone rises bottom-left on its home screen | `project`, `api.boc` |
| 4 | `night` | Pool and delivery | Left: battery pool, today's numbers, Ελένη's reserved energy, last Jinius API response. Right: four 24-hour charts. Phone rises in the centre in the Jinius-style app; a caption appears when it is put away | `pool`, `today`, `history`, `packs`, `api.jinius` |
| 5 | `ledger` | Ledger | What the battery earned so far, the central plan per container, proof on chain, three checks, provider modes | `income`, `audit`, `checks`, `providers` |
| 6 | `city` | Smart City (bonus) | Streetlights on only where needed: lights on now, load now, saved today, saved per year in MWh, € and t CO₂; latest Nokia reading with source and age | `city`, `api.nokia` |
| 7 | `grid` | Grid resilience (bonus) | A button triggers a grid failure; the screen darkens; batteries feed the grid; status and kWh delivered | `blackout` |
| 8 | `biz` | Business model | Money-flow graphic (investors → battery → buyers) and four market numbers | none |
| 9 | `road` | Roadmap | Seven milestones, static | none |
| 10 | `close` | The key to Cyprus | Closing line and three tiles | none |

Free play follows slide 10: a switcher in the bottom bar opens the phone, the project page, the pool, the ledger, and the business, Smart City and blackout panels.

## User stories

- **US1 P0 · Presenter runs the deck.** `‹` `›` and ten dots move between slides; the simulation never stops. Entering a slide with a time-of-day window fast-forwards the clock into it. Play, pause and 1×/4×/16× control the clock.
- **US2 P0 · Curtailment is visible.** The solar chart shows energy fed into the grid (green, below the 1.44 MW limit), curtailed energy (red, above it) and battery charging (sky blue). The battery charges only from energy above the limit.
- **US3 P0 · First investor, then the crowd.** The €1,000,000 project exists when slide 3 opens and waits at 0%. Ελένη invests from the phone; the server makes a Bank of Cyprus sandbox payment and records the contribution. Only then do simulated investors fill the goal, in about 4 seconds. At 100% the project goes live and ERC-1155 tokens are minted on the local chain.
- **US4 P0 · Packs and delivery.** Ελένη reserves an EnergyPass pack from the phone; the server calls the Jinius API and records the order. Simulated customers follow, up to 90 MWh a month per container. Deliveries against packs are their own band in the distribution chart and their own number.
- **US5 P0 · Ledger.** The ledger slide shows income computed from the committed steps, the audit records with their hash chain, the last anchor, and three checks that must read OK.
- **US6 P0 · Honest modes.** Every provider result on screen shows `LIVE SANDBOX` or `SIMULATED`. A failed or slow call shows an error on the phone and changes nothing else.
- **US7 P0 · Skipping ahead is safe.** Opening any slide after crowdfunding while the project is still funding completes the funding at once.
- **US8 P1 · Smart City reading.** The city slide shows one live Nokia IOC reading with source and age. It never changes the energy accounting.
- **US9 P1 · Admin project setup** in free play: category B or C, capacity 5–20 MWh, site; creates a new funding project.

## Functional requirements

| ID | Requirement | Acceptance |
|---|---|---|
| FR-01 | Server-side steps in PostgreSQL under a run lock | Two simultaneous advance requests commit each step once; `expected_index` mismatch returns 409 with the current state |
| FR-02 | Dispatch rules equal the reference | `EnergyX::Tick` reproduces every value in `docs/validation/vectors.json` |
| FR-03 | Charging only from energy above the grid limit | In every step `charge_in_wh ≤ excess_wh`; conservation check holds |
| FR-04 | Funding waits for the first phone contribution, then fills fast, never over the goal | Raised equals the goal exactly; no purchase after `live`; crowd needs at most 12 advance requests for €1M |
| FR-05 | Phone purchases call the provider from the server, idempotently | Same `event_key` twice produces one provider call and one contribution or order |
| FR-06 | Provider mode is recorded and shown | `provider_operations.mode` is `live` or `simulated`; the page shows it for the last operation of each provider |
| FR-07 | Audit hash chain and hourly anchor | Each record's hash covers the previous hash; verification detects a changed record |
| FR-08 | Mint on funding completion, once | One confirmed mint per holder; a retry mints nothing more |
| FR-09 | Live panels update after every advance without a page reload | Turbo Stream response replaces the ids in the web contract |
| FR-10 | The phone follows the motion contract and works by keyboard | See spec 002 |
| FR-11 | Everything works with all providers simulated and the chain off | Test suite and `energy_x:demo` pass with no credentials and no network |

## Out of scope for v0.6

The v0.5 allocation engine (customer lots, forecasts, holds, priority tiers), the double-entry EUR journal, payouts, refunds, maturity and redemption, remittance, the secondary market, the fund, solar-system projects, chart hover, JCC card checkout (packs cost €0 at reservation, so there is nothing to charge), and the 3D island view (a mount point and cue events exist; the scene comes from a separate build).

## Decisions taken in this revision (project owner to veto before T101 starts)

| ID | Decision |
|---|---|
| D1 | Phone motion is re-implemented from the timing values; no Tansu source is copied |
| D2 | `view_component` is added, pinned at install by T101 |
| D3 | No Action Cable. The presenting browser is the clock: it posts `advance` every 450 ms and receives Turbo Streams |
| D5 | Mock apps are named "BoC-style investing" and "Jinius-style market", marked as mock apps, without logos |
| D6 | The phone posts Turbo forms to Energy X; the server calls the Bank of Cyprus and Jinius APIs. The `/api/phone/v1` JSON layer of the earlier 002 draft is dropped |
| D7 | Packs cost €0 at reservation; energy used is rated at the market price. The prepaid `price_cents` of the earlier draft is dropped |
| D8 | The first investment is sent to Bank of Cyprus as one sandbox payment from a demo debtor account to a demo custody account |

## Success criteria

A person walks all ten slides in under 4 minutes on one machine: one phone investment with a Bank of Cyprus sandbox response on screen, the crowd fills the goal, tokens are minted on Anvil, one pack is reserved with a Jinius response on screen, the distribution chart shows the pack band, and the ledger checks read OK.
