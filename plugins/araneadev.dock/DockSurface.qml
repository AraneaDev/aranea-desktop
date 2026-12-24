// One monitor's dock, drawn inside its window: the shelf, the strip of icons,
// the zone that brings an auto-hidden dock back, and the menus. What the
// monitor shows comes from DockWindow.qml, so tests can draw this on its own.
// Host Style.spacing exposes dynamic QObject tokens.
// qmllint disable missing-property
import QtQuick
import qs.Commons
import "DockLogic.js" as Logic

Item {
  id: dockSurface

  // The dock's state (Dock.qml).
  required property var dock
  // The screen this is on.
  property var screen: null
  // Hyprland's name for its monitor.
  property string monitorName: ""
  // Whether that monitor has the focus.
  property bool monitorFocused: true
  // The workspace it shows, or -1.
  property int workspaceId: -1
  // Whether it shows a workspace at all.
  property bool hasWorkspace: false
  // Whether that workspace has a window.
  property bool occupied: false
  // How fullscreen its most fullscreen window is: 1 is maximized, 2 and up
  // cover the dock.
  property int fullscreenMode: 0
  // Gives this item's place on the screen.
  property var screenOrigin: function () {
    return Qt.point(0, 0)
  }
  // Whether a fullscreen window is over the dock, worked out afresh.
  property var covered: function () {
    return dockSurface.fullscreenMode >= 2
  }

  // The edge the dock sits on.
  readonly property string position: dockSurface.dock.config.position
  // Whether it runs down a side.
  readonly property bool vertical: dockSurface.dock.config.vertical
  // Whether this workspace has a dock.
  readonly property bool present: dockSurface.dock.config.visibility !== "off" && (dockSurface.hasWorkspace || dockSurface.dock.layouts.isFloating(dockSurface.workspaceId))
  // Whether nothing covers it.
  readonly property bool shown: dockSurface.present && dockSurface.fullscreenMode < 2
  // Whether it is out, rather than tucked behind its edge.
  readonly property bool contentShown: dockSurface.shown && !dockSurface.reveal.tucked
  // Whether it stands on its shelf. An auto dock does once its workspace has a
  // window, and is clear on the wallpaper of an empty one.
  readonly property bool glassy: dockSurface.dock.config.background === "glassy" || (dockSurface.dock.config.background === "auto" && dockSurface.occupied)

  // Room between the slots and the screen edge, and around the menus.
  readonly property int gap: Style.spacing.xs
  // Side of an icon.
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  // Room around an icon in its slot; its mark sits in it.
  readonly property int iconInset: Style.spacing.lg
  // Length and depth of a slot, without the gap at the screen edge.
  readonly property int slotSize: dockSurface.iconSize + dockSurface.iconInset * 2
  // Where the slots start, past the gap when that comes first.
  readonly property point slotInset: Qt.point(dockSurface.position === "left" ? dockSurface.gap : 0, dockSurface.position === "top" ? dockSurface.gap : 0)
  // How deep the window is: the dock and room inward of it for its menus.
  readonly property int depth: dockSurface.gap + dockSurface.slotSize + (dockSurface.vertical ? menusObject.sideRoom : menusObject.room)

  // When an auto-hidden dock is out.
  readonly property alias reveal: revealObject
  // An app being dragged along the dock.
  readonly property alias drag: dragObject
  // The dock being dragged to another edge.
  readonly property alias mover: moverObject
  // The right-click menus.
  readonly property alias menus: menusObject
  // The strip of icons.
  readonly property alias body: stripItem
  // The zone along the screen edge.
  readonly property alias edge: edgeZone

  onWorkspaceIdChanged: if (dockSurface.dock)
    dockSurface.dock.layouts.read(dockSurface.workspaceId)
  Component.onCompleted: dockSurface.dock.layouts.read(dockSurface.workspaceId)
  onShownChanged: if (!dockSurface.shown) {
    menusObject.close()
    moverObject.end()
    revealObject.revealed = false
  }

  DockReveal {
    id: revealObject
    visibility: dockSurface.dock.config.visibility
    occupied: dockSurface.occupied
    maximized: dockSurface.fullscreenMode === 1
    hovered: stripItem.hovered || edgeHover.hovered
    busy: menusObject.open || dragObject.active || moverObject.active
  }

  DockDrag {
    id: dragObject
    slotSize: dockSurface.slotSize
    count: dockSurface.dock.apps.model.count
  }

  DockMover {
    id: moverObject
    surface: dockSurface
  }

  // The zone that brings an auto-hidden dock back and keeps it out. Tucked, it
  // is a strip along the screen edge, running past both ends of the dock so a
  // pointer aimed at the last icon still lands in it. Out, it reaches around
  // the dock by half its depth, so a pointer straying just off the icons does
  // not send the dock away.
  Item {
    id: edgeZone

    // How far it reaches past the dock.
    readonly property int margin: Math.round((dockSurface.slotSize + dockSurface.gap) / 2)
    // How far it reaches in from the screen edge.
    readonly property int depth: dockSurface.reveal.tucked ? (dockSurface.gap + Style.spacing.xxs) * 2 : dockSurface.gap + dockSurface.slotSize + margin
    // How long it is.
    readonly property int length: (dockSurface.vertical ? stripItem.height : stripItem.width) + margin * 2

    x: dockSurface.position === "left" ? 0 : dockSurface.position === "right" ? dockSurface.width - depth : stripItem.x - margin
    y: dockSurface.position === "top" ? 0 : dockSurface.position === "bottom" ? dockSurface.height - depth : stripItem.y - margin
    width: dockSurface.vertical ? depth : length
    height: dockSurface.vertical ? length : depth

    HoverHandler {
      id: edgeHover
      onHoveredChanged: if (hovered)
        revealObject.revealed = true
    }
  }

  DockShelf {
    surface: dockSurface
    strip: stripItem
    litSide: Logic.litSide(dockSurface.position)
  }

  DockStrip {
    id: stripItem
    surface: dockSurface
  }

  DockMenus {
    id: menusObject
    anchors.fill: parent
    surface: dockSurface
  }
}
