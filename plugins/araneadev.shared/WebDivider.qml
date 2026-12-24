// A web-thread divider: a taut thread from a lit node that opens into a small
// web at its far end, the Straylight replacement for a neutral hairline where
// groups change. It fills the item, so equal spacing around it looks equal.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.Commons
import "StraylightLogic.js" as Logic

Item {
  id: divider

  // Length of the web at the far end; a short divider keeps mostly thread.
  readonly property real webLength: Math.min(Style.space(90), width * 0.4)
  // Where the web's two edges leave the thread.
  readonly property real hubX: width - webLength
  // Half the width of the node.
  readonly property real node: Style.space(3)
  // The thread's height.
  readonly property real mid: height / 2

  implicitHeight: Straylight.webRadius + 2

  // The thread, brightest at its node.
  Rectangle {
    objectName: "webThread"
    x: divider.node * 2
    y: Math.round(divider.mid - 0.5)
    width: Math.max(0, divider.width - x)
    height: 1
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop {
        position: 0
        color: Qt.alpha(DesignTokens.accent, 0.42)
      }
      GradientStop {
        position: 1
        color: Qt.alpha(DesignTokens.accent, 0.16)
      }
    }
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    // The node.
    ShapePath {
      strokeWidth: -1
      fillColor: Qt.alpha(DesignTokens.accent, 0.75)
      startX: 0
      startY: divider.mid
      PathLine {
        x: divider.node
        y: divider.mid - divider.node
      }
      PathLine {
        x: divider.node * 2
        y: divider.mid
      }
      PathLine {
        x: divider.node
        y: divider.mid + divider.node
      }
    }
    // The web's two edges.
    ShapePath {
      strokeColor: Qt.alpha(DesignTokens.accent, 0.24)
      strokeWidth: 1
      fillColor: "transparent"
      startX: divider.width
      startY: 0.5
      PathLine {
        x: divider.hubX
        y: divider.mid
      }
      PathLine {
        x: divider.width
        y: divider.height - 0.5
      }
    }
  }

  // Its rungs.
  Shape {
    objectName: "webRungs"
    x: divider.hubX
    width: divider.webLength
    height: divider.height
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: Qt.alpha(DesignTokens.accent, 0.38)
      strokeWidth: 1
      fillColor: "transparent"
      PathSvg {
        path: Logic.dividerRungs(divider.webLength, divider.height)
      }
    }
  }
}
