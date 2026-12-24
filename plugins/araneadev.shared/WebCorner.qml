// The corner web: spokes and sagging threads spun from a slab's top-right
// corner, the speed test dial's web at rest. Decoration only, faint enough
// to sit under text; it takes no input.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "StraylightLogic.js" as Logic

Item {
  id: web

  // Colour of the web.
  property color ink: Straylight.edgeStart
  // Opacity of the thread nearest the corner; the others fade from it.
  property real strength: 0.22

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: Qt.alpha(web.ink, web.strength * 0.7)
      strokeWidth: 1
      fillColor: "transparent"
      PathSvg {
        path: Logic.cornerSpokes(web.width)
      }
    }
  }

  Repeater {
    model: Logic.CORNER_THREADS.length
    Shape {
      id: thread
      // Which thread, counted from the corner.
      required property int index
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: Qt.alpha(web.ink, web.strength * (1 - thread.index * 0.17))
        strokeWidth: 1
        fillColor: "transparent"
        PathSvg {
          path: Logic.cornerThread(web.width, thread.index)
        }
      }
    }
  }
}
