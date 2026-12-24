// The one action of a CardOverlay card: what it is about on the left, an
// optional value, and what Enter or a click does on the right. Always lit,
// because it is always Enter's target.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
import QtQuick
import qs.Commons

Item {
  id: row

  // What the action is about, e.g. "Password".
  property string label: ""
  // The value beside it, in the technical font; wraps when long.
  property string value: ""
  // What Enter or a click does, e.g. "Show".
  property string action: ""

  // Emitted when the row is clicked.
  signal clicked

  implicitHeight: Math.max(labelText.implicitHeight, valueText.implicitHeight, actionText.implicitHeight) + Style.space(14)
  Accessible.role: Accessible.Button
  Accessible.name: row.label + ", " + row.action
  Accessible.onPressAction: row.clicked()

  StraylightSelection {
    anchors.fill: parent
    cursor: true
  }

  Text {
    id: labelText
    anchors.left: parent.left
    anchors.leftMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: row.label
    color: DesignTokens.foreground
    font.family: Typography.uiFamily
    font.pixelSize: Style.font.body
  }

  Text {
    id: valueText
    objectName: "cardActionValue"
    anchors.left: labelText.right
    anchors.leftMargin: Style.space(12)
    anchors.right: actionText.left
    anchors.rightMargin: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: row.value
    horizontalAlignment: Text.AlignRight
    wrapMode: Text.WrapAnywhere
    color: DesignTokens.foreground
    font.family: Typography.technicalFamily
    font.pixelSize: Style.font.body
  }

  Text {
    id: actionText
    anchors.right: parent.right
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: row.action
    color: DesignTokens.accent
    font.family: Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: row.clicked()
  }
}
