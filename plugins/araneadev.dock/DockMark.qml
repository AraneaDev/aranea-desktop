// The mark beside an app's icon, on the side of the screen edge: a mint dot for
// a running app, a mint line for the active one, a hollow dot for one that is
// minimized and a pulsing dot for one that is starting (the slot fades it). No glow.
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Item {
  id: mark

  // launching, active, running, minimized or none.
  required property string kind
  // The edge the dock sits on.
  required property string position
  // The icon's place.
  required property rect icon
  // Whether the dock runs down a side.
  readonly property bool vertical: mark.position === "left" || mark.position === "right"
  // Thickness of the mark; a hollow dot needs a pixel more to read as one.
  readonly property int thickness: Style.space(mark.kind === "minimized" ? 4 : 3)
  // Length along the dock.
  readonly property int length: mark.kind === "active" ? Style.space(14) : mark.thickness
  // Room between the icon and its mark; more is left to the shelf's edge.
  readonly property int across: Style.space(1)

  objectName: "dockMark"
  visible: mark.kind !== "none"
  width: mark.vertical ? mark.thickness : mark.length
  height: mark.vertical ? mark.length : mark.thickness
  x: mark.position === "left" ? mark.icon.x - mark.across - width : mark.position === "right" ? mark.icon.x + mark.icon.width + mark.across : mark.icon.x + (mark.icon.width - width) / 2
  y: mark.position === "top" ? mark.icon.y - mark.across - height : mark.position === "bottom" ? mark.icon.y + mark.icon.height + mark.across : mark.icon.y + (mark.icon.height - height) / 2

  Rectangle {
    anchors.fill: parent
    radius: mark.thickness / 2
    color: mark.kind === "minimized" ? "transparent" : Aranea.DesignTokens.accent
    border.width: mark.kind === "minimized" ? 1 : 0
    border.color: Aranea.DesignTokens.accent
  }
}
