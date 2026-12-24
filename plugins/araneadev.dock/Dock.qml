// Aranea dock: Omarchy's app dock (omarchy.dock) on Aranea glass. This is the
// service: it holds the state and answers the `omarchy.dock` calls; its parts
// do the work and DockScreens.qml draws it on every monitor. Pinned apps,
// running apps, minimized windows and a button for the app grid.
import QtQuick
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import "DockItems.js" as Items

Item {
  id: root

  // Scoped shell object from the host.
  property var shell: null
  // This plugin's manifest, from the host.
  property var manifest: null
  // Whether to create the on-screen windows; tests switch it off.
  property bool windowEnabled: true
  // Runs a detached shell command; tests replace it with a recorder.
  property var run: function (command) {
    Util.execDetached(command)
  }
  // Runs a Hyprland dispatcher; tests replace it with a recorder.
  property var dispatch: function (command) {
    Hyprland.dispatch(command)
  }
  // The windows, once created; null offscreen.
  property var view: null

  // The dock settings in shell.json.
  readonly property alias config: configObject
  // The apps, their order and their pins.
  readonly property alias apps: appsObject
  // Apps that are starting.
  readonly property alias launches: launchesObject
  // Each workspace's layout.
  readonly property alias layouts: layoutsObject
  // The outline of a dock being dragged to another edge.
  readonly property alias move: moveObject

  // The bar's edge, which the dock keeps off; a hidden bar holds none.
  readonly property string barEdge: root.shell && root.shell.bar && !root.shell.bar.barHidden ? String(root.shell.bar.position || "top") : ""

  // Hyprland blurs behind the dock only while its toggle follows a dock that is
  // turned on and may show its shelf, so whatever wrote shell.json, the dock
  // brings it along, from its first start onwards.
  readonly property bool blurred: root.config.background !== "none" && root.config.visibility !== "off"
  onBlurredChanged: root.syncGlass()

  // Matches Hyprland's blur to the background setting.
  function syncGlass(): void {
    root.run("omarchy-dock sync-glass")
  }

  // Asks Aranea's app grid (araneadev.menu) for something, as { ran, output };
  // ran is false while the grid is not loaded. A binding that asks is worked out
  // again when the grid comes or goes.
  function askGrid(method: string, args): var {
    return Commons.IpcRegistry.revision >= 0 ? Commons.IpcRegistry.call("araneadev.apps", method, args) : null
  }

  // Opens or toggles Aranea's app grid. Without Aranea's menu there is none, and
  // the menu that took over finds the apps in its search.
  function showApps(method: string): void {
    if (!root.askGrid(method, []).ran)
      root.run("omarchy-menu summon")
  }

  // Opens the app grid in place of the menu.
  function openApps(): void {
    if (root.shell)
      root.shell.hide("omarchy.menu")
    root.showApps("open")
  }

  // Closes the app grid; the host calls this when it closes every surface.
  function closeApps(): void {
    root.askGrid("close", [])
  }

  // Reads every workspace's layout again.
  function refresh(): void {
    root.layouts.refresh()
  }

  // Launches an app and marks it as starting.
  function launch(item): void {
    if (!root.apps.entryFor(item))
      return
    root.launches.start(item)
    root.apps.launch(item)
  }

  // Answers a click: brings a window of the app forward, or launches it.
  function activate(item): void {
    if (!item)
      return
    var index = Items.pickClickWindow(root.apps.clickModes[item.key] || "", item.windows.map(function (window) {
      return {
        workspaceId: window.workspaceId,
        minimized: window.minimized,
        activated: window.toplevel.activated
      }
    }), focuser.workspaceId)
    if (index < 0)
      root.launch(item)
    else
      focuser.bringForward(item.windows[index])
  }

  // Closes every window of an app.
  function quit(item): void {
    if (!item)
      return
    item.windows.slice().forEach(function (window) {
      window.toplevel.close()
    })
  }

  DockConfig {
    id: configObject
  }

  DockApps {
    id: appsObject
    config: configObject
    askGrid: root.askGrid
    run: root.run
    onItemsSynced: launchesObject.settle()
  }

  DockLaunches {
    id: launchesObject
    apps: appsObject
  }

  DockFocus {
    id: focuser
    dispatch: root.dispatch
  }

  DockLayouts {
    id: layoutsObject
  }

  // Where a dragged dock would land, for the outline that previews it.
  QtObject {
    id: moveObject
    // The screen it is on, or null when none is dragged.
    property var screen: null
    // The edge it would land on.
    property string edge: ""
    // The shelf's length and thickness.
    property size shelf: Qt.size(0, 0)
  }

  Commons.ShellIpc {
    id: dockIpc
    target: "omarchy.dock"

    // The layout commands call this after changing a workspace's mode.
    function refresh(): void {
      root.refresh()
    }
    // Opens or closes the app grid. Aranea's grid puts its own handler first, so
    // this one only answers while the grid is not there.
    function apps(): void {
      root.showApps("toggle")
    }
  }

  Component.onCompleted: {
    root.syncGlass()
    if (!root.windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("DockScreens.qml"))
    if (component.status === Component.Ready)
      root.view = component.createObject(root, {
        dock: root
      })
    else
      console.warn("dock: windows failed to load:", component.errorString())
  }
}
