// Keeps a layer-shell overlay transparent until the compositor has configured
// its geometry and fractional scale (bounded by a fallback if monitor focus
// or scale lags), preventing first-frame mis-scaled flashes on fractional-scale
// outputs.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Item {
  id: gate

  // Owning PanelWindow whose contentItem opacity and Wayland readiness are watched.
  required property var window
  // True while the window is mapped; resets once the window unmaps after close.
  property bool active: false
  // Fullscreen overlays wait for width/height to match their target screen.
  property bool fullscreen: true
  // Bounded fallback if monitor focus or fractional scale lags.
  property int fallbackMs: 250
  // True once geometry and fractional scale have settled for this mapping.
  property bool revealed: false

  // True once targetMonitor has matched Hyprland.focusedMonitor for this mapping.
  property bool focusConfirmed: false
  // True once the bounded fallback timer allows reveal without strict scale readiness.
  property bool fallbackReady: false

  visible: false

  // Filters out synthetic fallback screens before a real output is attached.
  function isRealScreen(candidate): bool {
    return !!candidate && !!candidate.name && candidate.name !== "FALLBACK" && candidate.width > 0 && candidate.height > 0
  }

  // Real output currently hosting this window, or null until mapped onto one.
  readonly property var targetScreen: {
    if (!gate.active || !gate.window)
      return null
    let candidate = gate.window.screen
    if (!gate.isRealScreen(candidate))
      return null
    let screens = Quickshell.screens
    for (let i = 0; i < screens.length; i++) {
      if (screens[i] === candidate)
        return candidate
    }
    return null
  }

  // Hyprland monitor list; empty on non-Hyprland compositors (e.g. headless sway).
  readonly property var hyprlandMonitors: Hyprland.monitors ? Hyprland.monitors.values : []

  // Hyprland monitor record matching targetScreen, or null when unavailable.
  readonly property var targetMonitor: {
    let candidate = gate.targetScreen
    if (!candidate)
      return null
    let monitors = gate.hyprlandMonitors
    for (let i = 0; i < monitors.length; i++) {
      if (monitors[i].name === candidate.name)
        return monitors[i]
    }
    return null
  }

  // Surface has a backing native window and a configured non-1x1 size.
  readonly property bool surfaceReady: gate.active && !!gate.window && !!gate.window.backingWindowVisible && gate.window.width > 1 && gate.window.height > 1

  // Fullscreen surfaces wait for exact output logical dimensions so no smaller frame stretches.
  readonly property bool geometryReady: gate.surfaceReady && !!gate.targetScreen && (!gate.fullscreen || (gate.window.width === gate.targetScreen.width && gate.window.height === gate.targetScreen.height))

  // Under Hyprland, wait until Qt's fractional devicePixelRatio matches the monitor scale
  // in 1/120 protocol units; non-Hyprland compositors proceed once geometry is ready.
  readonly property bool scaleReady: gate.hyprlandMonitors.length === 0 || (!!gate.targetMonitor && (gate.focusConfirmed || gate.targetMonitor === Hyprland.focusedMonitor) && Math.round(gate.window.devicePixelRatio * 120) === Math.round(gate.targetMonitor.scale * 120))

  // Strict Wayland readiness before applying the bounded fallback.
  readonly property bool strictReady: gate.geometryReady && gate.scaleReady

  // Ready to reveal on the next event-loop turn.
  readonly property bool contentReady: gate.strictReady || (gate.surfaceReady && gate.fallbackReady)

  // Starts or cancels the bounded reveal fallback timer.
  function syncFallback(): void {
    if (!gate.surfaceReady || gate.strictReady || gate.revealed) {
      gate.fallbackReady = false
      fallbackTimer.stop()
    } else if (!gate.fallbackReady && !fallbackTimer.running) {
      fallbackTimer.start()
    }
  }

  // Reveals on the next turn once geometry and fractional scale notifications finish updating layout.
  function scheduleReveal(): void {
    if (gate.revealed || !gate.contentReady)
      return
    Qt.callLater(function () {
      if (gate.active && gate.contentReady && !gate.revealed) {
        gate.focusConfirmed = true
        gate.revealed = true
      }
    })
  }

  // Resets readiness tracking when the surface unmaps; refreshes monitors on map.
  onActiveChanged: {
    if (!gate.active) {
      gate.revealed = false
      gate.focusConfirmed = false
      gate.fallbackReady = false
      fallbackTimer.stop()
    } else {
      Hyprland.refreshMonitors()
      gate.syncFallback()
      gate.scheduleReveal()
    }
  }

  onSurfaceReadyChanged: gate.syncFallback()
  onGeometryReadyChanged: {
    if (!gate.geometryReady)
      gate.fallbackReady = false
    gate.syncFallback()
  }
  onStrictReadyChanged: gate.syncFallback()
  onContentReadyChanged: gate.scheduleReveal()

  // Refresh cached monitor scales if live DPR changes while active.
  Connections {
    target: gate.window && gate.window.devicePixelRatio !== undefined ? gate.window : null
    function onDevicePixelRatioChanged() {
      if (gate.active)
        Hyprland.refreshMonitors()
    }
  }

  // Bounded fallback prevents a missed wl_surface.enter from leaving an overlay invisible.
  Timer {
    id: fallbackTimer
    interval: gate.fallbackMs
    repeat: false
    onTriggered: if (gate.surfaceReady)
      gate.fallbackReady = true
  }

  // Opacity keeps keyboard focus and input handling active while waiting for scale/geometry.
  Binding {
    target: gate.window && gate.window.contentItem ? gate.window.contentItem : null
    property: "opacity"
    value: gate.revealed ? 1 : 0
    when: !!(gate.window && gate.window.contentItem)
  }
}
