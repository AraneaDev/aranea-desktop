// Moves the dock to another screen edge, any but the bar's: dragged there by
// its apps button, or picked in the Position menu.
import QtQuick
import "DockLogic.js" as Logic

Item {
  id: mover

  // The dock's surface (DockSurface.qml).
  required property var surface
  // Whether the dock is being dragged.
  property bool active: false
  // A move asked for here whose new position has not been read back yet. A
  // position that arrives unasked, as at startup, holds nothing open.
  property bool requested: false
  // The edge the dock sits on.
  readonly property string position: mover.surface.position

  // Follows the pointer, at a point of the surface: the edge it is nearest is
  // where the preview shows the dock.
  function track(point): void {
    var screen = mover.surface.screen
    if (!screen)
      return
    var origin = mover.surface.screenOrigin()
    var strip = mover.surface.body
    var move = mover.surface.dock.move
    mover.active = true
    move.shelf = Qt.size(mover.surface.vertical ? strip.height : strip.width, mover.surface.slotSize)
    move.edge = Logic.nearestEdge(origin.x + point.x, origin.y + point.y, screen.width, screen.height, mover.surface.dock.barEdge)
    move.screen = screen
  }

  // Drops the dock on the edge the preview shows.
  function drop(): void {
    var edge = mover.surface.dock.move.edge
    mover.end()
    if (edge && edge !== mover.position)
      mover.moveTo(edge)
  }

  // Ends the drag and its preview.
  function end(): void {
    if (!mover.active)
      return
    mover.active = false
    mover.surface.dock.move.screen = null
    mover.surface.dock.move.edge = ""
  }

  // Saves a new position. The dock is held out from the request, and again
  // from its arrival.
  function moveTo(edge: string): void {
    mover.requested = true
    mover.surface.reveal.hold()
    mover.surface.dock.run("omarchy-dock position " + edge)
  }

  onPositionChanged: if (mover.requested) {
    mover.requested = false
    mover.surface.reveal.hold()
  }
}
