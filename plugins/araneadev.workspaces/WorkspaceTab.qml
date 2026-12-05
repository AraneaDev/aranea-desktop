// One workspace on the bar as a slanted Straylight tab: lit when focused,
// amber when it asks for attention, a faint fill when it holds windows,
// dim when empty. Keeps WidgetButton's hit target, press and tooltip.
// qmllint disable missing-property
import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "WorkspaceModel.js" as WorkspaceModel
import "../araneadev.shared" as Aranea
import "../araneadev.shared/StraylightLogic.js" as Straylight

WidgetButton {
  id: tab

  // The indicatorDots row this tab draws.
  property var dot: ({})
  // Length of the tab along the bar.
  property real slotSize: Style.space(20)
  // "active", "urgent", "occupied" or "empty".
  readonly property string tabState: WorkspaceModel.tabState(dot)
  // Thickness of the drawn tab across the bar.
  readonly property real crossSize: Math.round(barSize * 0.62)
  // The tab's colour for its label and edge.
  readonly property color stateColor: tabState === "active" ? Aranea.Straylight.edgeStart : (tabState === "urgent" ? Commons.Color.warning : foreground)
  // The focused workspace's layout ("dwindle", "scrolling" or "floating");
  // its chip shows the layout glyph instead of its number.
  property string layoutMode: ""
  // The tab's fill opacity, as the picked mockup draws its chips: every chip
  // faintly, one with windows a step brighter, hover a step more, and the
  // active one in mint.
  readonly property real fillAlpha: tabState === "active" ? Aranea.Straylight.chipActiveAlpha : Aranea.Straylight.chipAlpha + (tabState === "occupied" ? Aranea.Straylight.hoverAlpha : 0) + (tooltipHovered ? Aranea.Straylight.hoverAlpha : 0)
  // The label: the layout glyph on the active chip once its layout is
  // known, else the number.
  readonly property string label: tabState === "active" && layoutMode !== "" ? WorkspaceModel.layoutGlyph(layoutMode) : String(dot.id)

  text: label
  tooltipText: tabState !== "active" ? "" : layoutMode !== "" ? "Workspace " + dot.id + " · " + WorkspaceModel.layoutName(layoutMode) + " (click to change)" : "Workspace " + dot.id + " (click to change the layout)"
  labelVisible: false
  keepSpace: true
  horizontalMargin: 0
  verticalPadding: 0
  fixedWidth: vertical ? barSize : slotSize
  fixedHeight: vertical ? slotSize : barSize

  // The slanted body, centred across the bar; on a vertical bar the slant
  // runs down the tab instead of across it.
  Shape {
    id: body
    x: tab.vertical ? (tab.width - tab.crossSize) / 2 : 0
    y: tab.vertical ? 0 : (tab.height - tab.crossSize) / 2
    width: tab.vertical ? tab.crossSize : tab.width
    height: tab.vertical ? tab.height : tab.crossSize
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: -1
      fillColor: Qt.alpha(tab.tabState === "active" ? Aranea.Straylight.edgeStart : tab.foreground, tab.fillAlpha)
      PathPolyline {
        path: {
          var pts = tab.vertical ? Straylight.slantPolygon(body.height, body.width, Aranea.Straylight.smallCut).map(function (p) {
            return Qt.point(p.y, p.x)
          }) : Straylight.slantPolygon(body.width, body.height, Aranea.Straylight.smallCut).map(function (p) {
            return Qt.point(p.x, p.y)
          })
          return pts.concat([pts[0]])
        }
      }
    }
  }

  // An urgent tab carries its own amber edge; the focused tab's edge is the
  // sliding ActiveIndicator, so focus visibly travels.
  // It runs along the chip's inner edge, which starts at the chip's corner
  // and stops a slant short of the far one.
  Rectangle {
    objectName: "urgentEdge"
    visible: tab.tabState === "urgent"
    color: Commons.Color.warning
    x: tab.vertical ? body.x + body.width - width : body.x
    y: tab.vertical ? body.y : body.y + body.height - height
    width: tab.vertical ? 2 : body.width - Aranea.Straylight.smallCut
    height: tab.vertical ? body.height - Aranea.Straylight.smallCut : 2
  }

  Text {
    objectName: "tabLabel"
    anchors.centerIn: body
    text: tab.label
    color: tab.stateColor
    opacity: tab.tabState === "empty" ? 0.45 : 1
    font.family: Aranea.Typography.technicalFamily
    font.pixelSize: Style.font.caption
    font.weight: tab.tabState === "active" ? Font.DemiBold : Font.Normal
  }
}
