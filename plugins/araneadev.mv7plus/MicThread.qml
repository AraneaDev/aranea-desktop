// The microphone's filters as points on one web thread: lit when a filter is
// on, hollow when off, dashed when the microphone sets it itself. The chosen
// point is the one the panel explains below.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.Commons
import "../araneadev.shared" as Aranea
import "MicLogic.js" as MicLogic

Item {
  id: thread

  // The microphone's settings.
  property var values: ({})
  // The chosen filter.
  property string selected: ""
  // Whether the keyboard is on the thread.
  property bool hasCursor: false
  // Width of one point's cell.
  readonly property real cell: width / MicLogic.FILTERS.length
  // y of the points.
  readonly property real line: Style.space(22)
  // Lowest y of the thread between two points.
  readonly property real sag: line + Style.space(12)

  // Emitted when a point is chosen.
  signal select(string field)

  implicitHeight: Style.space(82)

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: Style.space(1.5)
      strokeColor: Qt.alpha(Aranea.DesignTokens.accent, 0.6)
      fillColor: "transparent"
      PathSvg {
        path: {
          let stops = [0]
          for (let i = 0; i < MicLogic.FILTERS.length; i++)
            stops.push(thread.cell * (i + 0.5))
          stops.push(thread.width)
          let d = "M0 " + thread.line
          for (let j = 1; j < stops.length; j++)
            d += " Q" + (stops[j - 1] + stops[j]) / 2 + " " + thread.sag + " " + stops[j] + " " + thread.line
          return d
        }
      }
    }
  }

  Repeater {
    model: MicLogic.FILTERS
    Item {
      id: point
      required property var modelData
      required property int index
      // Whether this filter is on.
      readonly property bool lit: MicLogic.filterOn(thread.values, modelData.field)
      // Whether the microphone sets it itself.
      readonly property bool automatic: MicLogic.automatic(thread.values, modelData.field)
      // Whether this is the chosen point.
      readonly property bool chosen: thread.selected === modelData.field

      objectName: "point-" + modelData.field
      x: index * thread.cell
      width: thread.cell
      height: thread.height
      Accessible.role: Accessible.Button
      Accessible.name: modelData.title + ", " + word.text
      Accessible.onPressAction: thread.select(modelData.field)

      Rectangle {
        anchors.fill: parent
        visible: point.chosen
        color: Qt.alpha(Aranea.DesignTokens.accent, Aranea.Straylight.selectionAlpha)
      }
      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Style.space(2)
        visible: point.chosen
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop {
            position: 0
            color: Aranea.DesignTokens.accent
          }
          GradientStop {
            position: 1
            color: Aranea.DesignTokens.strandEnd
          }
        }
      }
      Aranea.HoverTint {}
      Aranea.FocusFrame {
        anchors.fill: parent
        focused: point.chosen && thread.hasCursor
      }
      Rectangle {
        anchors.centerIn: node
        width: Style.space(26)
        height: width
        radius: width / 2
        visible: point.lit
        color: Qt.alpha(Aranea.DesignTokens.accent, 0.2)
      }
      // The knob: solid when lit, else a ring over the thread.
      Rectangle {
        id: node
        x: (parent.width - width) / 2
        y: thread.line - height / 2
        width: Style.space(14)
        height: width
        radius: width / 2
        color: point.lit ? Aranea.DesignTokens.accent : Aranea.DesignTokens.background
        border.width: point.lit || point.automatic ? 0 : Style.space(1.5)
        border.color: Util.alpha(Aranea.DesignTokens.foreground, 0.5)
      }
      Shape {
        anchors.fill: node
        visible: point.automatic
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeWidth: Style.space(1.5)
          strokeColor: Util.alpha(Aranea.DesignTokens.foreground, 0.5)
          fillColor: "transparent"
          strokeStyle: ShapePath.DashLine
          dashPattern: [2, 2]
          PathAngleArc {
            centerX: node.width / 2
            centerY: node.height / 2
            radiusX: node.width / 2 - 1
            radiusY: radiusX
            startAngle: 0
            sweepAngle: 360
          }
        }
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: word.top
        textFormat: Text.PlainText
        text: point.modelData.short
        color: Aranea.DesignTokens.foreground
        font.family: Aranea.Typography.uiFamily
        font.pixelSize: Style.font.bodySmall
      }
      Text {
        id: word
        objectName: "word"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(7)
        textFormat: Text.PlainText
        text: MicLogic.filterText(thread.values, point.modelData.field)
        color: point.lit ? Aranea.DesignTokens.accent : Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
        font.family: Aranea.Typography.uiFamily
        font.pixelSize: Style.font.bodySmall
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: thread.select(point.modelData.field)
      }
    }
  }
}
