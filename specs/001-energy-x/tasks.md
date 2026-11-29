# Tasks: Energy X v0.6

One task is one GitHub issue (`spec-kit taskstoissues`). Issue bodies are in [`issues/`](../../issues/). `[P]` means it can run in parallel with the other tasks of its wave.

## Wave 1 · Start at minute 0

- [ ] T101 [P] [P0] [Foundation: schema, routes, config, styles, shared helpers](../../issues/t101-foundation-schema-routes-config-styles-shared-he.md) · opus · 25 min · after nothing
- [ ] T102 [P] [P0] [Dispatch engine: EnergyX::Tick](../../issues/t102-dispatch-engine-energyx-tick.md) · sonnet · 35 min · after nothing
- [ ] T109 [P] [P0] [Contract: EnergyXLedger on Anvil](../../issues/t109-contract-energyxledger-on-anvil.md) · sonnet · 25 min · after nothing

## Wave 2 · After the foundation

- [ ] T104 [P] [P0] [Audit hash chain and hourly anchor](../../issues/t104-audit-hash-chain-and-hourly-anchor.md) · haiku · 20 min · after T101
- [ ] T107 [P] [P0] [Income statement](../../issues/t107-income-statement.md) · haiku · 15 min · after T101
- [ ] T110 [P] [P0] [Chain client over JSON-RPC](../../issues/t110-chain-client-over-json-rpc.md) · sonnet · 30 min · after T101, T109
- [ ] T111 [P] [P0] [Provider base: result, operation record, HTTP, simulated mode](../../issues/t111-provider-base-result-operation-record-http-simul.md) · sonnet · 20 min · after T101
- [ ] T116 [P] [P0] [Top bar: HudComponent and logo](../../issues/t116-top-bar-hudcomponent-and-logo.md) · haiku · 20 min · after T101
- [ ] T117 [P] [P0] [Pool column: PoolComponent](../../issues/t117-pool-column-poolcomponent.md) · haiku · 25 min · after T101
- [ ] T118 [P] [P0] [24-hour charts: ChartsComponent and ChartPath](../../issues/t118-24-hour-charts-chartscomponent-and-chartpath.md) · sonnet · 30 min · after T101
- [ ] T119 [P] [P0] [Static slides: key, business, roadmap, close](../../issues/t119-static-slides-key-business-roadmap-close.md) · haiku · 25 min · after T101
- [ ] T121 [P] [P0] [Slide 3: ProjectPageComponent](../../issues/t121-slide-3-projectpagecomponent.md) · haiku · 25 min · after T101
- [ ] T122 [P] [P0] [Slide 5: LedgerSlideComponent](../../issues/t122-slide-5-ledgerslidecomponent.md) · haiku · 25 min · after T101
- [ ] T123 [P] [P0] [Slides 6 and 7: city and grid](../../issues/t123-slides-6-and-7-city-and-grid.md) · haiku · 25 min · after T101
- [ ] T124 [P] [P0] [Deck: slides, bottom bar, cues, free play](../../issues/t124-deck-slides-bottom-bar-cues-free-play.md) · sonnet · 30 min · after T101
- [ ] T125 [P] [P0] [Phone shell and motion](../../issues/t125-phone-shell-and-motion.md) · sonnet · 30 min · after T101
- [ ] T126 [P] [P0] [Phone screens: home, BoC-style, Jinius-style](../../issues/t126-phone-screens.md) · haiku · 30 min · after T101

## Wave 3 · Run engine, funding, packs, adapters

- [ ] T103 [P] [P0] [Run advance, seed and blackout](../../issues/t103-run-advance-seed-and-blackout.md) · sonnet · 35 min · after T101, T102, T104
- [ ] T105 [P] [P0] [Funding: project, contributions, crowd](../../issues/t105-funding-project-contributions-crowd.md) · sonnet · 30 min · after T101, T104
- [ ] T106 [P] [P0] [Packs: offers, orders, crowd reservations](../../issues/t106-packs-offers-orders-crowd-reservations.md) · haiku · 25 min · after T101, T104
- [ ] T112 [P] [P0] [Bank of Cyprus adapter: sandbox payment](../../issues/t112-bank-of-cyprus-adapter-sandbox-payment.md) · opus · 40 min · after T111
- [ ] T114 [P] [P0] [Jinius adapter from the technical guide](../../issues/t114-jinius-adapter-from-the-technical-guide.md) · opus · 40 min · after T111
- [ ] T115 [P] [P1] [Nokia IOC adapter: one live reading](../../issues/t115-nokia-ioc-adapter-one-live-reading.md) · sonnet · 25 min · after T111
- [ ] T120 [P] [P0] [Slide 2: WasteSlideComponent](../../issues/t120-slide-2-wasteslidecomponent.md) · haiku · 25 min · after T101, T118

## Wave 4 · Read model, chain wiring, bank consent

- [ ] T108 [P] [P0] [Read model: the snapshot](../../issues/t108-read-model-the-snapshot.md) · sonnet · 30 min · after T101, T103, T105, T106, T107, T104
- [ ] T113 [P] [P0] [Bank of Cyprus consent setup and live check](../../issues/t113-bank-of-cyprus-consent-setup-and-live-check.md) · sonnet · 25 min · after T112
- [ ] T129 [P] [P0] [Chain wiring: mint on funding, anchor each hour](../../issues/t129-chain-wiring-mint-on-funding-anchor-each-hour.md) · sonnet · 25 min · after T110, T103, T105, T104

## Wave 5 · Page and phone endpoints

- [ ] T127 [P] [P0] [Demo page, run endpoints and clock](../../issues/t127-demo-page-run-endpoints-and-clock.md) · opus · 40 min · after T103, T108, T116, T117, T118, T119, T120, T121, T122, T123, T124, T125, T126
- [ ] T128 [P] [P0] [Phone endpoints: payment and order](../../issues/t128-phone-endpoints.md) · sonnet · 30 min · after T105, T106, T108, T112, T114, T125, T126

## Wave 6 · Golden demo

- [ ] T130 [P0] [Golden demo: scripted run and walkthrough test](../../issues/t130-golden-demo-scripted-run-and-walkthrough-test.md) · opus · 30 min · after T127, T128, T129

## Wave 7 · Live check and rehearsal

- [ ] T131 [P0] [Live verification and rehearsal](../../issues/t131-live-verification-and-rehearsal.md) · sonnet · 20 min · after T130, T113

## Wave 8 · P1, only if time remains

- [ ] T132 [P] [P1] [Admin: new project panel in free play](../../issues/t132-admin-new-project-panel-in-free-play.md) · sonnet · 30 min · after T127
- [ ] T133 [P] [P1] [Mount the 3D island view](../../issues/t133-mount-the-3d-island-view.md) · sonnet · 30 min · after T127

P0 agent time summed: 830 minutes across 30 issues. Elapsed time depends on how many workers run in parallel; see [plan](plan.md).
