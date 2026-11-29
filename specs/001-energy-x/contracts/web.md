# Web contract · routes, ids, data attributes

Owner of `config/routes.rb`: T101. All non-GET routes respond with `text/vnd.turbo-stream.html`.

## Routes

| Method and route | Controller#action | Params | Result |
|---|---|---|---|
| GET `/` | `demo#show` | — | Full page |
| POST `/run/advance` | `runs#advance` | `steps` 0–16, `expected_index` | 200 streams for all live ids. 409 with the same streams when `expected_index` is stale |
| POST `/run/reset` | `runs#reset` | — | Resets to the seeded run; streams |
| POST `/run/blackout` | `runs#blackout` | — | Starts a grid fault if none is running; streams |
| POST `/run/finish_funding` | `runs#finish_funding` | — | Completes funding of the focus project; streams |
| POST `/phone/boc/payments` | `phone/payments#create` | `amount_eur` (50, 250 or 1000), `event_key` | Streams: `phone-boc-result`, `phone-log`, `project-page`, `status-line` |
| POST `/phone/jinius/orders` | `phone/orders#create` | `offer_id`, `event_key` | Streams: `phone-jinius-offers`, `phone-log`, `pool`, `status-line` |
| POST `/admin/projects` (P1) | `admin/projects#create` | `category`, `capacity_mwh`, `site` | Streams: `project-page`, `status-line` |
| GET `/up` | Rails health | — | 200 |

Use `turbo_stream.replace id, method: :morph` when turbo-rails ≥ 2.0, else plain `replace`. T101 records which applies.

## Stream targets (fixed ids)

| Id | Component | In advance streams |
|---|---|---|
| `hud` | `HudComponent` | yes |
| `pool` | `PoolComponent` | yes |
| `charts` | `ChartsComponent` | yes |
| `waste-live` | `WasteSlideComponent` (its live half) | yes |
| `project-page` | `ProjectPageComponent` | yes |
| `ledger` | `LedgerSlideComponent` | yes |
| `city` | `CitySlideComponent` | yes |
| `grid` | `GridSlideComponent` | yes |
| `status-line` | `StatusLineComponent` | yes |
| `phone-boc-progress` | inside `Phone::BocScreenComponent` | yes |
| `phone-boc-result`, `phone-jinius-offers`, `phone-log` | phone screens | only from phone routes |

Every component above takes `snapshot:` (an `EnergyX::Snapshot`) and renders one root element with that id. Static slide components (`KeySlideComponent`, `BusinessSlideComponent`, `RoadmapSlideComponent`, `CloseSlideComponent`, the left half of the waste slide) take no arguments.

## Page structure (owned by T127; shown here so components fit)

```html
<main id="demo" data-controller="deck clock phone" data-deck-slide-value="1" data-deck-mode-value="story"
      data-clock-url-value="/run/advance" data-clock-index-value="192" data-has-battery="false">
  <div id="twin" data-deck-target="twin"><!-- three <img>: day, close, night --></div>
  <header class="topbar hx gl"> <%= render HudComponent %> <!-- static clock controls --> </header>
  <section data-slide="key">…</section> … one section per slide id …
  <%= render PhoneComponent %>
  <footer class="bottombar hx gl"> <%= render StatusLineComponent %> <!-- deck nav, dots, free-play switcher --> </footer>
</main>
```

- Slide visibility is CSS only: `#demo[data-deck-slide-value="3"] [data-slide="fund"]{opacity:1;pointer-events:auto}`. The stylesheet (T101) generates these rules for the ten ids in order: `key waste fund night ledger city grid biz road close`.
- `#pool` and `#charts` are visible on slide 4 and in free play with no panel or the pool panel, and only when `data-has-battery="true"`.
- In free play `data-deck-mode-value="free"` and `data-deck-panel-value` names the open panel (`fund`, `pool`, `ledger`, `biz`, `city`, `grid`, `build` or empty).

## Data attributes other issues rely on

| Attribute | Set by | Read by |
|---|---|---|
| `data-clock-index-value` on `#demo` | every advance response (`HudComponent` carries `data-step-index`; clock copies it) | clock |
| `data-minute` on `#hud` (minute of day 0–1439) | `HudComponent` | clock, for fast-forward into a slide's window |
| `data-has-battery` on `#demo` | clock, from `data-units` on `#hud` | CSS |
| `data-project-status` on `#project-page` (`none`, `funding`, `live`) | `ProjectPageComponent` | deck, for skip-ahead |
| `data-phone-app` on `#phone` (`home`, `boc`, `jinius`) | phone controller | CSS |
| `data-phone-state` on `#phone` (`hidden`, `open`, `closing`) | phone controller | CSS, phone-motion |
| `twin:cue` CustomEvent on `document`, detail `{slide, camera, timeOfDay}` | deck | future 3D scene |

## Slide cues (deck)

| # | Id | Clock window (hours) | Phone on enter |
|---|---|---|---|
| 1 | key | 18–19.75 | closed |
| 2 | waste | 11–13.5 | closed |
| 3 | fund | 12.5–16.5 | open, home, left 70 px |
| 4 | night | 19.5–23.5 | open, Jinius app, left 590 px |
| 5 | ledger | none | closed |
| 6 | city | 19.5–23.5 | closed |
| 7 | grid | 19.5–23.5 | closed |
| 8 | biz | none | closed |
| 9 | road | none | closed |
| 10 | close | 20–23.75 | closed |

Outside its window the clock sends `steps=12` until the minute is inside; otherwise it sends the chosen speed (1, 4 or 16). During a blackout the server ignores `steps` as described in the dispatch document.
