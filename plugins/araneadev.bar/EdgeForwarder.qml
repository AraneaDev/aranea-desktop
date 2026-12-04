// The inset strip between the screen edge and the floating slab, made part
// of the bar again: sits behind the bar's widgets, so it only sees the
// strip, and hands a press or wheel to the widget at the nearest point on
// the slab (a WidgetButton: anything with pressed(button) and
// wheelMoved(delta) signals). The screen edge stays a target you can throw
// the pointer at.
import QtQuick

MouseArea {
  id: forwarder

  // The item holding the bar's widgets.
  property Item contentItem: null
  // The slab, in this item's coordinates; points outside it are moved onto it.
  property rect targetRect: Qt.rect(0, 0, width, height)

  // Whether ITEM takes forwarded input.
  function isTarget(item) {
    return !!item && typeof item.wheelMoved === "function" && typeof item.pressed === "function"
  }

  // The deepest widget under the slab point nearest (X, Y), or null.
  function targetAt(x, y) {
    if (!contentItem)
      return null
    var r = targetRect
    var px = Math.max(r.x + 1, Math.min(r.x + r.width - 1, x))
    var py = Math.max(r.y + 1, Math.min(r.y + r.height - 1, y))
    var item = contentItem
    var local = forwarder.mapToItem(contentItem, px, py)
    var found = null
    while (item) {
      let child = item.childAt(local.x, local.y)
      if (!child)
        break
      local = item.mapToItem(child, local.x, local.y)
      item = child
      if (isTarget(item))
        found = item
    }
    return found
  }

  acceptedButtons: Qt.AllButtons
  onPressed: function (mouse) {
    var target = forwarder.targetAt(mouse.x, mouse.y)
    if (target)
      target.pressed(mouse.button)
  }
  onWheel: function (wheel) {
    var target = forwarder.targetAt(wheel.x, wheel.y)
    if (target)
      target.wheelMoved(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x)
  }
}
