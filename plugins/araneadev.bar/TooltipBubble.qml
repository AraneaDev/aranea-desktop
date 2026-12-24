// Presentational tooltip surface for the bar's popup window.
// qmllint disable missing-property
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea

Item {
  id: bubble

  // Plain-text tooltip content supplied by the bar root.
  property string text: ""
  // Proportional tooltip font, overridable independently from bar glyphs.
  property string fontFamily: Aranea.Typography.uiFamily
  // Tooltip fill colour from the semantic palette.
  property color backgroundColor: Commons.Color.tooltip.background
  // Tooltip border colour from the semantic palette.
  property color borderColor: Commons.Color.tooltip.border
  // Tooltip text colour from the semantic palette.
  property color textColor: Commons.Color.tooltip.text

  implicitWidth: label.implicitWidth + Style.space(20)
  implicitHeight: label.implicitHeight + Style.space(14)

  Aranea.CutPlate {
    objectName: "tooltipPlate"
    anchors.fill: parent
    cut: Math.min(Aranea.Straylight.smallCut, height / 4)
    color: bubble.backgroundColor
    borderColor: bubble.borderColor
  }

  Text {
    id: label
    textFormat: Text.PlainText
    anchors.centerIn: parent
    text: bubble.text
    color: bubble.textColor
    font.family: bubble.fontFamily
    font.pixelSize: Style.font.body
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }
}
