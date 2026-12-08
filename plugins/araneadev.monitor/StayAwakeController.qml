// Persistent keep-awake (idle inhibitor) commands and read generations;
// visibility stays in Panel. Talks to Omarchy's `idle` IPC service.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "DisplaysLogic.js" as DisplaysLogic

Item {
  id: root
  visible: false

  // Whether `omarchy-shell idle status` answered (the row hides otherwise).
  property bool stayAwakeAvailable: false
  // Whether stay-awake is manually enabled, as read.
  property bool stayAwakeOn: false
  // Whether an application currently holds a ScreenSaver inhibit.
  property bool stayAwakeAppInhibited: false
  // The keep-awake row's caption (DisplaysLogic.stayAwakeCaption).
  property string stayAwakeCaption: "Off"
  // The stay-awake state asked for but not yet confirmed by a re-read, or
  // null for none. Shown at once and pulsing busy.
  property var stayAwakePending: null
  // The state the running idle command will leave, so its exit handler can
  // run again when the latest request differs (last wins).
  property bool stayAwakeTarget: false
  // How many stay-awake commands have exited, and the count when the running
  // status read started: a read only settles a request when it started after
  // the last command exited.
  property int stayAwakeSerial: 0
  // See stayAwakeSerial.
  property int stayAwakeReadSerial: -1

  // Reads `omarchy-shell idle status` when it isn't already running.
  function readStayAwake() {
    if (!statusProc.running)
      statusProc.running = true
  }

  // Applies a status read: shows it, settles a request it confirms, and drops
  // any request once the read started after the last command exited.
  function applyStayAwake(text) {
    var state = DisplaysLogic.parseStayAwake(text)
    root.stayAwakeAvailable = state.available
    root.stayAwakeOn = state.enabled
    root.stayAwakeAppInhibited = state.appInhibited
    root.stayAwakeCaption = DisplaysLogic.stayAwakeCaption(state)
    if (typeof root.stayAwakePending !== "boolean" || toggleProc.running)
      return
    if (root.stayAwakePending === root.stayAwakeOn || root.stayAwakeReadSerial === root.stayAwakeSerial)
      root.stayAwakePending = null
  }

  // Flips keep-awake: the requested state is shown at once (stayAwakePending,
  // pulsing busy). A flip while the command runs only updates the target; the
  // exit handler runs again if the latest request differs (last wins).
  function toggleStayAwake() {
    var target = typeof root.stayAwakePending === "boolean" ? !root.stayAwakePending : !root.stayAwakeOn
    root.stayAwakePending = target
    if (toggleProc.running)
      return
    runStayAwake(target)
  }

  // Starts the idle IPC command that leaves keep-awake at TARGET.
  function runStayAwake(target) {
    root.stayAwakeTarget = target
    toggleProc.command = DisplaysLogic.stayAwakeCommand(target)
    toggleProc.running = true
  }

  // toggleProc exited with EXITCODE: runs again when the latest request
  // differs from what this command left; else a failure drops the request,
  // and the status is re-read either way.
  function stayAwakeExited(exitCode) {
    root.stayAwakeSerial++
    if (exitCode === 0 && typeof root.stayAwakePending === "boolean" && root.stayAwakePending !== root.stayAwakeTarget) {
      runStayAwake(root.stayAwakePending)
      return
    }
    if (exitCode !== 0)
      root.stayAwakePending = null
    readStayAwake()
  }

  // qmllint disable signal-handler-parameters
  Process {
    id: toggleProc
    onExited: function (exitCode) {
      root.stayAwakeExited(exitCode)
    }
  }

  // qmllint enable signal-handler-parameters

  // The idle status read; records which toggle exit it started after.
  Process {
    id: statusProc
    command: ["omarchy-shell", "idle", "status"]
    onRunningChanged: {
      if (statusProc.running)
        root.stayAwakeReadSerial = root.stayAwakeSerial
      else if (typeof root.stayAwakePending === "boolean" && !toggleProc.running && root.stayAwakeReadSerial !== root.stayAwakeSerial)
        Qt.callLater(root.readStayAwake)
    }
    stdout: StdioCollector {
      id: statusOut
      waitForEnd: true
      onStreamFinished: root.applyStayAwake(statusOut.text)
    }
  }
}
