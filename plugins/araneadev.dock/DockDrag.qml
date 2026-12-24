// An app being dragged along the dock: which slot it left, where it would land,
// and how far each slot steps aside to make room.
import QtQuick
import "DockLogic.js" as Logic

QtObject {
  id: drag

  // Length of a slot.
  required property int slotSize
  // How many apps there are.
  required property int count

  // The dragged app's slot, or -1.
  property int from: -1
  // The slot it would land in, or -1.
  property int to: -1
  // How far the pointer has taken it.
  property real offset: 0
  // Whether a drag is on.
  readonly property bool active: drag.from >= 0
  // Off while a drop resets the slots: they snap to where the reorder puts them
  // rather than sliding back from where they stepped aside.
  property bool animated: true
  // After a drop the slots have moved under a pointer that has not, so what
  // they think is hovered is stale until it moves again.
  property bool hoverStale: false
  // Where the pointer was at the drop.
  property point dropPoint: Qt.point(0, 0)

  // Follows the pointer with the app in a slot. The landing slot is set first:
  // with the dragged slot set and no landing slot yet, every slot before it
  // would step aside for a moment.
  function follow(index: int, distance: real): void {
    drag.to = Logic.dropIndex(index, distance, drag.slotSize, drag.count)
    drag.offset = distance
    drag.from = index
  }

  // Ends the drag, with the pointer at a point.
  function end(point): void {
    drag.animated = false
    Qt.callLater(function () {
      drag.animated = true
    })
    drag.dropPoint = point
    drag.hoverStale = true
    drag.from = -1
    drag.to = -1
    drag.offset = 0
  }

  // How far a slot stands from its place: the dragged one follows the pointer,
  // and those between where it was and where it would land step aside.
  function shiftOf(index: int): real {
    if (!drag.active)
      return 0
    if (index === drag.from)
      return drag.offset
    if (drag.from < index && index <= drag.to)
      return -drag.slotSize
    return drag.to <= index && index < drag.from ? drag.slotSize : 0
  }
}
