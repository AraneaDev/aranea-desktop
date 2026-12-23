// Aranea speed test: one card for the internet and the disk, replacing
// Omarchy's two (omarchy.speedtest and, through araneadev.disk-speedtest,
// omarchy.disk-speedtest). Holds the state; SpeedCard.qml draws it and
// SpeedTestWindow.qml puts it on screen.
import QtQuick
import Quickshell.Io
import "SpeedLogic.js" as SpeedLogic

Item {
  id: root

  // Shell host reference injected by Omarchy for hiding this card.
  property var shell: null
  // Plugin manifest injected by Omarchy.
  property var manifest: null
  // The test shown when the card opens.
  property string startMode: "internet"
  // The test now shown, "internet" or "disk".
  property string mode: startMode
  // Whether the card is shown.
  property bool opened: false
  // Whether to create the on-screen window; offscreen tests disable this.
  property bool windowEnabled: true
  // Instantiated window, or null when running offscreen.
  property var view: null
  // The connection under test, e.g. "Home · Wi-Fi 5GHz".
  property string connection: ""
  // Free bytes on the disk under test, as printed by df.
  property string freeBytes: ""
  // The internet test.
  readonly property alias internet: internetRun
  // The disk test.
  readonly property alias disk: diskRun
  // The test now shown.
  readonly property var current: mode === "disk" ? diskRun : internetRun
  // What the test measures: the connection or the disk.
  readonly property string subject: mode === "disk" ? SpeedLogic.diskLine(diskRun.name, freeBytes) : connection
  // What Enter does.
  readonly property string action: SpeedLogic.actionText(current.running, current.measured)

  // Opens the card. The internet test starts at once, since opening it is
  // asking for it; the disk test writes to the disk, so it waits for Run.
  function open(payloadJson): void {
    var payload = ({})
    try {
      payload = JSON.parse(payloadJson || "{}") || ({})
    } catch (e) {
      payload = ({})
    }
    internetRun.reset()
    diskRun.reset()
    connection = String(payload.connection || "")
    mode = startMode
    opened = true
    if (windowEnabled) {
      statusProc.running = true
      freeProc.running = true
    }
    if (mode === "internet")
      internetRun.start()
    Qt.callLater(root.focusKeys)
  }

  // Closes the card and stops whatever is measuring.
  function close(): void {
    opened = false
    internetRun.stop()
    diskRun.stop()
  }

  // Closes the card and tells the host.
  function dismiss(): void {
    close()
    if (shell && typeof shell.hide === "function")
      shell.hide((manifest && manifest.id) || "araneadev.speedtest")
  }

  // Gives keyboard focus to the window when attached.
  function focusKeys(): void {
    if (view && typeof view.focusKeys === "function")
      view.focusKeys()
  }

  // Shows the other test, stopping this one so they never disturb each other.
  function showMode(next: string): void {
    if (next === mode)
      return
    current.stop()
    mode = next
  }

  // Starts or stops the shown test.
  function toggleRun(): void {
    if (current.running)
      current.stop()
    else
      current.start()
  }

  // Handles a key press; returns true when consumed.
  function handleKey(event): bool {
    if (event.key === Qt.Key_Escape) {
      dismiss()
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
      // A held key must not start and stop the test over and over.
      if (!event.isAutoRepeat)
        toggleRun()
      return true
    }
    if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab || event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
      if (!event.isAutoRepeat)
        showMode(mode === "disk" ? "internet" : "disk")
      return true
    }
    return false
  }

  SpeedRun {
    id: internetRun
    mode: "internet"
  }

  SpeedRun {
    id: diskRun
    mode: "disk"
  }

  Process {
    id: statusProc
    command: ["omarchy-network-status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.connection = SpeedLogic.connectionLine(text) || root.connection
    }
  }

  // The disk test works in this folder, so this is the disk it measures.
  Process {
    id: freeProc
    command: ["bash", "-c", "df -B1 --output=avail \"${XDG_CACHE_HOME:-$HOME/.cache}\""]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.freeBytes = String(text || "").trim()
    }
  }

  Component.onCompleted: {
    if (!windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("SpeedTestWindow.qml"))
    if (component.status === Component.Ready)
      view = component.createObject(root, {
        host: root
      })
    else
      console.warn("speed test window:", component.errorString())
  }
}
