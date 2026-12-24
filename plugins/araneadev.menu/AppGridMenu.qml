// Right-click menu of an app in the app grid: open it, keep it in the dock
// (while the dock is on) or uninstall it.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Item {
  id: menu

  // The grid's state (AppGrid.qml).
  required property var root
  // App the menu is for; kept while it fades so its rows do not change.
  readonly property var entry: menu.root.menuEntry
  // Rows shown, each with its label and what it does.
  readonly property var rows: {
    var list = [
      {
        label: "Open",
        action: "open"
      }
    ]
    if (menu.root.dock.enabled)
      list.push({
        label: menu.root.isPinned(menu.entry) ? "Remove from dock" : "Keep in dock",
        action: "dock"
      })
    list.push({
      label: "Uninstall",
      action: "uninstall"
    })
    return list
  }

  // Carries out a row for the menu's app.
  function trigger(action: string): void {
    if (action === "open")
      menu.root.launch(menu.entry)
    else if (action === "dock")
      menu.root.togglePinned(menu.entry)
    else
      menu.root.requestUninstall(menu.entry)
  }

  visible: menu.entry !== null
  width: Style.space(176)
  height: column.implicitHeight + Style.space(20)

  Aranea.StraylightSlab {
    anchors.fill: parent
    cut: Aranea.Straylight.smallCut
    glass: false
    glow: false
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
  }

  Column {
    id: column
    y: Style.space(10)
    width: parent.width

    Repeater {
      model: menu.rows

      Item {
        id: row
        required property var modelData
        width: column.width
        height: Style.space(32)

        Item {
          anchors.fill: parent
          anchors.leftMargin: Style.space(6)
          anchors.rightMargin: Style.space(6)

          Aranea.HoverTint {}
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          x: Style.space(16)
          textFormat: Text.PlainText
          text: row.modelData.label
          color: row.modelData.action === "uninstall" ? Aranea.DesignTokens.urgent : menu.root.style.foreground
          font.family: menu.root.style.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: menu.trigger(row.modelData.action)
        }
      }
    }
  }
}
