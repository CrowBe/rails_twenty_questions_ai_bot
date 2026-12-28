import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["feed", "input", "submit", "chip"]

  connect() {
    this.busy = false
    this.scrollToBottom()
  }

  handleSubmit(event) {
    if (this.busy) {
      event.preventDefault()
      return
    }

    const form = event.target
    if (!(form instanceof HTMLFormElement)) return

    const role = form.dataset.chatRole
    if (!role) return

    if (role === "answer") {
      const content = this.answerContent(form)
      if (!content) {
        event.preventDefault()
        return
      }
      this.lock()
      this.showPlayerBubble(content)
      this.showTyping()
      return
    }

    if (role === "start" || role === "retry") {
      this.lock()
      this.showTyping()
    }
  }

  quickReply(event) {
    event.preventDefault()
    if (this.busy || !this.hasInputTarget) return

    this.inputTarget.value = event.currentTarget.dataset.content
    this.element.querySelector("#answer-form")?.requestSubmit()
  }

  answerContent(form) {
    const hidden = form.querySelector("input[name='message[content]']")
    if (hidden && hidden.type === "hidden") return hidden.value.trim()
    if (this.hasInputTarget) return this.inputTarget.value.trim()
    return ""
  }

  lock() {
    this.busy = true
    if (this.hasInputTarget) this.inputTarget.disabled = true
    if (this.hasSubmitTarget) this.submitTarget.disabled = true
    this.chipTargets.forEach((chip) => { chip.disabled = true })
  }

  showPlayerBubble(content) {
    if (!this.hasFeedTarget) return

    const bubble = document.createElement("div")
    bubble.id = "optimistic-player"
    bubble.className = "chat chat-end"
    bubble.innerHTML = `
      <div class="chat-image avatar">
        <div class="grid h-10 w-10 place-items-center rounded-full bg-neutral text-neutral-content">
          <span class="text-xs font-bold">You</span>
        </div>
      </div>
      <div class="chat-header font-display text-xs opacity-70">You</div>
      <div class="chat-bubble chat-bubble-neutral whitespace-pre-wrap break-words"></div>
    `
    bubble.querySelector(".chat-bubble").textContent = content
    this.feedTarget.appendChild(bubble)
    this.scrollToBottom()
  }

  showTyping() {
    if (!this.hasFeedTarget || document.getElementById("typing-indicator")) return

    const typing = document.createElement("div")
    typing.id = "typing-indicator"
    typing.className = "chat chat-start"
    typing.innerHTML = `
      <div class="chat-image avatar">
        <div class="grid h-10 w-10 place-items-center rounded-full bg-base-200 text-xs font-bold">Bot</div>
      </div>
      <div class="chat-header font-display text-xs opacity-70">Bot</div>
      <div class="chat-bubble chat-bubble-primary">
        <span class="loading loading-dots loading-md" aria-label="Bot is typing"></span>
      </div>
    `
    this.feedTarget.appendChild(typing)
    this.scrollToBottom()
  }

  scrollToBottom() {
    if (!this.hasFeedTarget) return
    this.feedTarget.scrollTop = this.feedTarget.scrollHeight
  }
}
