// Each workspace's layout, read once and kept. It only changes through the
// layout commands, which ask the dock to refresh, or a config reload. A refresh
// reads every layout again but keeps the old ones until the new ones arrive: a
// theme switch reloads the config, and clearing them would hide the dock in the
// middle of the switch.
import QtQuick
import Quickshell.Hyprland
import Quickshell.Io

Item {
  id: layouts

  // The layouts known, by workspace id: floating, dwindle or scrolling.
  property var modes: ({})
  // Workspaces read, or waiting to be, since the last refresh.
  property var asked: ({})
  // Workspaces waiting to be read.
  property var queue: []
  // Counts the refreshes, to drop an answer from before one.
  property int generation: 0

  // Whether a workspace floats its windows.
  function isFloating(workspaceId: int): bool {
    return layouts.modes[workspaceId] === "floating"
  }

  // Reads a workspace's layout unless it was already.
  function read(workspaceId: int): void {
    if (!(workspaceId >= 1) || layouts.asked[workspaceId])
      return
    layouts.asked[workspaceId] = true
    layouts.queue.push(workspaceId)
    layouts.readNext()
  }

  // Starts on the next workspace in the queue.
  function readNext(): void {
    if (reader.running || layouts.queue.length === 0)
      return
    reader.workspaceId = layouts.queue.shift()
    reader.generation = layouts.generation
    reader.command = ["omarchy-hyprland-workspace-layout-current", String(reader.workspaceId)]
    reader.running = true
  }

  // Keeps the answer for a workspace; one from before a refresh may predate the
  // change, and a failed read is tried again the next time it is asked for.
  function store(workspaceId: int, generation: int, mode: string): void {
    if (generation !== layouts.generation)
      return
    if (!mode) {
      delete layouts.asked[workspaceId]
      return
    }
    var next = Object.assign({}, layouts.modes)
    next[workspaceId] = mode
    layouts.modes = next
  }

  // Reads every layout again: the ones in view first, then the rest, so the
  // dock shows or hides the moment the user switches to one.
  function refresh(): void {
    layouts.asked = ({})
    layouts.queue = []
    layouts.generation++
    Hyprland.monitors.values.forEach(function (monitor) {
      if (monitor.activeWorkspace)
        layouts.read(monitor.activeWorkspace.id)
    })
    Hyprland.workspaces.values.forEach(function (workspace) {
      layouts.read(workspace.id)
    })
  }

  Component.onCompleted: layouts.refresh()

  Process {
    id: reader
    // The workspace being read.
    property int workspaceId: -1
    // The refresh it was read for.
    property int generation: 0
    stdout: StdioCollector {
      onStreamFinished: layouts.store(reader.workspaceId, reader.generation, text.trim())
    }
    // Deferred: the process still reports running while it signals exit.
    // qmllint disable signal-handler-parameters
    onExited: Qt.callLater(layouts.readNext)
    // qmllint enable signal-handler-parameters
  }

  Connections {
    target: Hyprland
    // A config reload can change layouts, and Hyprland's window and workspace
    // lists do not follow fullscreen on their own.
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "configreloaded")
        layouts.refresh()
      else if (name === "fullscreen") {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
      }
    }
  }
}
