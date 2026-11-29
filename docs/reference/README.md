# Reference files and how to port from them

## The prototype: `prototype/Main.dc.html`

This is the working demo as approved by the project owner. It is one file: styles in `<helmet><style>`, markup between `<x-dc>` and `</x-dc>`, logic in the `class Component` script. Port screens from it; do not redesign. Its simulation and its API calls run in the browser; in the Rails app they run on the server.

| In the prototype | In the Rails app |
|---|---|
| `{{name}}` / `{{a.b}}` | `<%= … %>` from the snapshot, through the display helpers |
| `<sc-for list="{{xs}}" as="x">` | `<% xs.each do |x| %>` |
| `<sc-if value="{{flag}}">` | `<% if flag %>` |
| `onClick="{{handler}}"` | a form (`button_to`) for server actions, or `data-action="controller#method"` for client-only actions |
| `style="opacity:{{op.fund}};pointer-events:{{pe.fund}}"` | drop it; slide visibility is CSS from `data-deck-slide-value` (web contract) |
| `renderVals()` | `EnergyX::ReadModel` (data) and the component classes (formatting) |
| `run()`, `packReq`, `lightReq` | `EnergyX::Tick` via `sim_reference.py` |
| `fund`, `investor`, `buy`, `finishFunding` | `EnergyX::Funding` |
| `packCrowd`, `phoneOrder` | `EnergyX::Packs`, `Phone::OrdersController` |
| `phoneInvest` | `Phone::PaymentsController` + `EnergyX::Providers::Boc` |
| `record`, `sha` | `EnergyX::Audit` (SHA-256 from Ruby's `Digest`) |
| `blackoutStep`, `triggerFault` | `EnergyX::Blackout` |
| `chart()` | `EnergyX::ChartPath` (T118) |
| `cues()` | the slide table in the web contract, in `DeckComponent` |
| `.hx`, `.gl`, `.fd`, `.ph*` CSS | `app/assets/stylesheets/energy_x.css` (T101), copied as is |

Keep exactly: all copy, colours, sizes, the 1600 × 900 stage, class names `hx gl fd`, the phone geometry and keyframes. The stage scales to the window with one CSS transform on `#demo` (T127).

Differences from the prototype that are intended:

- No requests are booked as unmet while no container is live.
- The solar-system asset type and chart hover are not built.
- API result lines show `LIVE SANDBOX` or `SIMULATED` according to the real mode instead of always `SIMULATED`.
- The "3D cue" text is gone from the screen; cues are events for the 3D scene.

## Other files

| File | Copied to | By |
|---|---|---|
| `scenario.json` | `config/energy_x/scenario.json` | T101 |
| `plan.json`, `names.json`, `offers.json` | `config/energy_x/` | T101 |
| `snapshot.fixture.json` | `test/fixtures/files/energy_x/snapshot.json` | T101 |
| `../validation/vectors.json` | `test/fixtures/files/energy_x/vectors.json` | T101 |
| `energy-x-logo.svg` | `app/assets/images/energy-x-logo.svg` (fill `#F4F8FA`, shown 140 × 30, viewBox `30 224 758 162`) | T116 |
| `sim_reference.py` | stays in docs; run `python3 docs/reference/sim_reference.py docs/reference/scenario.json` to regenerate the vectors | — |
