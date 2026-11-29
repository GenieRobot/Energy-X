# Energy X

Solar for people without a roof. Renters co-finance battery containers next to solar parks; the batteries store solar energy that Cyprus would otherwise curtail and deliver it in the evening.

Built for the Bank of Cyprus Fintech Hackathon 7.0 (Nicosia, 27–29 November 2026) by Efi Kalmpourtzi and Daniel Badde.

**Live demo:** https://energy-x.plai.cx (read-only for visitors; the presenter drives it)

## What the demo shows

One web app is both the pitch and the product demo: ten slides over a running simulation of one 5 MWh battery container, and a phone with two mock apps.

| Slide | What happens |
|---|---|
| 1 Solar for everyone | The problem: a key to a home, but no roof |
| 2 Wasted sun | Curtailment in Cyprus and the last 24 hours of the simulated solar park, with the real weather in Nicosia |
| 3 Crowdfunding | A tap on the phone pays through the Bank of Cyprus sandbox; the project fills and ERC-1155 project tokens are minted |
| 4 Pool and delivery | Reserving an energy pack creates a document in the Jinius integration environment; the pool and the 24-hour charts update |
| 5 Ledger | Income statement, hourly audit anchors on chain, conservation checks |
| 6 Smart City | Nicosia streetlights supplied from storage |
| 7 Grid resilience | A simulated grid failure; the battery restores supply |
| 8–10 | Business model, roadmap, close |

After slide 10 the app stays in free play: every panel can be opened, and a new project can be launched from the admin panel.

## Integrations

Every result on screen carries its mode: `LIVE SANDBOX` or `SIMULATED`. A provider that is not configured falls back to simulated, visibly; a live failure is shown as a failure and never replaced by a simulated success.

| Provider | Used for | Status on 29 Nov 2026 |
|---|---|---|
| Bank of Cyprus PSD2 sandbox | Investment payment: token, signing, initiate, execute | Live. Each payment needs a bank approval, which is done ahead of the demo; see [docs/integrations/boc.md](docs/integrations/boc.md) |
| Jinius integration API | Energy pack reservation as a Jinius invoice (`POST /v3/invoices`) | Live; see [docs/integrations/jinius.md](docs/integrations/jinius.md) |
| Open-Meteo | Current weather and solar irradiance for Nicosia | Live, no key needed. Weather data by Open-Meteo.com |
| Local EVM (Anvil) | ERC-1155 mint at funding, hourly anchor of the ledger | Live on a local chain |
| Nokia IOC (Smart Nicosia) | One sensor reading on the Smart City slide | Built from the documented operations; simulated, because we had no credentials |

The solar curve, the streetlight demand and the price index are modelled tables, labelled as modelled on screen. People and money are fictional; accounts are sandbox accounts.

## How it is built

- Ruby on Rails 8.1, PostgreSQL 18.7, Hotwire (Turbo Streams, Stimulus), ViewComponent. No Node, no frontend framework.
- The simulation runs on the server in 15-minute steps with integer Wh and cents. The dispatch engine (`app/services/energy_x/tick.rb`) is checked against golden vectors.
- PostgreSQL is authoritative for energy and money. The chain holds only the project tokens and an hourly digest of the ledger (`chain/src/EnergyXLedger.sol`, Foundry).
- Every provider call goes through `EnergyX::Providers::Operation`, which stores one row per idempotency key.
- A Three.js scene of the island (`vendor/javascript/twin/scene.js`) follows the simulated time of day and the battery state; it is switched on with `ENERGY_X_TWIN=3d` or `?twin=3d` and falls back to images without WebGL.

Specifications, contracts and the issue bodies the app was built from are in [specs/](specs/), [docs/](docs/) and [issues/](issues/).

## Run it locally

Requirements: Ruby 3.4.13 (see `mise.toml`), PostgreSQL 18.7, and Foundry for the optional chain.

```sh
export ENERGY_X_DB_SLUG=demo            # database energy_x_demo_development
export PGHOST=127.0.0.1 PGPORT=5432 PGUSER=<your postgres user>
bundle install
bin/rails db:prepare db:seed
bin/rails server -b 127.0.0.1 -p 3000   # http://127.0.0.1:3000
```

Without further configuration every provider is simulated and the chain is off. To switch integrations on, copy `.env.example` to `.env.local` (never committed) and fill in the values; the variables are described in [specs/001-energy-x/quickstart.md](specs/001-energy-x/quickstart.md).

Optional chain:

```sh
anvil --host 127.0.0.1 --port 8545 --chain-id 31337 &
CHAIN_RPC_URL=http://127.0.0.1:8545 CHAIN_FROM=<first anvil account> bin/rails energy_x:chain:deploy
```

## Checks

```sh
bin/rails test            # unit and request tests
bin/rails test:system     # browser tests (headless Chrome)
bin/rails energy_x:demo   # scripted walk-through of the demo, all providers simulated
```

Useful tasks: `energy_x:boc:prepare[euros]`, `energy_x:boc:confirm[...]`, `energy_x:boc:status` (bank payments), `energy_x:jinius:status` (our Jinius documents), `energy_x:jinius:callbacks` (received callbacks).

## Deployment

The public demo runs from the `Dockerfile` in this repository behind a TLS proxy, with its own PostgreSQL and Anvil containers. Setting `ENERGY_X_PRESENTER_KEY` makes the site read-only for everyone except the browser that opened it once with `?key=<that key>`.
