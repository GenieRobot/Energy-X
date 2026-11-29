import { Controller } from "@hotwired/stimulus"

const APPS = ["home", "boc", "jinius"]
const STATE_CLASS = { hidden: "ph-hidden", open: "ph-rise", closing: "ph-drop" }

export default class extends Controller {
  connect() {
    this.setApp(this.element.dataset.phoneApp)
  }

  open(event) {
    const { app, left } = event.detail || {}
    if (left !== undefined) this.element.style.left = `${left}px`
    this.setApp(app || "home")
    if (this.state !== "open") this.setState("open")
  }

  close() {
    if (this.state !== "open") return
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) this.setState("hidden")
    else this.setState("closing")
  }

  home() {
    this.setApp("home")
  }

  app(event) {
    this.setApp(event.params.app)
  }

  key(event) {
    if (event.key === "Escape") this.close()
  }

  finished(event) {
    if (event.target === this.element && this.state === "closing") this.setState("hidden")
  }

  get state() {
    return this.element.dataset.phoneState
  }

  setApp(app) {
    if (!APPS.includes(app)) return
    this.element.dataset.phoneApp = app
    this.element.querySelectorAll("[data-phone-screen]").forEach((screen) => {
      screen.hidden = screen.dataset.phoneScreen !== app
    })
  }

  setState(state) {
    this.element.dataset.phoneState = state
    Object.entries(STATE_CLASS).forEach(([name, cls]) => this.element.classList.toggle(cls, name === state))
  }
}
