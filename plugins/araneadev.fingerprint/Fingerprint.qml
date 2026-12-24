// Aranea fingerprint setup, replacing Omarchy's (omarchy.fingerprint).
// Opening it registers the next free finger: one authorization prompt, then
// Omarchy's own helper installs, enrolls, verifies and switches on sudo,
// polkit and the lock screen, while PrintCard.qml shows how far it is. A
// registered finger signs off and closes by itself; closing earlier stops the
// run. The README shows how to look at it without touching the reader.
import QtQuick
import Quickshell
import qs.Commons as Commons

Item {
  id: root

  // Shell host reference injected by Omarchy for hiding this card.
  property var shell: null
  // Plugin manifest injected by Omarchy.
  property var manifest: null
  // Whether the setup was asked for.
  property bool requested: false
  // Whether the card shows: the authorization prompt comes first, on its own.
  readonly property bool opened: requested && enrollment.phase !== "idle" && enrollment.phase !== "auth"
  // Whether to create the on-screen window; offscreen tests disable this.
  property bool windowEnabled: true
  // Instantiated window, or null when running offscreen.
  property var view: null
  // The registration itself.
  readonly property alias enrollment: enrollmentRun

  onOpenedChanged: if (opened)
    Qt.callLater(root.focusKeys)

  // Opens the setup and starts registering a finger.
  function open(payloadJson): void {
    var payload = ({})
    try {
      payload = JSON.parse(payloadJson || "{}") || ({})
    } catch (e) {
      payload = ({})
    }
    enrollmentRun.demo = payload.demo === true || payload.demo === "fail"
    enrollmentRun.demoFails = payload.demo === "fail"
    enrollmentRun.cancel()
    requested = true
    enrollmentRun.begin()
  }

  // Closes the card and stops a run in flight.
  function close(): void {
    requested = false
    farewell.stop()
    enrollmentRun.cancel()
  }

  // Closes the card and tells the host.
  function dismiss(): void {
    close()
    if (shell && typeof shell.hide === "function")
      shell.hide((manifest && manifest.id) || "araneadev.fingerprint")
  }

  // Gives keyboard focus to the window when attached.
  function focusKeys(): void {
    if (view && typeof view.focusKeys === "function")
      view.focusKeys()
  }

  // Starts over after a failure.
  function retry(): void {
    if (enrollmentRun.phase === "failed")
      enrollmentRun.begin()
  }

  // Handles a key press; returns true when consumed.
  function handleKey(event): bool {
    if (event.key === Qt.Key_Escape) {
      dismiss()
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (!event.isAutoRepeat)
        retry()
      return true
    }
    return false
  }

  // Opens what explains a failure the status line can't, then closes.
  function explainFailure(kind: string): void {
    if (!requested || kind === "" || kind === "line")
      return
    if (kind === "terminal")
      Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy-setup-security-fingerprint --terminal"])
    else
      Quickshell.execDetached(["setsid", "uwsm-app", "--", "xdg-terminal-exec", "--app-id=org.omarchy.terminal", "--title=Omarchy", "-e", "less", "+G", enrollmentRun.logPath])
    // Closing resets the failure being answered here, so let it settle first.
    Qt.callLater(root.dismiss)
  }

  Enrollment {
    id: enrollmentRun
    reason: Commons.I18n.t("fingerprint.authorize")
    // A dismissed authorization prompt ends it: nothing was shown yet.
    onDismissedChanged: if (dismissed && root.requested)
      Qt.callLater(root.dismiss)
    onFailureKindChanged: root.explainFailure(failureKind)
    onPhaseChanged: phase === "done" ? farewell.restart() : farewell.stop()
  }

  // Leaves the result up long enough to read.
  Timer {
    id: farewell
    objectName: "farewell"
    interval: 1600
    onTriggered: root.dismiss()
  }

  Component.onCompleted: {
    if (!windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("FingerprintWindow.qml"))
    if (component.status === Component.Ready)
      view = component.createObject(root, {
        host: root
      })
    else
      console.warn("fingerprint window:", component.errorString())
  }
}
