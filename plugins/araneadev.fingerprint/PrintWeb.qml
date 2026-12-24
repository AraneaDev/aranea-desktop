// The fingerprint at the heart of a web. Its ridges light up from the core
// outward and the outer thread closes round it, both with every touch the
// reader accepts.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.Commons
import "../araneadev.shared" as Aranea
import "PrintLogic.js" as PrintLogic

Item {
  id: web

  // How much of the print is lit, 0..1.
  property real progress: 0
  // Whether the run failed: everything lit turns urgent.
  property bool failed: false
  // Diameter of the web, node included.
  property real size: Style.space(272)
  // x and y of the hub.
  readonly property real centre: size / 2
  // Radius of the outer thread.
  readonly property real radius: size / 2 - Style.space(10)
  // Radius the print keeps clear of threads.
  readonly property real hub: radius * 0.66
  // Colour of what is lit.
  readonly property color ink: failed ? Aranea.DesignTokens.urgent : Aranea.DesignTokens.accent
  // The share as drawn, on its way to its value.
  property real drawn: failed ? 1 : progress
  // Where the lit thread ends.
  readonly property var tip: PrintLogic.webPoint(centre, radius, drawn)

  implicitWidth: size
  implicitHeight: size

  Behavior on drawn {
    enabled: Aranea.DesignTokens.motionEnabled
    NumberAnimation {
      duration: Aranea.DesignTokens.settleDuration
      easing.type: Easing.OutCubic
    }
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: Qt.alpha(Aranea.DesignTokens.accent, 0.2)
      strokeWidth: 1
      fillColor: "transparent"
      PathSvg {
        path: [0.74, 0.87, 1].map(function (share) {
          return PrintLogic.webThread(web.centre, web.radius * share, 1)
        }).join(" ") + " " + PrintLogic.webSpokes(web.centre, web.hub, web.radius)
      }
    }
  }

  Shape {
    anchors.fill: parent
    visible: web.drawn > 0.001
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: web.ink
      strokeWidth: Style.space(3)
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      PathSvg {
        path: PrintLogic.webThread(web.centre, web.radius, web.drawn)
      }
    }
  }

  Rectangle {
    objectName: "node"
    visible: web.drawn > 0.001
    x: web.tip.x - width / 2
    y: web.tip.y - height / 2
    width: Style.space(9)
    height: width
    radius: width / 2
    color: web.ink
  }

  Item {
    id: ridges
    // The ridges fill 17 x 19 of their 24 units, centred on 12, 12.
    readonly property real unit: web.hub * 2 / 26
    anchors.centerIn: parent
    width: unit * 24
    height: width

    Repeater {
      model: PrintLogic.RIDGES.length
      Shape {
        id: ridge
        // Which ridge, counted from the core.
        required property int index
        // SVG path of the ridge.
        readonly property string path: PrintLogic.RIDGES[index].path
        // Lit length in grid units.
        readonly property real lit: PrintLogic.litLength(index, web.drawn)
        objectName: "ridge"
        width: 24
        height: 24
        transform: Scale {
          xScale: ridges.unit
          yScale: ridges.unit
        }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeWidth: 0.9
          strokeColor: Qt.alpha(Aranea.DesignTokens.foreground, 0.2)
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap
          PathSvg {
            path: ridge.path
          }
        }
        // The lit length is the first dash of a pattern whose gap outruns the
        // ridge. Dashes are measured in stroke widths.
        ShapePath {
          strokeWidth: 0.9
          strokeColor: ridge.lit > 0.01 ? web.ink : "transparent"
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap
          strokeStyle: ShapePath.DashLine
          dashPattern: [Math.max(0.01, ridge.lit / 0.9), 1000]
          PathSvg {
            path: ridge.path
          }
        }
      }
    }
  }
}
