// One app of the app grid: its icon over a name of up to two lines.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Item {
  id: cell

  // Icon URL.
  property string iconSource: ""
  // App name.
  property string label: ""
  // Whether Enter opens this app.
  property bool selected: false
  // Whether hover may light the cell.
  property bool hoverActive: true
  // Host PointerMoveGate, so scrolling under a still pointer lights nothing.
  property var pointerGate: null
  // Edge length of the icon.
  property int iconSize: Style.space(48)
  // Menu style tokens (MenuStyle.qml).
  required property var style

  // A left click.
  signal activated
  // A right click, with its place in the cell.
  signal menuRequested(real x, real y)

  Item {
    anchors.fill: parent
    anchors.margins: Style.space(3)

    Aranea.HoverTint {
      active: cell.hoverActive && !cell.selected
      pointerGate: cell.pointerGate
    }

    Aranea.FocusFrame {
      anchors.fill: parent
      focused: cell.selected
    }
  }

  Image {
    id: icon
    anchors.horizontalCenter: parent.horizontalCenter
    y: Style.space(14)
    width: cell.iconSize
    height: cell.iconSize
    sourceSize: Qt.size(cell.iconSize * 2, cell.iconSize * 2)
    source: cell.iconSource
    fillMode: Image.PreserveAspectFit
    smooth: true
    mipmap: true
  }

  Text {
    objectName: "appGridLabel"
    anchors.top: icon.bottom
    anchors.topMargin: Style.space(8)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: Style.space(10)
    anchors.rightMargin: Style.space(10)
    textFormat: Text.PlainText
    text: cell.label
    color: cell.selected ? cell.style.selectedText : cell.style.foreground
    font.family: cell.style.fontFamily
    font.pixelSize: Style.font.bodySmall
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    maximumLineCount: 2
    elide: Text.ElideRight
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function (mouse) {
      if (mouse.button === Qt.RightButton)
        cell.menuRequested(mouse.x, mouse.y)
      else
        cell.activated()
    }
  }
}
