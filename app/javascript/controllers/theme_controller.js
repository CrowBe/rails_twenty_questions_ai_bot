import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "twenty-questions-theme"
const THEMES = ["retro", "coffee"]

export default class extends Controller {
  static targets = ["label", "sun", "moon"]

  connect() {
    this.apply(this.currentTheme())
  }

  toggle() {
    const next = this.currentTheme() === "coffee" ? "retro" : "coffee"
    localStorage.setItem(STORAGE_KEY, next)
    this.apply(next)
  }

  currentTheme() {
    const stored = window.localStorage.getItem(STORAGE_KEY)
    return THEMES.includes(stored) ? stored : "retro"
  }

  apply(theme) {
    document.documentElement.setAttribute("data-theme", theme)
    if (this.hasLabelTarget) {
      this.labelTarget.textContent = theme === "coffee" ? "Light theme" : "Dark theme"
    }
    if (this.hasSunTarget && this.hasMoonTarget) {
      this.sunTarget.classList.toggle("hidden", theme === "coffee")
      this.moonTarget.classList.toggle("hidden", theme !== "coffee")
    }
    this.element.setAttribute("aria-pressed", theme === "coffee" ? "true" : "false")
  }
}
