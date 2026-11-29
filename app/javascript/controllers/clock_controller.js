import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Beat loop of the demo (prototype timer loop): one advance request every 450 ms while playing.
const BEAT_MS = 450
const FAST_STEPS = 12
const STEPS_PER_DAY = 96
const STAGE = { width: 1600, height: 900 }
const FREE_SLIDE = 11

export default class extends Controller {
  static values = { url: String, index: Number, speed: { type: Number, default: 4 }, playing: { type: Boolean, default: true } }
  static targets = ["toggle", "speed", "night"]

  connect() {
    this.range = this.initialWindow()
    this.busy = false
    this.observer = new MutationObserver(() => this.sync())
    this.observer.observe(this.element, { subtree: true, childList: true, attributes: true, attributeFilter: ["data-step-index", "data-minute", "data-units", "data-blackout-phase", "data-image"] })
    this.resize = () => this.scale()
    window.addEventListener("resize", this.resize)
    this.scale()
    this.sync()
    this.timer = setInterval(() => this.beat(), BEAT_MS)
  }

  disconnect() {
    clearInterval(this.timer)
    this.observer.disconnect()
    window.removeEventListener("resize", this.resize)
  }

  window(event) {
    const { from, to } = event.detail || {}
    this.range = { from: from ?? null, to: to ?? null }
  }

  toggle() { this.playingValue = !this.playingValue }

  speed(event) { this.speedValue = Number(event.params.speed) }

  playingValueChanged() {
    this.element.dataset.clockPlaying = this.playingValue
    if (!this.hasToggleTarget) return
    this.toggleTarget.textContent = this.playingValue ? "❚❚" : "▶"
    this.toggleTarget.setAttribute("aria-label", this.playingValue ? "Pause" : "Play")
  }

  speedValueChanged() {
    this.element.dataset.clockSpeed = this.speedValue
    this.speedTargets.forEach((button) => {
      const on = Number(button.dataset.clockSpeedParam) === this.speedValue
      button.setAttribute("aria-pressed", on)
      button.style.background = on ? "#3FD0C9" : "transparent"
      button.style.color = on ? "#0B151D" : "#C6D3DC"
    })
  }

  async beat() {
    if (!this.playingValue || this.busy) return
    this.busy = true
    try {
      this.sync()
      const body = new FormData()
      body.append("steps", this.steps())
      body.append("expected_index", this.indexValue)
      body.append("slide", this.element.dataset.deckModeValue === "free" ? FREE_SLIDE : this.element.dataset.deckSlideValue)
      const response = await fetch(this.urlValue, {
        method: "POST",
        body,
        credentials: "same-origin",
        headers: { Accept: "text/vnd.turbo-stream.html", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content || "" }
      })
      const html = await response.text()
      if ((response.headers.get("Content-Type") || "").includes("turbo-stream")) Turbo.renderStreamMessage(html)
    } catch (error) {
      console.error("advance failed", error)
    } finally {
      this.busy = false
    }
  }

  // Outside the slide's clock window: up to 12 steps, never past the window start; inside: the chosen speed.
  steps() {
    const { from, to } = this.range
    const minute = Number(this.hud?.dataset.minute)
    if (from === null || to === null || Number.isNaN(minute)) return this.speedValue
    const hour = minute / 60
    if (hour >= from && hour <= to) return this.speedValue
    const now = Math.floor(minute / 15)
    const toStart = (((Math.ceil(from * 4) - now) % STEPS_PER_DAY) + STEPS_PER_DAY) % STEPS_PER_DAY
    return Math.max(1, Math.min(FAST_STEPS, toStart))
  }

  // Copy the server's state from #hud and #grid onto #demo.
  sync() {
    const hud = this.hud
    if (hud) {
      const index = Number(hud.dataset.stepIndex)
      if (!Number.isNaN(index) && index !== this.indexValue) this.indexValue = index
      const battery = String(Number(hud.dataset.units) > 0)
      if (this.element.dataset.hasBattery !== battery) this.element.dataset.hasBattery = battery
      this.paintNight(Number(hud.dataset.minute))
    }
    const phase = document.getElementById("grid")?.dataset.blackoutPhase
    if (phase && this.element.dataset.blackoutPhase !== phase) this.element.dataset.blackoutPhase = phase
  }

  // Night tint of the prototype: 0.5 at night, ramps at dawn and dusk, weaker over the night image.
  paintNight(minute) {
    if (!this.hasNightTarget || Number.isNaN(minute)) return
    const h = minute / 60
    const night = h < 6 || h >= 19 ? 0.5 : h < 7 ? 0.5 * (7 - h) : h > 18 ? 0.5 * (h - 18) : 0
    const factor = document.getElementById("twin")?.dataset.image === "night" ? 0.4 : 1
    this.nightTarget.style.opacity = String(night * factor)
  }

  scale() {
    const factor = Math.min(window.innerWidth / STAGE.width, window.innerHeight / STAGE.height)
    const x = (window.innerWidth - STAGE.width * factor) / 2
    const y = (window.innerHeight - STAGE.height * factor) / 2
    this.element.style.transform = `translate(${x}px, ${y}px) scale(${factor})`
  }

  initialWindow() {
    const bar = this.element.querySelector("[data-deck-slides]")
    if (!bar || this.element.dataset.deckModeValue === "free") return { from: null, to: null }
    const cue = JSON.parse(bar.dataset.deckSlides)[Number(this.element.dataset.deckSlideValue) - 1]
    return { from: cue?.window?.[0] ?? null, to: cue?.window?.[1] ?? null }
  }

  get hud() { return document.getElementById("hud") }
}
