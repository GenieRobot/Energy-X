# Acceptance and demo runbook · v0.6

## Automated (T130)

`bin/rails energy_x:demo` runs with every provider simulated and the chain off, and fails on the first mismatch:

1. Seed. Step index 192, no project, curtailed over the last 24 h is 12,455,010 Wh.
2. Create the demo project. Advance 20 beats: raised stays 0 (the crowd waits).
3. Phone payment €250, simulated. One `provider_operations` row, one contribution, project `seeded`. The same `event_key` again: still one of each.
4. Advance beats until `live`: at most 12 beats; raised is exactly 100,000,000 cents; one audit record `Mint`; `units` is 1; a €250 payment now succeeds: raised stays 100,000,000 cents, Ελένη's tokens rise by 250 and the crowd allocation shrinks by €250.
5. Advance two days. Each closed day after the first: charged in 5,000,009 Wh, curtailed 7,455,001 Wh.
6. Phone order `pkg-home-150kwh`, simulated. Ελένη's entitlement is 150,000 Wh. Advance beats until reserved Wh is 90,000,000 (at most 12 beats).
7. Advance three days. Checks: conservation, entitlement and hash chain all true; packs delivered on a full day is 3,000,004 Wh.
8. Blackout: trigger, 6 beats of fault with no step, then support; `support_wh > 0`; phase returns to `none`.
9. Snapshot keys equal the keys of the fixture.

The system test (`test/system/demo_walkthrough_test.rb`, T130) opens `/`, steps through the ten slides with `›`, taps BoC → Invest, waits for 100%, taps Reserve on slide 4, and asserts the visible texts listed in the issue.

## By hand before the pitch (T131)

| Check | Expected |
|---|---|
| `.env.local` modes | `live` for the providers that passed their verification; others `simulated` |
| Anvil running, contract deployed | Ledger slide shows mint and anchor transactions, not "chain: pending" |
| Slide 2 | Green below the dashed limit, red above; four numbers for the last 24 h |
| Slide 3 | Bar waits at 0%; after Invest the Bank of Cyprus line shows route, 201, payment reference and `LIVE SANDBOX`; bar fills in about 4 s; status "Funded" |
| Slide 4 | Phone in the Jinius-style app; after Reserve the Jinius box shows the response and mode; customers count climbs; the blue pack band appears in the distribution chart in the evening |
| Slide 5 | Three checks read OK |
| Slide 7 | Screen darkens, then "SUPPLY RESTORED" with kWh |
| Timing | Ten slides in under 4:00 with the script |
| Fallback | Set one provider's mode to `simulated`, reload: the demo still runs and the badge says `SIMULATED` |
| Secrets | `git grep` for the client id finds nothing; logs show no tokens |

Record the results, with date and commit SHA, in `docs/validation/rehearsal.md`.
