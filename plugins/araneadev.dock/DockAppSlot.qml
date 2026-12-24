// One app on the dock: its icon and the mark that tells whether it runs. A
// click opens or focuses it, a middle click opens a new window, a right click
// its menu, and a drag moves it along the dock.
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea
import "DockItems.js" as Items

DockSlot {
  id: slot

  // Place among the apps.
  required property int index
  // Desktop id, or the app id of an unclaimed window.
  required property string key
  // The app, or null while its slot goes.
  readonly property var item: slot.surface.dock.apps.itemFor(slot.key)
  // Whether it is starting.
  readonly property bool launching: slot.surface.dock.launches.isLaunching(slot.key)
  // How it is marked: launching, active, running, minimized or none.
  readonly property string mark: Items.markFor({
    key: slot.key,
    windows: (slot.item ? slot.item.windows : []).map(function (window) {
      return {
        minimized: window.minimized,
        activated: window.toplevel.activated
      }
    })
  }, slot.launching)
  // Whether it is the one being dragged.
  readonly property bool lifted: slot.surface.drag.from === slot.index
  // Where the press began, on the strip.
  property point pressPoint: Qt.point(0, 0)
  // Whether the press wandered off, which is a drag in the making and no click.
  property bool dragged: false
  // How far the icon stands from its place.
  property real shift: slot.surface.drag.shiftOf(slot.index)
  // The icon's place, moved by that.
  readonly property point iconSpot: Qt.point(slot.iconAt.x + (slot.surface.vertical ? 0 : slot.shift), slot.iconAt.y + (slot.surface.vertical ? slot.shift : 0))

  // Only while dragging: once the drop reorders the slots, they are already
  // where they were shown.
  Behavior on shift {
    enabled: slot.surface.drag.animated && slot.surface.drag.active && !slot.lifted
    NumberAnimation {
      duration: Style.duration(150)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }

  // How far an app that is starting has faded, 0 to 1 and back. With animations
  // off it holds still.
  property real pulse: 0

  SequentialAnimation {
    running: slot.launching && !Style.reduceMotion && Aranea.DesignTokens.motionEnabled
    loops: Animation.Infinite
    onRunningChanged: if (!running)
      slot.pulse = 0

    NumberAnimation {
      target: slot
      property: "pulse"
      from: 0
      to: 1
      duration: 500
      easing.type: Easing.InOutSine
    }
    NumberAnimation {
      target: slot
      property: "pulse"
      to: 0
      duration: 500
      easing.type: Easing.InOutSine
    }
  }

  z: slot.lifted ? 1 : 0

  // A pointer event's place on the strip. The slot stays where it is and only
  // the icon moves: reading the pointer through a slot that moves with it would
  // feed each move back into the next.
  function stripPoint(event): point {
    return slot.mapToItem(slot.surface.body, event.x, event.y)
  }

  mouse.onPressed: function (event) {
    slot.dragged = false
    if (event.button === Qt.LeftButton)
      slot.pressPoint = slot.stripPoint(event)
  }

  mouse.onPositionChanged: function (event) {
    if (!(slot.mouse.pressedButtons & Qt.LeftButton))
      return
    var point = slot.stripPoint(event)
    var distance = slot.surface.vertical ? point.y - slot.pressPoint.y : point.x - slot.pressPoint.x
    if (Math.hypot(point.x - slot.pressPoint.x, point.y - slot.pressPoint.y) > Style.space(4))
      slot.dragged = true
    if (!slot.surface.drag.active) {
      if (Math.abs(distance) < Style.space(6))
        return
      slot.surface.menus.close()
    } else if (!slot.lifted) {
      return
    }
    slot.surface.drag.follow(slot.index, distance)
  }

  mouse.onReleased: function (event) {
    if (!slot.lifted)
      return
    var from = slot.surface.drag.from
    var to = slot.surface.drag.to
    var apps = slot.surface.dock.apps
    slot.dragged = true
    slot.surface.drag.end(slot.stripPoint(event))
    apps.moveItem(from, to)
  }

  mouse.onCanceled: if (slot.lifted)
    slot.surface.drag.end(slot.pressPoint)

  mouse.onClicked: function (event) {
    if (slot.dragged) {
      slot.dragged = false
      return
    }
    if (event.button === Qt.RightButton) {
      slot.surface.menus.openFor(slot.item, slot)
      return
    }
    slot.surface.menus.close()
    if (event.button === Qt.MiddleButton)
      slot.surface.dock.launch(slot.item)
    else
      slot.surface.dock.activate(slot.item)
  }

  DockAppIcon {
    id: icon
    x: slot.iconSpot.x
    y: slot.iconSpot.y
    width: slot.surface.iconSize
    height: slot.surface.iconSize
    source: slot.item ? slot.surface.dock.apps.iconFor(slot.item) : ""
    // An app whose windows all wait in the dock steps back a little.
    opacity: slot.mark === "minimized" ? 0.6 : 1 - slot.pulse * 0.3
    scale: slot.lifted || slot.hovered ? 1.15 : 1
    transformOrigin: slot.popOrigin

    Behavior on scale {
      NumberAnimation {
        duration: Style.duration(120)
        easing.type: Easing.OutCubic
      }
    }
  }

  DockMark {
    opacity: 1 - slot.pulse * 0.7
    kind: slot.mark
    position: slot.surface.position
    icon: Qt.rect(slot.iconSpot.x, slot.iconSpot.y, slot.surface.iconSize, slot.surface.iconSize)
  }
}
