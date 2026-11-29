# Package report · v0.6 · 2026-11-29

Checked while assembling this bundle:

| Check | Result |
|---|---|
| Reference simulation (`python3 sim_reference.py scenario.json`) reproduces `v1`–`v5` and the city value of `vectors.json` | Yes. Day totals match the approved prototype: charged in 5.00 MWh, curtailed 7.46 MWh, streetlights 0.72 MWh, packs 3.00 MWh, grid export 0.78 MWh per full day; Ελένη 136,140 Wh left after three days |
| `prng` and `v6_income` vectors (not printed by the reference script) | Recomputed separately from the mulberry32 definition and the finance formulas; equal |
| Reference invariants | Conservation and entitlement assertions pass inside the script |
| Scenario tables | Generated once from the prototype's formulas; daily output 27,492,136 Wh, above the limit 12,455,010 Wh (45.3%) |
| Every issue's dependencies exist and the graph has no cycle | Checked by script |
| Every issue's owned paths are unique to it | Checked by script |
| Links between files in the bundle resolve | Checked by script |

Not checked, and why:

| Item | Reason |
|---|---|
| Any Ruby, Rails or Solidity code | None exists in this bundle; it specifies the build |
| Bank of Cyprus, Jinius, Nokia calls | No credentials or network here; the Jinius routes are not in any document in the bundle |
| The Rails skeleton's exact gem versions | The skeleton was not provided; T101 records them |
| Whether three hours suffice | Not shown. The critical path's time boxes add up to exactly 180 minutes before the rehearsal issue (T131, +20), with no merge time; see the plan. It has not been rehearsed |
