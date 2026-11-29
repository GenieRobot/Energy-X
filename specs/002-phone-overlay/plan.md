# Implementation plan · Phone overlay · v0.6

Three issues, all in the 001 queue:

| Issue | Builds | Files |
|---|---|---|
| T125 | Phone shell, 2.5D body, rise, drop, key presses, open and close | `app/components/phone_component.*`, `app/javascript/controllers/phone_controller.js`, `phone_motion_controller.js` |
| T126 | Home, BoC-style and Jinius-style screens with their forms | `app/components/phone/*_screen_component.*` |
| T128 | The two form endpoints | `app/controllers/phone/*`, stream views |

## Geometry

Wrapper 366 × 680 px (face 654 × 1214 units at 0.56), `bottom: 100px`, `perspective: 1900px`. Body `transform: rotateY(33deg) rotateX(18deg)`, `transform-style: preserve-3d`, corner radius 56 px. Thickness: 24 layers at `translateZ(-2.2px × n)`. Screen inset 13 px, radius 44 px. Left 70 px on slide 3, 590 px otherwise, `transition: left .5s`. All of this is in the prototype's CSS and markup; copy it.

## States

`data-phone-state` on `#phone`: `hidden` (translated 900 px down, invisible) → `open` (class `ph-rise`) → `closing` (class `ph-drop`). `data-phone-app`: `home`, `boc`, `jinius`; screens are all rendered and shown by CSS. The deck controller dispatches `phone:open` (detail `{app, left}`) and `phone:close`; the phone controller listens. **Home** sets the app to `home`; **Put away** and Escape close.

## Motion

Keyframes `ph-lift` (670 ms), `ph-tilt` (820 ms, 21 sampled keyframes of the elastic curve), `ph-drop` (470 ms), `ph-pocket` (440 ms) and the key press transitions are in the prototype's `<style>`. `phone_motion_controller.js` exports `PHONE_MOTION` with the values of [contracts/motion.md](contracts/motion.md) and sets the animation durations from it as CSS custom properties, so the table is the single source. `prefers-reduced-motion: reduce` removes all of it.

## Tests

Component tests with `render_inline` and the snapshot fixture. System tests with `with_rendered_component_path` (ViewComponent) so the phone runs in a browser without the demo page: open, switch app, Escape closes, `PHONE_MOTION` values, focus order.
