// A gauge drawn as a spider web: 240 degrees of spokes and sagging threads.
// The outer thread fills with the first reading in mint, the next one in
// with the second reading in violet, each with a lit node at its end.
import QtQuick
import QtQuick.Shapes
import qs.Commons
import "../araneadev.shared" as Aranea
import "SpeedLogic.js" as SpeedLogic

Item {
  id: dial

  // How far the outer thread is lit, 0..1.
  property real first: 0
  // How far the inner thread is lit, 0..1.
  property real second: 0
  // Diameter of the whole web, nodes included.
  property real size: Style.space(272)
  // x and y of the hub.
  readonly property real centre: size / 2
  // Radius of the outer thread.
  readonly property real radius: size / 2 - Style.space(10)
  // Radius of the clear middle that holds the figure.
  readonly property real hub: size * 0.195
  // Colour of the first reading.
  readonly property color firstColor: Aranea.DesignTokens.accent
  // Colour of the second reading: the violet strand, lifted to read on glass.
  readonly property color secondColor: Qt.lighter(Aranea.DesignTokens.strandEnd, 1.25)
  // The first reading as drawn, on its way to its value.
  property real drawnFirst: first
  // The second reading as drawn, on its way to its value.
  property real drawnSecond: second

  implicitWidth: size
  // The sweep ends half a radius below the hub.
  implicitHeight: centre + radius / 2 + Style.space(10)

  Behavior on drawnFirst {
    enabled: Aranea.DesignTokens.motionEnabled
    NumberAnimation {
      duration: Aranea.DesignTokens.settleDuration * 2
      easing.type: Easing.OutCubic
    }
  }
  Behavior on drawnSecond {
    enabled: Aranea.DesignTokens.motionEnabled
    NumberAnimation {
      duration: Aranea.DesignTokens.settleDuration * 2
      easing.type: Easing.OutCubic
    }
  }

  // One lit thread with its node.
  component Strand: Item {
    id: strand
    // x and y of the web's hub.
    required property real centre
    // How far it is lit, 0..1.
    property real reach: 0
    // Its radius at the spokes.
    property real threadRadius: 0
    // Line width.
    property real thickness: 1
    // Line and node colour.
    property color ink
    // Where the node sits.
    readonly property var tip: SpeedLogic.webPoint(centre, threadRadius, reach)
    anchors.fill: parent
    visible: reach > 0.001

    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: strand.ink
        strokeWidth: strand.thickness
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg {
          path: SpeedLogic.webThread(strand.centre, strand.threadRadius, strand.reach)
        }
      }
    }
    Rectangle {
      x: strand.tip.x - width / 2
      y: strand.tip.y - height / 2
      width: Style.space(17)
      height: width
      radius: width / 2
      color: Qt.alpha(strand.ink, 0.25)
    }
    Rectangle {
      x: strand.tip.x - width / 2
      y: strand.tip.y - height / 2
      width: Style.space(9)
      height: width
      radius: width / 2
      color: strand.ink
    }
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: Qt.alpha(dial.firstColor, 0.2)
      strokeWidth: 1
      fillColor: "transparent"
      PathSvg {
        path: [0.52, 0.68, 0.84, 1].map(function (share) {
          return SpeedLogic.webThread(dial.centre, dial.radius * share, 1)
        }).join(" ") + " " + SpeedLogic.webSpokes(dial.centre, dial.radius, dial.hub)
      }
    }
  }

  Strand {
    objectName: "firstStrand"
    centre: dial.centre
    reach: dial.drawnFirst
    threadRadius: dial.radius
    thickness: Style.space(4)
    ink: dial.firstColor
  }

  Strand {
    objectName: "secondStrand"
    centre: dial.centre
    reach: dial.drawnSecond
    threadRadius: dial.radius * 0.84
    thickness: Style.space(3)
    ink: dial.secondColor
  }
}
