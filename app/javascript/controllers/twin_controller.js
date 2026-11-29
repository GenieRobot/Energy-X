import { Controller } from "@hotwired/stimulus"

// Live 3D island over the twin images, opt-in with data-twin-3d="on". It forwards twin:cue events and
// follows #hud (minute, units) and #grid (blackout phase). Any failure removes the canvas and leaves the images.
export default class extends Controller {
  static values = { module: { type: String, default: "twin/scene" } }

  connect() {
    if (this.element.getAttribute("data-twin-3d") !== "on" || !webgl2Available()) return
    this.canvas = document.createElement("canvas")
    this.canvas.className = "twin-canvas"
    this.canvas.style.cssText = "position:absolute;inset:0;width:1600px;height:900px;display:block"
    this.element.appendChild(this.canvas)
    this.onCue = (event) => { this.lastCue = event.detail; this.call("cue", event.detail) }
    this.onError = (event) => this.fail(event.detail?.error)
    document.addEventListener("twin:cue", this.onCue)
    this.load()
  }

  disconnect() { this.teardown() }

  async load() {
    const canvas = this.canvas
    try {
      const scene = await import(this.moduleValue)
      if (this.canvas !== canvas) return
      canvas.addEventListener("twin:error", this.onError)
      scene.mount(canvas)
      this.scene = scene
      this.element.dataset.twinLive = "on"
      this.observer = new MutationObserver(() => this.sync())
      this.observer.observe(this.stage, { subtree: true, childList: true, attributes: true, attributeFilter: ["data-minute", "data-units", "data-soc", "data-battery-flow", "data-blackout-phase"] })
      this.sync()
      const cue = this.lastCue ?? this.currentCue()
      if (cue) this.call("cue", cue)
    } catch (error) {
      this.fail(error)
    }
  }

  get stage() { return this.element.closest("main") ?? document.body }

  // The deck announces its first slide before the module has loaded; read it back from the deck's markup.
  currentCue() {
    const slides = document.querySelector("[data-deck-slides]")?.dataset.deckSlides
    const index = Number(this.stage.dataset.deckSlideValue)
    if (!slides || !index || this.stage.dataset.deckModeValue === "free") return null
    const slide = JSON.parse(slides)[index - 1]
    return slide ? { slide: slide.id, camera: slide.camera, timeOfDay: slide.time_of_day } : null
  }

  sync() {
    const hud = document.getElementById("hud")
    const minute = Number(hud?.dataset.minute)
    const units = Number(hud?.dataset.units)
    const phase = document.getElementById("grid")?.dataset.blackoutPhase ?? this.stage.dataset.blackoutPhase ?? "none"
    if (hud?.dataset.minute && Number.isFinite(minute)) this.call("setMinute", minute)
    if (hud?.dataset.units && Number.isFinite(units)) this.call("setUnits", units)
    const soc = Number(hud?.dataset.soc)
    if (hud?.dataset.batteryFlow) this.call("setBattery", { soc: Number.isFinite(soc) ? soc : 0, flow: hud.dataset.batteryFlow })
    this.call("setBlackout", phase)
  }

  call(name, ...args) {
    if (!this.scene || typeof this.scene[name] !== "function") return
    try { this.scene[name](...args) } catch (error) { this.fail(error) }
  }

  fail(error) {
    console.warn("Twin: 3D view unavailable, keeping the images.", error)
    this.teardown()
  }

  teardown() {
    this.observer?.disconnect()
    this.observer = null
    if (this.onCue) document.removeEventListener("twin:cue", this.onCue)
    if (this.scene && typeof this.scene.unmount === "function") {
      try { this.scene.unmount() } catch { /* the canvas goes anyway */ }
    }
    this.scene = null
    this.canvas?.remove()
    this.canvas = null
    delete this.element.dataset.twinLive
  }
}

function webgl2Available() {
  try {
    return Boolean(window.WebGL2RenderingContext && document.createElement("canvas").getContext("webgl2"))
  } catch {
    return false
  }
}
