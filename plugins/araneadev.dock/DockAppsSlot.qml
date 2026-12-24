// The apps button: Aranea's spider. A click opens the app grid, a right click
// the dock's settings, and a drag takes the whole dock to another screen edge.
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

DockSlot {
  id: slot

  // Where the press began.
  property point pressPoint: Qt.point(0, 0)
  // Whether the press became a drag, whose release is no click.
  property bool dragged: false

  objectName: "dockAppsSlot"
  mouse.cursorShape: slot.surface.mover.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor

  // A drag dropped away from the button is followed by no click to clear its
  // mark, so any press outside a drag starts clean. Only the left button drags.
  mouse.onPressed: function (event) {
    if (!slot.surface.mover.active)
      slot.dragged = false
    if (event.button === Qt.LeftButton)
      slot.pressPoint = Qt.point(event.x, event.y)
  }

  // A short way from where it began, the press moves the dock. From then on
  // the dock dims and an outline shows the edge it would land on.
  mouse.onPositionChanged: function (event) {
    if (!(slot.mouse.pressedButtons & Qt.LeftButton))
      return
    if (!slot.surface.mover.active) {
      if (Math.hypot(event.x - slot.pressPoint.x, event.y - slot.pressPoint.y) < Style.space(6))
        return
      slot.surface.menus.close()
      slot.dragged = true
    }
    slot.surface.mover.track(slot.mapToItem(slot.surface, event.x, event.y))
  }

  mouse.onReleased: function (event) {
    if (!slot.surface.mover.active || event.button !== Qt.LeftButton)
      return
    slot.surface.mover.track(slot.mapToItem(slot.surface, event.x, event.y))
    slot.surface.mover.drop()
  }

  mouse.onCanceled: slot.surface.mover.end()

  mouse.onClicked: function (event) {
    if (slot.dragged) {
      slot.dragged = false
      return
    }
    if (event.button === Qt.RightButton) {
      slot.surface.menus.openSettings(slot)
      return
    }
    slot.surface.menus.close()
    slot.surface.dock.openApps()
  }

  Image {
    objectName: "dockAppsGlyph"
    x: slot.iconAt.x
    y: slot.iconAt.y
    width: slot.surface.iconSize
    height: slot.surface.iconSize
    source: Aranea.RuntimePaths.glyphUrl
    sourceSize: Qt.size(slot.surface.iconSize * 2, slot.surface.iconSize * 2)
    fillMode: Image.PreserveAspectFit
    mipmap: true
    scale: slot.hovered ? 1.15 : 1
    transformOrigin: slot.popOrigin

    Behavior on scale {
      NumberAnimation {
        duration: Style.duration(120)
        easing.type: Easing.OutCubic
      }
    }
  }
}
