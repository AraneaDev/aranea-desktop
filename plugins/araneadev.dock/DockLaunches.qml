// Apps the dock just launched: each is marked as starting until a new window
// of it shows up, a bar panel opens (which is how some launches answer), or ten
// seconds pass.
import QtQuick
import Quickshell.Hyprland

Item {
  id: launches

  // The dock's apps (DockApps.qml).
  required property var apps
  // How long an app may take to show a window, in milliseconds.
  property int timeout: 10000
  // The launches still waited for, by key.
  property var pending: ({})
  // How many there are.
  readonly property int count: Object.keys(launches.pending).length

  // Whether an app is starting.
  function isLaunching(key: string): bool {
    return launches.pending[key] !== undefined
  }

  // Marks an app as starting.
  function start(item): void {
    var next = Object.assign({}, launches.pending)
    next[item.key] = {
      at: Date.now(),
      windows: item.windows.length
    }
    launches.pending = next
  }

  // Drops the launches that are over.
  function settle(): void {
    var next = {}
    for (let key in launches.pending) {
      let launch = launches.pending[key]
      let item = launches.apps.itemFor(key)
      if ((item ? item.windows.length : 0) <= launch.windows && Date.now() - launch.at <= launches.timeout)
        next[key] = launch
    }
    if (Object.keys(next).length !== launches.count)
      launches.pending = next
  }

  // Ends every wait when a bar panel opened.
  function layerOpened(namespace: string): void {
    if (namespace === "omarchy-keyboard-panel" && launches.count > 0)
      launches.pending = ({})
  }

  Timer {
    interval: 1000
    repeat: true
    running: launches.count > 0
    onTriggered: launches.settle()
  }

  Connections {
    target: Hyprland
    // Hyprland tells which layer opened; the host does not tell a plugin.
    function onRawEvent(event) {
      if (event && event.name === "openlayer")
        launches.layerOpened(String(event.data))
    }
  }
}
