# Integrations · v0.6

| Provider | Used for | Document | Issue |
|---|---|---|---|
| Bank of Cyprus PSD2 sandbox | The first investment: one payment from a demo debtor account to a demo custody account | [boc.md](boc.md) | T112, T113 |
| Jinius | Reserving an EnergyPass pack | [jinius.md](jinius.md) | T114 |
| Nokia IOC (Smart Nicosia) | One live reading on the Smart City slide | [nokia.md](nokia.md) | T115 |
| Open-Meteo (open data) | Real weather and solar irradiance for Nicosia on the Wasted sun slide, display only | [open-meteo.md](open-meteo.md) | — |
| Anvil (local EVM) | ERC-1155 mint at funding, hourly anchor | [chain.md](chain.md) | T109, T110, T129 |
| JCC | Deferred: packs cost €0 at reservation | [jinius.md](jinius.md#jcc) | — |

Common rules (T111): every call goes through `EnergyX::Providers::Operation.run`, which stores one `provider_operations` row per `event_key`. Mode is `live` only when the provider's mode variable says so and its required variables are present; otherwise `simulated`. A simulated result has `http_status` 201, a reference such as `sim-pay-000001`, and `mode: "simulated"`. A live failure is stored with status `failed` or `unknown` and shown; it is never replaced by a simulated success. Hosts are allowlisted, redirects refused, timeouts 3 s connect and 8 s read. Logs carry provider, action, status and latency only.

[operations.json](operations.json) is the unchanged inventory of documented operations from the organizer's files.
