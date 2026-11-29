# Quickstart · v0.6

## Before the build starts (project owner, 10 minutes)

1. Put the three concept-art images at `app/assets/images/twin/day.jpg`, `close.jpg`, `night.jpg`.
2. Put the Jinius technical guide at `docs/integrations/source/jinius-technical-guide.pdf` (the folder is git-ignored). T114 cannot go live without it.
3. Copy `.env.example` (created by T101) to `.env.local` and fill in the Bank of Cyprus, Jinius and Nokia values you hold. Leave a provider's mode at `simulated` until its issue is merged.
4. Install Foundry (`anvil`, `forge`, `cast`) on the demo machine.

## Per worker

```sh
git fetch origin && git worktree add -b feature/T102-tick ../energy-x-t102 origin/develop
cd ../energy-x-t102
export ENERGY_X_DB_SLUG=t102        # databases energy_x_t102_development / _test
mise install && mise exec -- bundle install
RAILS_ENV=test mise exec -- bin/rails db:prepare
mise exec -- bin/rails test test/services/energy_x/tick_test.rb   # your issue's command only
```

`config/database.yml` (T101) derives both database names from `ENERGY_X_DB_SLUG` and refuses to boot in development or test without it. Tests never need `.env.local`, network or Anvil.

## Running the demo

```sh
export ENERGY_X_DB_SLUG=demo
bin/rails db:prepare db:seed
anvil --host 127.0.0.1 --port 8545 --chain-id 31337 &      # optional; without it the chain shows "pending"
bin/rails energy_x:chain:deploy                             # writes CHAIN_CONTRACT to .env.local
bin/rails energy_x:boc:connect                              # once, opens the sandbox consent; stores the subscription
bin/rails server -b 127.0.0.1 -p 3000
bin/rails energy_x:demo                                     # scripted walk-through, all providers simulated
```

## Configuration (`.env.local`, never committed)

| Variable | Meaning |
|---|---|
| `ENERGY_X_BOC_MODE`, `ENERGY_X_JINIUS_MODE`, `ENERGY_X_NOKIA_MODE` | `live` or `simulated` (default) |
| `ENERGY_X_CHAIN_MODE` | `live` or `off` (default) |
| `BOC_BASE_URL`, `BOC_SIGN_URL`, `BOC_CLIENT_ID`, `BOC_CLIENT_SECRET`, `BOC_TPP_ID`, `BOC_SUBSCRIPTION_ID`, `BOC_DEBTOR_ACCOUNT`, `BOC_CREDITOR_ACCOUNT`, `BOC_AUTH_CODE` | See [docs/integrations/boc.md](../../docs/integrations/boc.md) |
| `JINIUS_BASE_URL`, `JINIUS_CLIENT_ID`, `JINIUS_CLIENT_SECRET` | Names fixed here; further ones are added by T114 from the guide |
| `NOKIA_BASE_URL`, `NOKIA_USERNAME`, `NOKIA_PASSWORD`, `NOKIA_ENTITY_TYPE`, `NOKIA_ENTITY_NAME`, `NOKIA_KEYS` | See [docs/integrations/nokia.md](../../docs/integrations/nokia.md) |
| `CHAIN_RPC_URL`, `CHAIN_FROM`, `CHAIN_CONTRACT` | Anvil endpoint, sender account, deployed contract |
