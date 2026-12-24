// Where the dock would land while it is dragged by its apps button: a mint
// outline of the shelf on the nearest edge, jumping between edges as the pointer
// does. The dock itself does not move until the drop. Mapped only for the drag,
// covering the screen and letting every click through.
// Host Style exposes dynamic QObject tokens; PanelWindow is provided at runtime.
// qmllint disable missing-property
// qmllint disable uncreatable-type
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import "../araneadev.shared" as Aranea
import "DockLogic.js" as Logic

PanelWindow {
  id: preview

  // The dock's state (Dock.qml).
  required property var dock
  // The screen this preview is for. Its own `screen` settles as the window
  // maps, so reading that to decide whether to map loops back on itself.
  required property var showOn
  // The edge the dock would land on.
  readonly property string edge: preview.dock.move.edge
  // Whether it would run down a side.
  readonly property bool vertical: Logic.isVertical(preview.edge)
  // The space other surfaces, such as the bar, keep; the dock stays clear of it.
  readonly property var reserved: Logic.reservedSpace(Hyprland.monitorFor(preview.screen))

  visible: preview.dock.move.screen === preview.showOn && preview.edge !== ""
  color: "transparent"
  // Omarchy's own name for this surface, so its no-animation rule holds.
  WlrLayershell.namespace: "omarchy-dock-preview"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore
  mask: Region {}

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  Aranea.CutPlate {
    id: outline
    // Room between the outline and the edge.
    readonly property int gap: Style.spacing.xs + Style.spacing.xxs
    // The space kept on each side.
    readonly property var keep: preview.reserved

    x: preview.edge === "left" ? keep.left + gap : preview.edge === "right" ? preview.width - keep.right - gap - width : keep.left + Math.round((preview.width - keep.left - keep.right - width) / 2)
    y: preview.edge === "top" ? keep.top + gap : preview.edge === "bottom" ? preview.height - keep.bottom - gap - height : keep.top + Math.round((preview.height - keep.top - keep.bottom - height) / 2)
    width: preview.vertical ? preview.dock.move.shelf.height : preview.dock.move.shelf.width
    height: preview.vertical ? preview.dock.move.shelf.width : preview.dock.move.shelf.height
    cut: Aranea.Straylight.cut
    color: Qt.alpha(Aranea.Straylight.edgeStart, 0.14)
    endColor: Qt.alpha(Aranea.Straylight.edgeEnd, 0.14)
    borderColor: Aranea.Straylight.edgeStart
  }
}
