// Independent of the 3D module, so Escape works even if WebGL or loading fails.
;(() => {
  // Loading/error overlays and future scene descendants follow the same policy.
  const cursorPolicy = document.createElement("style")
  cursorPolicy.textContent = "html, html * { cursor: none !important; }"
  document.head.append(cursorPolicy)
  const options = new URLSearchParams(window.location.search)
  const screenId = options.get("screen") || "legacy"
  const sessionToken = options.get("session") || ""
  const requestedFps = Number(options.get("fps"))
  const requestedDpr = Number(options.get("dpr"))
  window.__araneaRuntime = {
    fps:
      Number.isFinite(requestedFps) && requestedFps >= 10 && requestedFps <= 60 ? requestedFps : 30,
    dprCap:
      Number.isFinite(requestedDpr) && requestedDpr >= 0.5 && requestedDpr <= 2
        ? requestedDpr
        : null
  }
  const hudMode = options.get("hud") || "off"
  const audioEnabled = options.get("audio") === "1"
  window.__araneaAudio = { active: false, rms: 0, bass: 0, mid: 0, treble: 0 }
  const timers = []
  let closed = false,
    ready = false,
    failed = false
  async function notify(kind, message) {
    try {
      await fetch(`/__${kind}`, {
        method: "POST",
        headers: { "X-Aranea-Session": sessionToken },
        body: JSON.stringify(message ? { screenId, message } : { screenId })
      })
    } catch {
      /* The session server may already be closing. */
    }
  }
  function stopTimers() {
    while (timers.length > 0) clearInterval(timers.pop())
  }
  if (hudMode === "clock" || hudMode === "clock+media") {
    const hudStyle = document.createElement("style")
    hudStyle.textContent =
      "#aranea-hud{position:fixed;right:28px;bottom:24px;z-index:20;pointer-events:none;padding:10px 16px;background:rgba(11,29,23,0.82);border:1px solid rgba(59,255,158,0.42);border-top:2px solid #3bff9e;clip-path:polygon(10px 0,100% 0,100% calc(100% - 10px),calc(100% - 10px) 100%,0 100%,0 10px);color:#edf3f6;font-family:'JetBrains Mono',monospace;text-align:right;min-width:148px}" +
      "#aranea-hud .hud-time{font-size:24px;font-weight:600;letter-spacing:0.12em;color:#3bff9e;line-height:1.1}" +
      "#aranea-hud .hud-date{font-size:10px;letter-spacing:0.24em;color:rgba(237,243,246,0.68);margin-top:2px}" +
      "#aranea-hud .hud-media{font-size:11px;color:rgba(237,243,246,0.86);margin-top:6px;padding-top:6px;border-top:1px solid rgba(122,92,255,0.35);max-width:260px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}"
    document.head.append(hudStyle)
    const hudEl = document.createElement("div")
    hudEl.id = "aranea-hud"
    const timeEl = document.createElement("div")
    timeEl.className = "hud-time"
    const dateEl = document.createElement("div")
    dateEl.className = "hud-date"
    const mediaEl = document.createElement("div")
    mediaEl.className = "hud-media"
    mediaEl.style.display = "none"
    hudEl.append(timeEl, dateEl, mediaEl)
    document.body.append(hudEl)
    const refreshHud = async () => {
      if (closed) return
      try {
        const res = await fetch(`/__hud?session=${encodeURIComponent(sessionToken)}`, {
          cache: "no-store"
        })
        if (!res.ok) return
        const data = await res.json()
        timeEl.textContent = data.clock || ""
        dateEl.textContent = data.date || ""
        if (data.media && data.media.title) {
          const prefix = data.media.playing ? "▶ " : "❚❚ "
          mediaEl.textContent =
            prefix + data.media.title + (data.media.artist ? " · " + data.media.artist : "")
          mediaEl.style.display = ""
        } else {
          mediaEl.style.display = "none"
        }
      } catch {
        /* Ignore transient loopback errors while closing. */
      }
    }
    void refreshHud()
    timers.push(setInterval(refreshHud, 1000))
  }
  if (audioEnabled) {
    let inflight = false
    const pollAudio = async () => {
      if (closed || inflight) return
      inflight = true
      try {
        const res = await fetch(`/__audio?session=${encodeURIComponent(sessionToken)}`, {
          cache: "no-store"
        })
        if (res.ok) {
          const next = await res.json()
          const cur = window.__araneaAudio
          const alpha = 0.45
          cur.rms += alpha * ((Number(next.rms) || 0) - cur.rms)
          cur.bass += alpha * ((Number(next.bass) || 0) - cur.bass)
          cur.mid += alpha * ((Number(next.mid) || 0) - cur.mid)
          cur.treble += alpha * ((Number(next.treble) || 0) - cur.treble)
          cur.active = Boolean(next.active) || cur.rms > 0.02
        }
      } catch {
        /* Degrade silently to idle animation if telemetry is unavailable. */
      } finally {
        inflight = false
      }
    }
    timers.push(setInterval(pollAudio, 65))
  }
  window.addEventListener("pagehide", stopTimers, { once: true })
  function failure() {
    if (failed) return
    failed = true
    void notify("failed", "Unable to render the local scene.")
  }
  window.addEventListener("error", failure)
  window.addEventListener("unhandledrejection", failure)
  const observer = new MutationObserver(() => {
    if (document.body.dataset.error) failure()
    if (!ready && document.body.dataset.ready === "true") {
      ready = true
      void notify("ready")
    }
  })
  observer.observe(document.body, {
    attributes: true,
    attributeFilter: ["data-ready", "data-error"]
  })
  async function dismiss() {
    if (closed) return
    closed = true
    await notify("dismiss")
    window.close()
  }
  window.addEventListener("keydown", dismiss)
  window.addEventListener("pointerdown", dismiss)
  let origin = null
  const armedAt = performance.now() + 1500
  window.addEventListener("pointermove", (event) => {
    if (performance.now() < armedAt || !origin) {
      origin = [event.clientX, event.clientY]
      return
    }
    if (Math.hypot(event.clientX - origin[0], event.clientY - origin[1]) > 20) dismiss()
  })
  setTimeout(() => {
    if (document.body.dataset.ready !== "true") {
      failure()
      document.getElementById("status").textContent =
        "Unable to start the preview. Press Escape to close."
    }
  }, 20000)
})()
