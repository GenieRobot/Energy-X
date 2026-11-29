# Research and decisions · v0.6

| ID | Finding | Decision |
|---|---|---|
| R1 | The v0.5 plan needs 35–45 person-hours. The build window is under 3 hours. | Build only the defined demo. Supersede T001–T053 with T101–T133. |
| R2 | The project owner wants the simulation on the server if feasible. The v0.5 engine is not feasible in the window; the demo's rules are about 90 lines. | Server-side steps in PostgreSQL with the demo's rules, checked against a reference and vectors. |
| R3 | No Action Cable adapter is installed; adding one costs time and a dependency. | The presenting browser posts `advance` every 450 ms and gets Turbo Streams back. This is the demo's clock, not polling for news. |
| R4 | JavaScript and Ruby can differ in the last bit of `sin` and `exp`. | The scenario is frozen as integer tables (`scenario.json`), so the engine uses no floating point. |
| R5 | The Bank of Cyprus sandbox needs a one-time interactive consent (subscription) before payments. | A setup task does the consent once before the pitch; the live payment during the pitch needs no browser step. |
| R6 | The handoff documents contain no Jinius HTTP contract. The project owner holds the technical guide and credentials. | T114 transcribes the routes it uses from the guide into `docs/integrations/jinius.md` first, then implements only those. |
| R7 | Bank of Cyprus sandbox subscriptions carry a payment limit (the sample shows amount 5). An investment of €250 may be refused. | T113 requests a limit of at least €1,000 when creating the subscription and records what the sandbox grants. If lower, the phone amounts stay and the refusal is shown; the owner decides whether to scale the sandbox amount. |
| R8 | Packs cost €0 at reservation. | JCC card checkout has nothing to charge in this demo and is deferred. |
| R9 | The 3D island view is built elsewhere and is not ready. | Background slot with three images plus `twin:cue` events; T133 mounts the scene when delivered. |
| R10 | Tokens that pay out project revenue would likely be financial instruments under EU rules (not legal advice). | The pitch says a launch needs a licensed partner; the roadmap lists licences. No change to the build. |
