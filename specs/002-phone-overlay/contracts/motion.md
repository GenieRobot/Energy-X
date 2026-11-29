# Motion contract · phone

Durations in ms, easings as named by the CSS/Stimulus implementation. Values come from the Tansu launcher at VERSION 1.0.0 (`PhoneBody.qml`, `LauncherSurface.qml`, `TansuKey.qml`, `PhonePlate.qml`). They are re-implemented as timing values only; no source is copied (research R01, decision D1).

## Pose

| Parameter | Value |
|---|---|
| Face size | 654 × 1214 design units |
| Corner radius | 100 |
| Body thickness | 92 |
| Resting yaw / pitch / roll | 33° / 18° / 0° |
| Perspective | 3400 |
| Pocket tilt at rest (launcher) | roll 12°, pitch 10°, yaw −6° |
| Bounce distance | 34 |
| Peek | from user setting `panel.peek`, default follows the source |

## Rise (open)

Starts from `enterFrom` (0.84 × drop distance, out of sight) so the first frame already shows the phone.

| Step | Property | To | ms | Easing |
|---|---|---|---|---|
| 1 | lift | −34 | 280 | OutQuart |
| 2 | lift | 0 | 170 | InOutSine |
| 3 | lift | −4.8 (0.14 × 34) | 110 | OutQuad |
| 4 | lift | 0 | 110 | InQuad |
| parallel | tilt | 0 (upright) | 820 | OutElastic, amplitude 1, period 0.4 |

Lift and tilt run in parallel. The settle never goes below 0, so the phone never dips under the screen edge.

## Dismiss (close)

| Case | Step | Property | To | ms | Easing |
|---|---|---|---|---|---|
| Still rising | pull | lift | current value | 1 | — |
| Settled | pull | lift | −23.8 (−0.7 × 34) | 130 | OutQuad |
| Both | drop | lift | drop distance (out of sight) | 340 | InCubic |
| parallel | tilt | 1 (pocket) | 440 | InQuad |

On finish: lift reset to "far below" (100000 in the source, meaning hidden), tilt reset to 1, window hidden.

## Wallpaper flip (optional, P1)

Not part of the first phase. If the wallpaper mock is added: 200 ms, cubic-bezier (0.30, 0.0, 0.20, 1.0); dip 0.12; wobble 2.5; ring 380 ms.

## Presses

| Element | Press | Release |
|---|---|---|
| Phone power key | 70 ms OutQuad, to pressed | 190 ms OutBack, overshoot 2 |
| Keys (grid tiles, buttons) | 80 ms OutQuad, offset 1 px | 260 ms OutBack, overshoot 2.2 |
| Key light (`litP`) | 220 ms OutCubic | — |

Within a card or sheet: 200 ms OutCubic for slide-in, 110–120 ms OutCubic for row expansion, 120 ms for opacity.

## Reduced motion

When `prefers-reduced-motion: reduce` matches, all durations above become 0 except the opacity fade, which is at most 150 ms. No bounce, elastic or tilt. The phone appears at rest pose. The same switch is exposed in the phone's own settings screen.

## Test hooks

The motion controller exports `PHONE_MOTION` as one object with these values. The timing unit test asserts each value against this file. Changing a value requires changing this file in the same commit.
