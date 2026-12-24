// Aranea Wi-Fi sharing: the connected network as a QR code, replacing
// Omarchy's card (omarchy.wifiqr). Holds the state; WifiQrCard.qml draws it
// and WifiQrWindow.qml puts it on screen. The password is read only when
// asked for and forgotten when the card closes.
import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import "QrLogic.js" as QrLogic

Item {
  id: root

  // Shell host reference injected by Omarchy for hiding this card.
  property var shell: null
  // Plugin manifest injected by Omarchy.
  property var manifest: null
  // Whether the card is shown.
  property bool opened: false
  // Whether to create the on-screen window; offscreen tests disable this.
  property bool windowEnabled: true
  // Instantiated window, or null when running offscreen.
  property var view: null

  // Command that prints the code; an interface may be appended.
  property var codeCommand: ["omarchy-network-qr", "--meta"]
  // Command that prints the password; the interface is appended.
  property var passwordCommand: ["omarchy-network-password"]
  // Reads the password and copies it, marked secret so clipboard history
  // skips it. It never becomes an argument, and a failed read leaves the
  // clipboard alone. The password command and interface are appended.
  property var copyCommand: ["bash", "-c", "secret=$(\"$@\") && [[ -n $secret ]] && printf %s \"$secret\" | wl-copy --sensitive", "copy-password"]

  // Name of the shared network.
  property string ssid: ""
  // Interface the code was made for.
  property string iface: ""
  // Whether the network has a password.
  property bool secured: false
  // Modules per side of the code, 0 without one.
  property int codeSize: 0
  // Dark runs of the code, in modules.
  property var codeRuns: []
  // Why there is no code, "" otherwise.
  property string error: ""
  // The password while it is on the card, else "".
  property string password: ""
  // What the last password action reported: "Copied" or a failure.
  property string notice: ""
  // Whether the notice is a failure.
  property bool noticeFailed: false
  // Counts openings, so an answer for an earlier one is dropped.
  property int generation: 0
  // Interface asked for by the latest opening.
  property string wantedIface: ""

  // Whether a code is on the card.
  readonly property bool ready: codeSize > 0
  // Whether the password is on the card.
  readonly property bool passwordVisible: password !== ""

  // Opens the card and makes a fresh code, for payload.iface when given.
  function open(payloadJson): void {
    var payload = ({})
    try {
      payload = JSON.parse(payloadJson || "{}") || ({})
    } catch (e) {
      payload = ({})
    }
    clear()
    ssid = String(payload.ssid || "")
    wantedIface = QrLogic.safeIface(payload.iface)
    opened = true
    if (!codeProc.running)
      generate()
    Qt.callLater(root.focusKeys)
  }

  // Closes the card and forgets the network, the code and the password.
  function close(): void {
    opened = false
    clear()
  }

  // Closes the card and tells the host.
  function dismiss(): void {
    close()
    if (shell && typeof shell.hide === "function")
      shell.hide((manifest && manifest.id) || "araneadev.wifiqr")
  }

  // Gives keyboard focus to the window when attached.
  function focusKeys(): void {
    if (view && typeof view.focusKeys === "function")
      view.focusKeys()
  }

  // Drops everything known and disowns the commands still running.
  function clear(): void {
    generation += 1
    codeProc.running = false
    passwordProc.running = false
    ssid = ""
    iface = ""
    secured = false
    codeSize = 0
    codeRuns = []
    error = ""
    password = ""
    notice = ""
    noticeFailed = false
  }

  // Runs the code helper for the latest opening.
  function generate(): void {
    codeProc.owner = generation
    codeProc.command = wantedIface ? codeCommand.concat([wantedIface]) : codeCommand
    codeProc.running = true
  }

  // Shows the code from the helper's output.
  function takeCode(raw: string): void {
    var parsed = QrLogic.parseOutput(raw)
    if (parsed.size === 0)
      return
    ssid = parsed.ssid || ssid
    iface = parsed.iface
    secured = parsed.secured
    codeRuns = parsed.runs
    codeSize = parsed.size
    error = ""
  }

  // Shows or hides the password.
  function togglePassword(): void {
    if (!ready || !secured)
      return
    notice = ""
    noticeFailed = false
    if (passwordVisible) {
      password = ""
      return
    }
    if (passwordProc.running)
      return
    passwordProc.owner = generation
    passwordProc.command = passwordCommand.concat([iface])
    passwordProc.running = true
  }

  // Copies the password without showing it.
  function copyPassword(): void {
    if (!ready || !secured || copyProc.running)
      return
    copyProc.owner = generation
    copyProc.command = copyCommand.concat(passwordCommand, [iface])
    copyProc.running = true
  }

  // Reports a password action.
  function tell(message: string, failed: bool): void {
    notice = message
    noticeFailed = failed
  }

  // Handles a key press; returns true when consumed.
  function handleKey(event): bool {
    if (event.key === Qt.Key_Escape) {
      dismiss()
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
      if (!event.isAutoRepeat)
        togglePassword()
      return true
    }
    if (event.key === Qt.Key_C) {
      if (!event.isAutoRepeat)
        copyPassword()
      return true
    }
    return false
  }

  Process {
    id: codeProc
    // The opening this run belongs to.
    property int owner: 0
    // Both streams may end after a newer opening began.
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (codeProc.owner === root.generation)
        root.takeCode(text)
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (codeProc.owner === root.generation && !root.ready && String(text || "").trim() !== "")
        root.error = String(text).trim()
    }
    onExited: {
      if (codeProc.owner !== root.generation) {
        if (root.opened)
          Qt.callLater(root.generate)
        return
      }
      if (!root.ready && root.error === "")
        settle.restart()
    }
  }

  // Exit and stream end arrive in either order: only call it a failure once
  // the output had time to land.
  Timer {
    id: settle
    interval: 250
    onTriggered: if (root.opened && !root.ready && !codeProc.running && root.error === "")
      root.error = Commons.I18n.t("wifiqr.generateFailed")
  }

  Process {
    id: passwordProc
    // The opening this run belongs to.
    property int owner: 0
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (passwordProc.owner !== root.generation)
          return
        root.password = String(text || "").replace(/\r?\n$/, "")
        if (!root.passwordVisible)
          root.tell(Commons.I18n.t("wifiqr.passwordFailed"), true)
      }
    }
  }

  Process {
    id: copyProc
    // The opening this run belongs to.
    property int owner: 0
    onExited: function (exitCode) {
      if (copyProc.owner === root.generation)
        root.tell(exitCode === 0 ? "Password copied" : Commons.I18n.t("wifiqr.passwordFailed"), exitCode !== 0)
    }
  }

  Component.onCompleted: {
    if (!windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("WifiQrWindow.qml"))
    if (component.status === Component.Ready)
      view = component.createObject(root, {
        host: root
      })
    else
      console.warn("Wi-Fi sharing window:", component.errorString())
  }
}
