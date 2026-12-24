// Shared title/subtitle stack for compact status rows.
// qmllint disable missing-property
import QtQuick
import QtQuick.Layouts
import qs.Commons

ColumnLayout {
  id: pair
  // Primary row title.
  property string title: ""
  // Secondary row subtitle.
  property string subtitle: ""
  // Title colour.
  property color titleColor: DesignTokens.foreground
  // Subtitle colour.
  property color subtitleColor: DesignTokens.foreground
  // Subtitle opacity.
  property real subtitleOpacity: DesignTokens.secondaryOpacity
  // Whether the title uses a bold weight.
  property bool titleBold: true
  // Title font size.
  property int titleSize: Style.font.subtitle
  // Subtitle font size.
  property int subtitleSize: Style.font.body
  // Subtitle elision mode.
  property int subtitleElide: Text.ElideNone
  // Font family for both labels.
  property string fontFamily: Style.font.family
  // Subtitle font can retain technical values while the title uses UI typography.
  property string valueFontFamily: fontFamily
  spacing: 0

  Text {
    text: pair.title
    color: pair.titleColor
    font.bold: pair.titleBold
    font.pixelSize: pair.titleSize
    font.family: pair.fontFamily
    Layout.fillWidth: true
  }

  Text {
    text: pair.subtitle
    color: pair.subtitleColor
    opacity: pair.subtitleOpacity
    font.pixelSize: pair.subtitleSize
    font.family: pair.valueFontFamily
    elide: pair.subtitleElide
    Layout.fillWidth: true
  }
}
