import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["start", "end"]

  syncMin() {
    const startVal = this.startTarget.value
    if (!startVal) return

    this.endTarget.min = startVal

    if (this.endTarget.value && this.endTarget.value < startVal) {
      this.endTarget.value = startVal
    }

    if (!this.endTarget.value) {
      this.endTarget.value = startVal
    }
  }
}
