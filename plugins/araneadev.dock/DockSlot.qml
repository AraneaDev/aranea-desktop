// One place on the dock: the room for an icon with its pointer handling, and
// the gap at the screen edge. DockAppsSlot and DockAppSlot build on it.
import QtQuick

Item {
  id: slot

  // The dock's surface (DockSurface.qml).
  required property var surface
  // Whether the pointer lifts the icon. Only the dragged icon is lifted while a
  // drag is on; none of the others pop as it passes over them.
  readonly property bool hovered: pointer.containsMouse && !slot.surface.drag.hoverStale && !slot.surface.drag.active
  // Takes the clicks and drags.
  readonly property alias mouse: pointer
  // The icon's place in the slot.
  readonly property point iconAt: Qt.point(slot.surface.slotInset.x + slot.surface.iconInset, slot.surface.slotInset.y + slot.surface.iconInset)
  // Icons pop away from the screen edge.
  readonly property int popOrigin: slot.surface.position === "top" ? Item.Top : slot.surface.position === "left" ? Item.Left : slot.surface.position === "right" ? Item.Right : Item.Bottom

  width: slot.surface.slotSize + (slot.surface.vertical ? slot.surface.gap : 0)
  height: slot.surface.slotSize + (slot.surface.vertical ? 0 : slot.surface.gap)

  MouseArea {
    id: pointer
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
  }
}
