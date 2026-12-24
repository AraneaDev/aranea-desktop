// One monitor's dock window. Reads from Hyprland what the monitor is showing
// and hands it to DockSurface.qml, which draws the dock and decides when it is
// out. Under a fullscreen window it stays mapped and as it was, since the
// compositor keeps it out of sight: mapping it again would bring the dock in
// several frames late on the way back to a workspace that shows it.
// PanelWindow is provided at runtime.
// qmllint disable uncreatable-type
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons as Commons
import "DockLogic.js" as Logic

PanelWindow {
  id: window

  // The dock's state (Dock.qml).
  required property var dock
  // Hyprland's monitor for this screen.
  readonly property var monitor: Hyprland.monitorFor(window.screen)
  // The workspace it shows, or null.
  readonly property var workspace: window.monitor ? window.monitor.activeWorkspace : null
  // That workspace's id, or -1.
  readonly property int workspaceId: window.workspace ? window.workspace.id : -1
  // The windows on that workspace. One minimized to the dock waits on a
  // workspace of its own, so it is not among them.
  readonly property var windows: window.windowsHere()

  // The windows on the workspace, worked out afresh.
  function windowsHere(): var {
    return Hyprland.toplevels.values.filter(function (toplevel) {
      return toplevel.workspace && toplevel.workspace.id === window.workspaceId
    })
  }

  // The most fullscreen window among some, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  function fullscreenAmong(windows): int {
    return windows.reduce(function (mode, toplevel) {
      var ipc = toplevel.lastIpcObject
      return Math.max(mode, ipc && ipc.fullscreen ? ipc.fullscreen : 0)
    }, 0)
  }

  // Where this window sits on its screen: against its edge, clear of the space
  // that other surfaces such as the bar keep.
  function origin(): point {
    var reserved = Logic.reservedSpace(window.monitor)
    var position = window.dock.config.position
    return Qt.point(position === "right" ? window.screen.width - reserved.right - window.width : reserved.left, position === "bottom" ? window.screen.height - reserved.bottom - window.height : reserved.top)
  }

  visible: surface.present
  color: "transparent"
  // Omarchy's own name for this surface: its no-animation rule and the blur
  // that `omarchy-dock sync-glass` turns on both go by it.
  WlrLayershell.namespace: "omarchy-dock"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Kept clear of the bar's reserved edge, without reserving one of its own:
  // floating windows go where they are put.
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0

  anchors {
    top: surface.position !== "bottom"
    bottom: surface.position !== "top"
    left: surface.position !== "right"
    right: surface.position !== "left"
  }

  implicitWidth: surface.vertical ? surface.depth : 0
  implicitHeight: surface.vertical ? 0 : surface.depth

  mask: Region {
    item: surface.contentShown ? surface.body : null

    Region {
      item: surface.shown && surface.reveal.autohide ? surface.edge : null
    }
    Region {
      item: surface.menus.menu.visible ? surface.menus.menu : null
    }
    Region {
      item: surface.menus.submenu.visible ? surface.menus.submenu : null
    }
  }

  HyprlandFocusGrab {
    active: surface.menus.open
    windows: [window]
    onCleared: surface.menus.close()
  }

  // Right-to-left languages read this window mirrored.
  Binding {
    target: window.contentItem
    property: "LayoutMirroring.enabled"
    value: Commons.I18n.rightToLeft
  }
  Binding {
    target: window.contentItem
    property: "LayoutMirroring.childrenInherit"
    value: true
  }

  DockSurface {
    id: surface
    anchors.fill: parent
    dock: window.dock
    screen: window.screen
    monitorName: window.monitor ? window.monitor.name : ""
    monitorFocused: !!window.monitor && window.monitor.focused
    workspaceId: window.workspaceId
    hasWorkspace: !!window.workspace
    occupied: window.windows.length > 0
    fullscreenMode: window.fullscreenAmong(window.windows)
    screenOrigin: window.origin
    // Asked in the middle of a switch of workspace, when the properties above
    // may not have caught up with it yet.
    covered: function () {
      return window.fullscreenAmong(window.windowsHere()) >= 2
    }
  }
}
