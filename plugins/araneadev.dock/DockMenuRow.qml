// One row of a dock menu: a label, with a check mark for the choice in effect
// or an arrow for a row that opens a submenu.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Item {
  id: row

  // The label.
  property string text: ""
  // Whether it is the choice in effect.
  property bool checked: false
  // Whether it stays lit while its submenu is open.
  property bool highlighted: false
  // Whether it opens a submenu.
  property bool submenu: false
  // Whether that submenu opens on the near side.
  property bool submenuBefore: false
  // Whether it ends something, and is drawn in the urgent colour.
  property bool destructive: false
  // Whether the pointer is on it.
  readonly property bool hovered: pointer.containsMouse

  // The row was clicked.
  signal triggered

  width: parent ? parent.width : 0

  Aranea.StraylightSelection {
    anchors.fill: parent
    anchors.leftMargin: Style.space(6)
    anchors.rightMargin: Style.space(6)
    hovered: row.hovered || row.highlighted
  }

  Text {
    objectName: "dockMenuLabel"
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.leftMargin: Style.space(16)
    textFormat: Text.PlainText
    text: row.text
    color: row.destructive ? Aranea.DesignTokens.urgent : Aranea.DesignTokens.foreground
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    anchors.rightMargin: Style.space(16)
    visible: row.checked || row.submenu
    textFormat: Text.PlainText
    text: row.submenu ? (row.submenuBefore ? "‹" : "›") : "✓"
    color: row.submenu ? Aranea.DesignTokens.foreground : Aranea.DesignTokens.accent
    opacity: row.submenu ? Aranea.DesignTokens.secondaryOpacity : 1
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  MouseArea {
    id: pointer
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: row.triggered()
  }
}
