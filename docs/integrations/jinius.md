# Jinius · reserving an EnergyPass pack

## Status

The handoff documents contain no Jinius HTTP contract: no routes, authentication or payloads. The project owner holds the technical guide and credentials. T114 was to start from `docs/integrations/source/jinius-technical-guide.pdf` and writing the section below. The guide was not available to T114 and no credentials exist, so the contract table below is unfilled and only the simulated path is implemented. In `live` mode the adapter makes no call and returns a `failed` result with the error `Jinius live contract not documented: no technical guide supplied`; it never fakes success and invents no endpoints. Nothing may be implemented that the guide does not document.

## Contract used by Energy X (T114 fills this in from the guide)

| Item | Value |
|---|---|
| Base URL and environment | _from the guide_ |
| Authentication (token route, grant, headers) | _from the guide_ |
| Operation that represents a pack reservation (order, invoice or the nearest documented create operation) | _from the guide; state why it was chosen_ |
| Request fields and how Energy X fills them (customer, pack name, kWh, reference, amount 0) | _from the guide_ |
| Success and failure responses; the field used as reference | _from the guide_ |

If the guide documents no operation that fits, T114 implements the simulated path only, leaves `ENERGY_X_JINIUS_MODE=simulated`, and reports that to the coordinator. The page then shows `SIMULATED` next to the Jinius response.

## How the demo uses it

`EnergyX::Providers::Jinius.order(offer:, customer:, reference:)` is called when Ελένη taps **Reserve**. Offers are in `config/energy_x/offers.json`. The phone and the pool column show the route, the HTTP status, the returned reference and the mode. Until the route is known the route label is `POST order`.

## JCC

Deferred. In the defined demo a pack costs €0 at reservation and energy is rated when used, so there is no card payment to make. The documented hosted checkout (`register.do`, `getOrderStatusExtended.do`, test base `https://gateway-test.jcc.com.cy/payment/rest/`) remains the route for a later prepaid or top-up product. Never accept card fields locally.
