# Energy X specification bundle · v0.6

Import the archive at the repository root, including `.specify`. The repository already holds a Rails skeleton; this bundle adds specifications, contracts, reference files and 33 issue bodies.

**What v0.6 is.** The demo is defined, and the build window is under 3 hours. v0.6 specifies exactly that demo: a 10-slide pitch app over a running simulation, a phone overlay with two mock apps, real sandbox calls to Bank of Cyprus and Jinius, a local chain, and PostgreSQL. The v0.5 plan (34 issues, 35–45 hours) is superseded; its issue bodies are kept under [issues/deferred-v0.5](issues/deferred-v0.5/INDEX.md).

**Start here**

1. [Constitution 2.0.0](.specify/memory/constitution.md)
2. [Feature spec](specs/001-energy-x/spec.md) · [plan](specs/001-energy-x/plan.md) · [task queue](specs/001-energy-x/tasks.md)
3. Contracts: [web](specs/001-energy-x/contracts/web.md) · [snapshot](specs/001-energy-x/contracts/snapshot.md) · [services](specs/001-energy-x/contracts/services.md) · [data model](specs/001-energy-x/data-model.md)
4. [Phone overlay spec](specs/002-phone-overlay/spec.md)
5. [Demo runbook](docs/validation/demo.md) · [pitch script](docs/pitch/script.md)

**Reference files (copy, don't retype)**

| File | Use |
|---|---|
| [docs/reference/prototype/Main.dc.html](docs/reference/prototype/Main.dc.html) | The working demo prototype: all markup, styles, copy and logic. Port from it. [How to read it](docs/reference/README.md) |
| [docs/reference/sim_reference.py](docs/reference/sim_reference.py) | Integer reference of the dispatch rules. The Ruby engine is a line-by-line port |
| [docs/reference/scenario.json](docs/reference/scenario.json) | 96-step tables: solar output, streetlight request, price, pack weight |
| [docs/validation/vectors.json](docs/validation/vectors.json) | Golden vectors printed by the reference |
| [docs/reference/snapshot.fixture.json](docs/reference/snapshot.fixture.json) | Example snapshot every component renders from |
| `names.json`, `offers.json`, `plan.json`, `energy-x-logo.svg` in [docs/reference](docs/reference/) | Seed data and the logo |

**Not in this bundle:** the three concept-art background images, the Jinius technical guide, and any credentials. See [quickstart](specs/001-energy-x/quickstart.md).

Checks performed on this bundle: [package report](docs/validation/package-report.md).
