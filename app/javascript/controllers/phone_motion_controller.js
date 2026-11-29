import { Controller } from "@hotwired/stimulus"

// Values from specs/002-phone-overlay/contracts/motion.md. Durations in ms.
export const PHONE_MOTION = Object.freeze({
  pose: { face: [654, 1214], radius: 100, thickness: 92, yaw: 33, pitch: 18, roll: 0, perspective: 3400 },
  pocket: { roll: 12, pitch: 10, yaw: -6 },
  bounce: 34,
  rise: [
    { prop: "lift", to: -34, ms: 280, easing: "OutQuart" },
    { prop: "lift", to: 0, ms: 170, easing: "InOutSine" },
    { prop: "lift", to: -4.8, ms: 110, easing: "OutQuad" },
    { prop: "lift", to: 0, ms: 110, easing: "InQuad" }
  ],
  tilt: { to: 0, ms: 820, easing: "OutElastic", amplitude: 1, period: 0.4 },
  pull: { to: -23.8, ms: 130, easing: "OutQuad" },
  drop: { ms: 340, easing: "InCubic" },
  pocketTilt: { to: 1, ms: 440, easing: "InQuad" },
  press: {
    power: { down: { ms: 70, easing: "OutQuad" }, up: { ms: 190, easing: "OutBack", overshoot: 2 } },
    key: { down: { ms: 80, easing: "OutQuad", offset: 1 }, up: { ms: 260, easing: "OutBack", overshoot: 2.2 } },
    light: { ms: 220, easing: "OutCubic" }
  },
  sheet: { slideIn: 200, row: [110, 120], opacity: 120 },
  reducedFade: 150
})

const sum = (steps) => steps.reduce((total, step) => total + step.ms, 0)

export default class extends Controller {
  connect() {
    const style = this.element.style
    style.setProperty("--ph-rise-ms", `${sum(PHONE_MOTION.rise)}ms`)
    style.setProperty("--ph-tilt-ms", `${PHONE_MOTION.tilt.ms}ms`)
    style.setProperty("--ph-drop-ms", `${PHONE_MOTION.pull.ms + PHONE_MOTION.drop.ms}ms`)
    style.setProperty("--ph-pocket-ms", `${PHONE_MOTION.pocketTilt.ms}ms`)
    style.setProperty("--ph-key-down-ms", `${PHONE_MOTION.press.key.down.ms}ms`)
    style.setProperty("--ph-key-up-ms", `${PHONE_MOTION.press.key.up.ms}ms`)
  }
}
