# Feature specification · Phone overlay · v0.6

**Status** Defined · **Date** 2026-11-29 · **Feature** 002 · part of the 001 build (T125, T126, T128)

## Summary

One phone, a 2.5D object in HTML and CSS, rises over the demo page on two slides and on demand in free play. It shows a home screen with two icons and two mock apps:

- **BoC-style investing** (mock app): the project, three amount buttons (€50, €250, €1,000); tapping one pays at once.
- **Jinius-style market** (mock app): three EnergyPass packs, a **Reserve** button each.

The buttons are real. Each submits a Turbo form to Energy X; the server calls the Bank of Cyprus or Jinius API and records the result; the response is shown on the phone and on the page behind it. The phone's home screen says so: "Every tap sends a request to the Bank of Cyprus or Jinius API, and the response updates the Energy X app."

Markup, sizes, colours and copy: the `.ph` block and the three screens in [the prototype](../../docs/reference/prototype/Main.dc.html). Motion: [contracts/motion.md](contracts/motion.md), re-implemented from the timing values with no copied source.

## Changes from the earlier draft

| Earlier | Now |
|---|---|
| Phone calls a JSON API `/api/phone/v1/*` and never a provider | Phone posts Turbo forms; the server calls the providers ([contracts/phone-api.md](contracts/phone-api.md)) |
| Bearer token session for a demo citizen | No session; one fixed demo citizen, Ελένη Γεωργίου |
| Offers have a prepaid price | Packs cost €0 at reservation |
| Background updates by Turbo Streams over Action Cable | The form response carries the streams; the next advance beat refreshes the rest |
| Rises on `/` at load | Rises on slide 3 (home screen, left 70 px) and slide 4 (Jinius app, left 590 px); toggled by "Phone" in free play |
| Click outside dismisses | Only **Put away** and Escape dismiss, so a stray click cannot drop it mid-pitch |

## User stories

- **US-P1 P0 · The phone rises.** Entering slide 3 or 4 opens it with the rise motion; leaving closes it with the drop. Moving from slide 3 to 4 keeps it open, slides it to the centre and switches to the Jinius app.
- **US-P2 P0 · Invest.** Home → BoC icon → amount buttons (€50, €250, €1,000); tapping **€250** submits the payment immediately, with no separate Invest button. While the request runs the three buttons are disabled and the tapped one reads "Sending…"; they are usable again when the response arrives, so every tap is its own payment. On success the phone shows `Reserved · €250 · <reference>` and "Held in custody at Bank of Cyprus until the project is funded"; when the project is live it reads `Confirmed` and "250 tokens minted to your wallet". The log strip shows the route and status.
- **US-P3 P0 · Reserve a pack.** In the Jinius app, **Reserve** on a pack. On success the pack shows `Reserved · <lot>` and the button reads "Reserve again"; "Your reserved energy" grows.
- **US-P4 P0 · Failures are visible.** A refusal (goal reached, provider refused), a failure or a timeout shows a red line in the log strip; nothing else changes. A timeout after a payment create shows "pending — check before retrying" and never retries by itself.
- **US-P5 P1 · Keyboard and reduced motion.** Every control is a real button, reachable by Tab with a visible focus ring. With `prefers-reduced-motion: reduce` there is no rise, tilt or bounce.

## Functional requirements

| ID | Requirement | Acceptance |
|---|---|---|
| FR-P01 | The phone is `PhoneComponent` plus three screen components, with its Stimulus controllers | Files under `app/components/phone*`; no partials |
| FR-P02 | No frontend framework | Stimulus and Turbo only |
| FR-P03 | Buttons submit Turbo forms to `/phone/boc/payments` and `/phone/jinius/orders` | Request test |
| FR-P04 | Every form carries an `event_key` (hidden field, generated when the screen renders, renewed in each response) | Same key twice → one provider call, one row |
| FR-P05 | The controllers call `Providers::Operation.run`, then `Funding.contribute!` or `Packs.order!` | Request test with a recording adapter |
| FR-P06 | The response replaces `phone-boc-result` or `phone-jinius-offers`, `phone-log`, and the page panel (`project-page` or `pool`) | Request test on stream targets |
| FR-P07 | Each app screen shows "Mock app" and a mode badge `LIVE SANDBOX` or `SIMULATED` from the last operation | Component test |
| FR-P08 | No personal data beyond the fictional citizen's name; no tokens or account numbers in any response | Component and request tests |
| FR-P10 | A failed or slow request leaves the phone usable | Request test with a failing adapter |
| FR-P11 | Motion matches the contract within 10% | The controller exports `PHONE_MOTION`; a system test reads it |
| FR-P12 | Accessible names on all controls; Escape closes | System test |

## Out of scope

Card entry, a phone-side JSON API, sessions, a wallpaper flip, click-outside dismissal, and any use of bank or Jinius logos.
