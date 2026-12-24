// Quiet bounded group of related Settings controls; height follows its content.
// Host Style.font is a runtime QObject with token properties.
// qmllint disable missing-property
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea

Item {
  id: section
  // Optional heading for the setting group.
  property string title: ''
  // Controls laid out inside the section.
  default property alias content: body.data
  implicitHeight: body.implicitHeight + Style.space(24)
  implicitWidth: body.implicitWidth + Style.space(24)
  Aranea.CutPlate {
    anchors.fill: parent
    cut: Style.space(8)
    color: Util.alpha(Commons.Color.foreground, 0.025)
    borderColor: Util.alpha(Aranea.DesignTokens.accent, 0.2)
    Rectangle {
      objectName: "accentStroke"
      x: Style.space(12)
      width: Style.space(28)
      height: 1
      color: Aranea.DesignTokens.accent
      opacity: 0.55
    }
  }
  ColumnLayout {
    id: body
    x: Style.space(12)
    y: Style.space(12)
    width: Math.max(0, section.width - Style.space(24))
    spacing: Style.space(8)
    SettingsLabel {
      Layout.fillWidth: true
      visible: !!section.title
      text: section.title
      font.family: Aranea.Typography.technicalFamily
      font.pixelSize: Style.font.bodySmall
      font.capitalization: Font.AllUppercase
      font.letterSpacing: Aranea.Typography.captionTracking
      font.bold: true
      color: Aranea.DesignTokens.accent
    }
  }
}
