// A web-thread divider: a row of fine arcs, the Straylight replacement for a
// neutral hairline where groups change. The arcs bulge up from their foot and
// fill the item, so equal spacing around it looks equal.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

Item {
  id: divider
  // Distance from one arc's start to the next.
  readonly property real pitch: Straylight.webRadius * 2.75
  // Number of whole arcs across the width.
  readonly property int arcCount: pitch > 0 ? Math.floor(width / pitch) : 0

  implicitHeight: Straylight.webRadius + 2

  Repeater {
    model: divider.arcCount
    Shape {
      required property int index
      x: (divider.width - divider.arcCount * divider.pitch) / 2 + index * divider.pitch + (divider.pitch - Straylight.webRadius * 2) / 2
      width: Straylight.webRadius * 2
      height: divider.height
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: Qt.alpha(DesignTokens.accent, 0.22)
        strokeWidth: 1
        fillColor: "transparent"
        startX: 0
        startY: divider.height - 1
        PathArc {
          x: Straylight.webRadius * 2
          y: divider.height - 1
          radiusX: Straylight.webRadius
          radiusY: Straylight.webRadius
        }
      }
    }
  }
}
