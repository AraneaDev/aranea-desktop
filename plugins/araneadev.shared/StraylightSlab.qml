// The Straylight glass slab: a smoked fill with two opposite corners cut,
// lit along one edge in the mint-to-violet light, with a soft outer glow.
// Hosts place content over it; it takes no input.
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import "StraylightLogic.js" as Logic

Item {
  id: slab

  // Length of each cut corner.
  property real cut: Straylight.cut
  // Glass (the opacity floor) or the solid smoked slab.
  property bool glass: true
  // A slab along a vertical bar lights its inner long side.
  property bool vertical: false
  // The edge that carries the light: "top", "left", "right" or "bottom".
  property string litSide: vertical ? "right" : "top"
  // Share of the lit edge drawn, 0..1 (the opening motion drives it).
  property real reveal: 1
  // Whether the outer glow is drawn.
  property bool glow: true
  // A fill painted inside the cut outline over the glass (an urgency or hover
  // tint); transparent paints nothing.
  property color tint: "transparent"
  // Whether the lit edge runs in the urgent colour (a critical toast, an
  // authentication error).
  property bool alert: false
  // Whether a web is spun in the top-right corner; a slab too small to hold
  // one draws none.
  property bool web: false
  // Longest side that web may have; a surface whose rows start high lowers it.
  property real webLimit: Style.space(112)
  // Side of that corner web.
  readonly property real webSize: Math.min(webLimit, width * 0.36, height * 0.42)
  // The fill's opacity.
  readonly property real fillOpacity: glass ? Straylight.glassOpacity : Straylight.solidOpacity
  // The outline, clockwise from the end of the top-left cut.
  readonly property var points: Logic.cutPolygon(width, height, cut)
  // The cut actually drawn, after clamping to half the shorter side.
  readonly property real effectiveCut: points.length > 0 ? points[0].x : 0

  // Whether a point in slab coordinates lies on the slab, not in a cut corner.
  function containsPoint(x: real, y: real): bool {
    if (x < 0 || y < 0 || x > width || y > height)
      return false
    var c = effectiveCut
    if (x + y < c)
      return false
    return (width - x) + (height - y) >= c
  }

  Shape {
    id: body
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    visible: !slab.glow
    ShapePath {
      strokeWidth: -1
      fillGradient: LinearGradient {
        x1: 0
        y1: 0
        x2: 0
        y2: slab.height
        GradientStop {
          position: 0
          color: Qt.alpha(Straylight.glassTop, slab.fillOpacity)
        }
        GradientStop {
          position: 1
          color: Qt.alpha(Straylight.glassBottom, slab.fillOpacity)
        }
      }
      PathPolyline {
        path: slab.points.concat([slab.points[0]]).map(function (p) {
          return Qt.point(p.x, p.y)
        })
      }
    }
  }

  MultiEffect {
    anchors.fill: body
    source: body
    visible: slab.glow
    autoPaddingEnabled: true
    shadowEnabled: true
    shadowColor: slab.alert ? Commons.Color.urgent : Straylight.edgeStart
    shadowOpacity: Straylight.glowOpacity
    shadowBlur: 1
    blurMax: Math.max(1, Math.round(Straylight.glowRadius))
  }

  Shape {
    id: tintShape
    objectName: "slabTint"
    anchors.fill: parent
    visible: slab.tint.a > 0
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: -1
      fillColor: slab.tint
      PathPolyline {
        path: slab.points.concat([slab.points[0]]).map(function (p) {
          return Qt.point(p.x, p.y)
        })
      }
    }
  }

  WebCorner {
    objectName: "slabWeb"
    anchors.top: parent.top
    anchors.right: parent.right
    width: slab.webSize
    height: slab.webSize
    visible: slab.web && slab.webSize >= Style.space(40)
    opacity: slab.reveal
    ink: slab.alert ? Commons.Color.urgent : Straylight.edgeStart
  }

  // The mint outline round the whole cut shape, as the picked mockup draws
  // every slab: it is what makes the cut corners read on a dark wallpaper.
  Shape {
    id: outlineShape
    objectName: "slabOutline"
    anchors.fill: parent
    visible: !slab.alert
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 1
      strokeColor: Qt.alpha(Straylight.edgeStart, Straylight.outlineAlpha)
      fillColor: "transparent"
      PathPolyline {
        path: slab.points.concat([slab.points[0]]).map(function (p) {
          return Qt.point(p.x + 0.5 * Math.sign(slab.width / 2 - p.x), p.y + 0.5 * Math.sign(slab.height / 2 - p.y))
        })
      }
    }
  }

  // An alert strokes the whole cut outline urgent, so the signal reads at
  // card level without motion (reduced motion drops the polkit shake).
  Shape {
    id: alertShape
    objectName: "alertOutline"
    anchors.fill: parent
    visible: slab.alert
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 1
      strokeColor: Commons.Color.urgent
      fillColor: "transparent"
      PathPolyline {
        path: slab.points.concat([slab.points[0]]).map(function (p) {
          return Qt.point(p.x + 0.5 * Math.sign(slab.width / 2 - p.x), p.y + 0.5 * Math.sign(slab.height / 2 - p.y))
        })
      }
    }
  }

  // The lit edge: a 1px line from the cut along litSide, mint into violet,
  // fading out, drawn to reveal's share.
  Rectangle {
    id: litEdge
    objectName: "litEdge"
    readonly property bool horizontal: slab.litSide === "top" || slab.litSide === "bottom"
    readonly property real span: (horizontal ? slab.width : slab.height) - slab.effectiveCut
    x: slab.litSide === "right" ? slab.width - 1 : (slab.litSide === "left" ? 0 : (slab.litSide === "top" ? slab.effectiveCut : 0))
    y: slab.litSide === "bottom" ? slab.height - 1 : (slab.litSide === "top" ? 0 : (slab.litSide === "right" ? 0 : slab.effectiveCut))
    width: horizontal ? Math.max(0, span * slab.reveal) : 1
    height: horizontal ? 1 : Math.max(0, span * slab.reveal)
    gradient: Gradient {
      orientation: litEdge.horizontal ? Gradient.Horizontal : Gradient.Vertical
      GradientStop {
        position: 0
        color: slab.alert ? Commons.Color.urgent : Straylight.edgeStart
      }
      GradientStop {
        position: 0.7
        color: Qt.alpha(slab.alert ? Commons.Color.urgent : Straylight.edgeEnd, 0.8)
      }
      GradientStop {
        position: 1
        color: "transparent"
      }
    }
  }
}
