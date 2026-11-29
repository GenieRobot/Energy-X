import { Controller } from "@hotwired/stimulus"

// Story deck: ten slides, then free play. Event driven only, no timer.
const FUND = 2
const CLOSED_PANELS = ["", "fund", "pool"]

export default class extends Controller {
  static values = { slide: { type: Number, default: 1 }, mode: { type: String, default: "story" }, panel: { type: String, default: "" } }
  static targets = ["bar", "label", "dot", "switcher", "free"]

  connect() {
    this.observer = new MutationObserver(() => { this.paintImage(); this.paintSwitcher() })
    this.observer.observe(this.element, { subtree: true, childList: true, attributes: true, attributeFilter: ["data-minute", "data-phone-state"] })
    this.render()
    this.enter(false)
  }

  disconnect() { this.observer.disconnect() }

  get slides() { return JSON.parse(this.barTarget.dataset.deckSlides) }
  get phone() { return document.getElementById("phone") }

  next() { if (this.modeValue === "story") this.go(this.slideValue) }
  prev() { this.go(this.modeValue === "free" ? 9 : this.slideValue - 2) }
  goto(event) { this.go(Number(event.currentTarget.dataset.deckIndex)) }
  // Reset also returns the deck to the first slide; the form still posts the reset.
  first() { this.go(0) }

  go(index) {
    if (index > 9) {
      this.modeValue = "free"
      this.panelValue = ""
      this.render()
      this.closePhone()
      this.dispatch("window", { prefix: "clock", detail: { from: null, to: null } })
      return
    }
    this.modeValue = "story"
    this.panelValue = ""
    this.slideValue = Math.max(0, index) + 1
    this.render()
    this.enter(true)
  }

  toggle(event) {
    const id = event.currentTarget.dataset.deckId
    if (id === "phone") return this.phoneOpen ? this.closePhone() : this.openPhone({ app: "home" })
    this.panelValue = this.panelValue === id ? "" : id
    if (!CLOSED_PANELS.includes(this.panelValue)) this.closePhone()
    this.render()
  }

  get phoneOpen() { return this.phone?.dataset.phoneState === "open" }

  enter(changed) {
    if (this.modeValue !== "story") return
    const cue = this.slides[this.slideValue - 1]
    document.dispatchEvent(new CustomEvent("twin:cue", { detail: { slide: cue.id, camera: cue.camera, timeOfDay: cue.time_of_day } }))
    this.dispatch("window", { prefix: "clock", detail: { from: cue.window?.[0] ?? null, to: cue.window?.[1] ?? null } })
    if (cue.phone) this.openPhone(cue.phone)
    else if (changed) this.closePhone()
    if (changed && this.slideValue - 1 > FUND) this.finishFunding()
  }

  openPhone(detail) { this.dispatch("open", { prefix: "phone", detail }) }
  closePhone() { this.dispatch("close", { prefix: "phone", detail: {} }) }

  finishFunding() {
    if (document.querySelector("#project-page[data-project-status=funding]") === null) return
    const form = document.createElement("form")
    form.method = "post"
    form.action = "/run/finish_funding"
    const token = document.querySelector("meta[name=csrf-token]")?.content
    if (token) form.insertAdjacentHTML("beforeend", `<input type="hidden" name="authenticity_token" value="${token}">`)
    form.hidden = true
    this.element.appendChild(form)
    form.requestSubmit()
    form.remove()
  }

  render() {
    const free = this.modeValue === "free"
    const slides = this.slides
    const current = this.slideValue - 1
    this.labelTarget.textContent = free ? "Free play · ‹ back to slides" : `${this.slideValue} / 10 · ${slides[current].title}`
    this.switcherTarget.style.display = free ? "flex" : "none"
    this.dotTargets.forEach((dot, i) => {
      const on = !free && i === current
      const mark = dot.firstElementChild
      mark.style.width = on ? "20px" : "8px"
      mark.style.background = on ? "#3FD0C9" : "#8FA9BB"
    })
    this.paintSwitcher()
    this.paintImage()
  }

  // The Phone key follows the phone itself, which Put away and Escape also close.
  paintSwitcher() {
    this.freeTargets.forEach((button) => {
      const id = button.dataset.deckId
      const on = id === "phone" ? this.phoneOpen : this.panelValue === id
      button.setAttribute("aria-pressed", on)
      button.style.background = on ? "#3FD0C9" : "transparent"
      button.style.color = on ? "#0B151D" : "#F4F8FA"
    })
  }

  paintImage() {
    const free = this.modeValue === "free"
    const slide = this.slides[this.slideValue - 1]
    const image = free ? this.imageForHour() : slide.image
    const twin = document.getElementById("twin")
    if (!twin || twin.dataset.image === image) return
    twin.dataset.image = image
    twin.querySelectorAll("img").forEach((img) => {
      img.style.opacity = (img.getAttribute("src") || "").includes(`/${image}`) ? "1" : "0"
    })
  }

  imageForHour() {
    const minute = Number(document.getElementById("hud")?.dataset.minute)
    if (Number.isNaN(minute)) return "day"
    const hour = minute / 60
    return hour >= 7 && hour < 17 ? "day" : hour >= 17 && hour < 19.5 ? "close" : "night"
  }
}
