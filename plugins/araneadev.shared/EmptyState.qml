// Shared centered empty-state presentation for menu and picker surfaces.
// The owning surface supplies the icon and message while retaining its state.
// qmllint disable missing-property

import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: empty

  // Symbol shown above the empty-state message.
  property string icon: ""
  // User-facing empty-state message.
  property string message: ""
  // Font family used by the message.
  property string fontFamily: Style.font.family
  // Separate glyph family; legacy consumers retain their existing override.
  property string iconFontFamily: fontFamily
  // Accent colour for the icon.
  property color iconColor: Commons.Color.accent
  // Foreground colour for the message.
  property color foreground: Commons.Color.foreground
  // Icon opacity.
  property real iconOpacity: 0.8
  // Maximum width of the centered labels.
  property int contentWidth: Style.space(320)
  // Icon size.
  property int iconSize: Style.font.displayLarge
  // Message size.
  property int messageSize: Style.font.title
  // Vertical gap between icon and message.
  property int spacing: Style.space(12)
  // Image shown instead of the icon glyph (e.g. the brand mark); empty for none.
  property url imageSource: ""
  // Size of imageSource.
  property int imageSize: Style.space(28)
  // Opacity of imageSource.
  property real imageOpacity: 0.6
  // Whether imageSource hangs from a thread, as the spider does.
  property bool thread: false
  // Length of that thread.
  readonly property real threadLength: thread ? Style.space(26) : 0

  implicitWidth: column.implicitWidth
  implicitHeight: column.implicitHeight

  Column {
    id: column
    anchors.centerIn: parent
    spacing: empty.spacing

    InkText {
      visible: empty.imageSource.toString().length === 0
      text: empty.icon
      color: empty.iconColor
      opacity: empty.iconOpacity
      font.family: empty.iconFontFamily
      font.pixelSize: empty.iconSize
      horizontalAlignment: Text.AlignHCenter
      width: Math.max(0, Math.min(empty.contentWidth, empty.width))
    }

    Item {
      visible: empty.imageSource.toString().length > 0
      width: Math.max(0, Math.min(empty.contentWidth, empty.width))
      height: empty.imageSize + empty.threadLength
      Rectangle {
        objectName: "emptyThread"
        visible: empty.thread
        anchors.horizontalCenter: parent.horizontalCenter
        width: 1
        height: empty.threadLength + empty.imageSize * 0.2
        gradient: Gradient {
          GradientStop {
            position: 0
            color: "transparent"
          }
          GradientStop {
            position: 1
            color: Qt.alpha(DesignTokens.accent, 0.6)
          }
        }
      }
      Image {
        y: empty.threadLength
        anchors.horizontalCenter: parent.horizontalCenter
        width: empty.imageSize
        height: empty.imageSize
        source: empty.imageSource
        sourceSize: Qt.size(empty.imageSize * 2, empty.imageSize * 2)
        fillMode: Image.PreserveAspectFit
        opacity: empty.imageOpacity
        smooth: true
      }
    }

    Text {
      textFormat: Text.PlainText
      text: empty.message
      elide: Text.ElideRight
      color: empty.foreground
      opacity: DesignTokens.secondaryOpacity
      font.family: empty.fontFamily
      font.pixelSize: empty.messageSize
      horizontalAlignment: Text.AlignHCenter
      width: Math.max(0, Math.min(empty.contentWidth, empty.width))
    }
  }
}
