# Energy X Constitution

Version 2.0.0 · 2026-11-29 · replaces 1.0.0 (2026-11-27)

**Why 2.0.0.** The demo is now defined: a 10-slide pitch app with a phone overlay, built in under 3 hours. Version 1.0.0 planned 35–45 hours. This version keeps the principles and cuts the scope to what the demo shows. Compatibility: nothing from 1.0.0 was built beyond a Rails skeleton, so there is no migration.

1. **Build the demo that is defined.** The storyboard ([docs/pitch/script.md](../../docs/pitch/script.md)) and the prototype ([docs/reference/prototype/Main.dc.html](../../docs/reference/prototype/Main.dc.html)) are the acceptance reference for screens, copy and behaviour. Land each slice with observable behaviour and its test. No stubs, no TODOs, no dead code.
2. **Server-side simulation, simple rules.** PostgreSQL is authoritative for the simulation, purchases, pack orders, provider operations and the audit log. The dispatch rules are those of the demo ([docs/algorithms/dispatch.md](../../docs/algorithms/dispatch.md)), not the v0.5 allocation engine. The v0.5 engine (per-customer lots, forecasts, holds, priorities) and the double-entry EUR journal are deferred.
3. **Integers and conservation.** One step is 15 minutes. Use integer Wh, cents and micro-euro. `stored = Σgain − Σdelivered` holds after every step. The Ruby engine reproduces [docs/validation/vectors.json](../../docs/validation/vectors.json) exactly.
4. **Real provider calls, honestly labelled.** Phone purchases call the Bank of Cyprus and Jinius sandbox APIs from the server. Every result shown on screen carries its mode: `LIVE SANDBOX` or `SIMULATED`. A provider that is unreachable or not configured falls back to simulated, visibly. Use only documented provider operations. Credentials live in `.env.local` and never in code, logs, fixtures or test output.
5. **Blockchain scope.** One local chain (Anvil). ERC-1155 project tokens are minted when a project is fully funded. An hourly digest of the ledger events is anchored. Nothing else is on chain.
6. **Small stack.** Rails monolith, PostgreSQL 18.7, Hotwire (Turbo Streams, Stimulus), ViewComponent, Foundry. No Redis, no Action Cable, no Node, no frontend framework. A new dependency needs a documented reason and coordinator approval.
7. **Demo boundaries.** Fictional people and money, sandbox accounts, local chain. The mock phone apps are labelled as mock apps and use no bank or Jinius logos. The prototype demonstrates no regulated custody, real investment, assured yield or partner commitment.
8. **Workflow.** One issue, one agent, one feature branch, one worktree. Tests first. Scoped tests only. Out-of-scope work becomes a new issue. The coordinator validates, merges in dependency order and closes. Details: [COORDINATOR.md](../../COORDINATOR.md), [WORKER.md](../../WORKER.md).
9. **Amendments** need project-owner approval, a new version and a note on compatibility.
