# Rehearsal record

Date: 2026-11-29, about 13:30 EET · commit `39f8bc5` on `develop` · demo machine, database slug `demo`.

## Automated

| Check | Result |
|---|---|
| `bin/rails test` | 210 runs, 0 failures |
| `bin/rails test:system` | 12 runs, 0 failures (one failure in five runs right after a merge, not reproduced; treated as a timing flake) |
| `bin/rails energy_x:demo` | all 9 steps passed |

## Walked in a browser (headless Chrome against the running server, real clicks, screenshot per step)

| Check | Result |
|---|---|
| Slide 2 | Green below the dashed limit, red above; four numbers for the last 24 h (12.46 MWh curtailed) |
| Slide 3 | Bar waits at 0%; after Invest €250 the Bank of Cyprus line shows 201, the payment reference and `SIMULATED`; bar reaches 100% with 23 holders; status "Funded" |
| Slide 4 | Phone in the Jinius-style app; after Reserve the Jinius box shows the response and `SIMULATED`; 401 customers, 90 MWh a month; pack band in the distribution chart |
| Slide 5 | Three checks read OK; hourly anchors listed |
| Slide 7 | "SUPPLY RESTORED" shown. When triggered in the morning with an empty pool it reads 0 kWh; trigger it in the evening window |
| Free play | Switcher readable, nothing overlapping, ledger line hidden |
| Chain | Anvil running, contract deployed, mode `live`: 23 mints and 221 anchors confirmed in `chain_ops` |

## Provider modes at this rehearsal

| Provider | Mode | Why |
|---|---|---|
| Bank of Cyprus | simulated | Live token, sign and initiate verified (see `boc-sandbox.md`); execute not yet verified, it needs the owner's approval in a browser |
| Jinius | simulated | No technical guide, no credentials |
| Nokia IOC | simulated | No credentials |
| Chain (Anvil) | live | Local node |

## Not done

- Timing of the ten slides against the 4:00 limit with the script: not measured by a person.
- Fallback check (switch one provider to simulated and reload): every provider already ran simulated.
- `git grep` for the Bank of Cyprus client id in the repository: no match.
