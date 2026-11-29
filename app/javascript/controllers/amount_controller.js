import { Controller } from "@hotwired/stimulus"

// Bank-style amount buttons: while a payment request is in flight all three are disabled,
// so a double tap cannot send the same event key twice. The response re-renders the form.
export default class extends Controller {
  static targets = ["button"]

  lock(event) {
    this.buttonTargets.forEach((button) => {
      if (button !== event.detail.formSubmission.submitter) button.disabled = true
    })
  }

  unlock() {
    this.buttonTargets.forEach((button) => { button.disabled = false })
  }
}
