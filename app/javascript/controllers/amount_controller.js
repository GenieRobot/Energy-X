import { Controller } from "@hotwired/stimulus"

// Bank-style amount picker: the submit label and the chip highlight follow the checked radio, client side only.
const OBSERVE = { subtree: true, childList: true, attributes: true, attributeFilter: ["checked", "style"], characterData: true }

export default class extends Controller {
  static targets = ["submit"]

  connect() {
    this.observer = new MutationObserver(() => this.sync())
    this.sync()
  }

  disconnect() { this.observer.disconnect() }

  sync() {
    this.observer.disconnect()
    const radios = [...this.element.querySelectorAll("input[type=radio][name=amount_eur]")]
    const checked = radios.find((radio) => radio.checked) || radios[0]
    if (checked) {
      radios.forEach((radio) => {
        const chip = radio.closest("label")
        const on = radio === checked
        chip.style.background = on ? "#0E6B5A" : "#FFFFFF"
        chip.style.color = on ? "#FFFFFF" : "#14212B"
      })
      const label = `Invest €${Number(checked.value).toLocaleString("en-GB")}`
      if (this.hasSubmitTarget && !this.submitTarget.disabled && this.submitTarget.textContent.trim() !== label) this.submitTarget.textContent = label
    }
    this.observer.observe(this.element, OBSERVE)
  }
}
