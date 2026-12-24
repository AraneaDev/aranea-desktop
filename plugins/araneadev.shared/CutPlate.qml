// A small flat plate with the slab's two cut corners: the backing of a header
// glyph, a settings group or a control. No glow, no lit edge, no input.
import QtQuick
import QtQuick.Shapes
import "StraylightLogic.js" as Logic

Item {
  id: plate

  // Fill colour.
  property color color: "transparent"
  // Fill colour at the right edge; the fill runs from color to this one.
  property color endColor: color
  // Outline colour; transparent draws none.
  property color borderColor: "transparent"
  // Length of each cut corner.
  property real cut: Straylight.smallCut

  LinearGradient {
    id: sweep
    x2: plate.width
    GradientStop {
      position: 0
      color: plate.color
    }
    GradientStop {
      position: 1
      color: plate.endColor
    }
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: plate.borderColor.a > 0 ? 1 : -1
      strokeColor: plate.borderColor
      fillColor: plate.color
      fillGradient: Qt.colorEqual(plate.color, plate.endColor) ? null : sweep
      PathPolyline {
        path: {
          let points = Logic.cutPolygon(plate.width - 1, plate.height - 1, plate.cut)
          return points.concat([points[0]]).map(function (p) {
            return Qt.point(p.x + 0.5, p.y + 0.5)
          })
        }
      }
    }
  }
}
