// One speed test: starts Omarchy's helper, follows its two halves and keeps
// the figures. The internet helper runs once per half; the disk helper
// streams both from one run.
import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import "SpeedLogic.js" as SpeedLogic

Item {
  id: run

  // "internet" or "disk".
  required property string mode
  // Builds the helper's command for a phase; tests replace it.
  property var commandFor: function (phase) {
    return run.mode === "disk" ? ["omarchy-disk-speedtest"] : ["omarchy-network-speedtest", phase]
  }
  // How long one internet half may take before it counts as stuck, in ms.
  property int watchdogMs: 20000

  // Whether a test is running, as the user sees it.
  property bool running: false
  // The half being measured, "" when idle.
  property string phase: ""
  // Figure of the first half (download or read).
  property real first: 0
  // Figure of the second half (upload or write).
  property real second: 0
  // Highest figure of this run; it sets the dial's scale.
  property real peak: 0
  // Model of the disk under test, once known.
  property string name: ""
  // Why the last run failed, "" otherwise.
  property string error: ""
  // The helper was told to stop, so its output and exit no longer count.
  property bool stopping: false
  // A run was asked for while the previous helper was still exiting.
  property bool pending: false

  // The two halves of this test, in order.
  readonly property var phases: SpeedLogic.PHASES[mode]
  // Whether there is a figure to show.
  readonly property bool measured: first > 0 || second > 0

  // Starts a fresh run.
  function start(): void {
    if (running)
      return
    error = ""
    first = 0
    second = 0
    peak = 0
    running = true
    if (helper.running)
      pending = true
    else
      startPhase(phases[0])
  }

  // Stops the traffic at once; figures measured so far stay.
  function stop(): void {
    watchdog.stop()
    pending = false
    running = false
    phase = ""
    if (helper.running) {
      stopping = true
      helper.running = false
    }
  }

  // Forgets the figures of an earlier run.
  function reset(): void {
    stop()
    first = 0
    second = 0
    peak = 0
    error = ""
  }

  // Launches the helper for a half.
  function startPhase(next: string): void {
    stopping = false
    phase = next
    helper.errorText = ""
    helper.command = commandFor(next)
    helper.running = true
    if (mode === "internet")
      watchdog.restart()
  }

  // Takes one line of the helper's output.
  function readLine(line: string): void {
    if (stopping || !running)
      return
    var said = SpeedLogic.parseLine(mode, phase, line)
    if (!said)
      return
    if (said.name) {
      name = said.name
      return
    }
    phase = said.phase
    if (said.phase === phases[0])
      first = said.value
    else
      second = said.value
    peak = Math.max(peak, said.value)
  }

  // Ends the run with a reason.
  function fail(reason: string): void {
    stop()
    error = reason || Commons.I18n.t(mode === "disk" ? "diskSpeedtest.failed" : "speedtest.failed")
  }

  // Moves on when the helper exits: a queued run, the second half, or done.
  function helperExited(exitCode: int): void {
    watchdog.stop()
    var stopped = stopping
    stopping = false
    if (pending) {
      pending = false
      Qt.callLater(function () {
        if (run.running)
          run.startPhase(run.phases[0])
      })
      return
    }
    if (stopped || !running)
      return
    if (exitCode !== 0) {
      fail(helper.errorText)
      return
    }
    if (mode === "internet" && phase === phases[0]) {
      startPhase(phases[1])
      return
    }
    phase = ""
    running = false
  }

  Component.onDestruction: stop()

  Process {
    id: helper
    // What the helper wrote to stderr.
    property string errorText: ""
    stdout: SplitParser {
      onRead: function (line) {
        run.readLine(line)
      }
    }
    // Exit and stream end arrive in either order, so a late reason replaces
    // the general message.
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        helper.errorText = String(text || "").trim()
        if (run.error !== "" && helper.errorText !== "")
          run.error = helper.errorText
      }
    }
    onExited: function (exitCode) {
      run.helperExited(exitCode)
    }
  }

  Timer {
    id: watchdog
    interval: run.watchdogMs
    onTriggered: run.fail("")
  }
}
