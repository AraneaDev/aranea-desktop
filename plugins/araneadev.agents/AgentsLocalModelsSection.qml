// Straylight local coding models section inside AgentsDropdown. Renders
// on-device and Tailnet-shared models with specs, status badge, and quick
// launch or start/stop/dismiss controls.
// Host Style.font exposes dynamic QObject token properties.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../araneadev.shared" as Aranea

Column {
  id: section

  // Normalized local model rows from AgentsLocalModels.buildLocalModelRows.
  property var rows: []
  // Optional PointerMoveGate filtering synthetic hover during layout shifts.
  property var pointerGate: null

  // Emitted when the user activates a local model action (launch, start, stop, dismiss).
  signal modelAction(string kind, var row)

  objectName: "localModelsSection"
  visible: (rows || []).length > 0
  spacing: Style.space(8)

  Aranea.StraylightLabel {
    text: "LOCAL MODELS // ON-DEVICE"
  }

  Repeater {
    model: section.rows || []

    delegate: Item {
      id: item
      required property int index
      required property var modelData

      width: section.width
      implicitHeight: rowLayout.implicitHeight + Style.space(12)

      Rectangle {
        anchors.fill: parent
        color: Util.alpha(Aranea.DesignTokens.foreground, 0.03)
        border.width: 1
        border.color: Util.alpha(item.modelData.tone === "accent" ? Aranea.DesignTokens.accent : item.modelData.tone === "amber" ? Aranea.DesignTokens.attention : item.modelData.tone === "urgent" ? Aranea.DesignTokens.urgent : Aranea.DesignTokens.foreground, item.modelData.tone === "plain" ? 0.14 : 0.35)
      }

      RowLayout {
        id: rowLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Style.space(10)
        anchors.rightMargin: Style.space(8)
        spacing: Style.space(8)

        ColumnLayout {
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          spacing: Style.space(2)

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(6)

            Text {
              textFormat: Text.PlainText
              text: String(item.modelData.name || "")
              color: Aranea.DesignTokens.foreground
              font.family: Aranea.Typography.uiFamily
              font.pixelSize: Style.font.body
              font.weight: Font.Medium
              elide: Text.ElideRight
              Layout.fillWidth: true
            }

            Text {
              textFormat: Text.PlainText
              visible: String(item.modelData.host || "") !== ""
              text: "@" + String(item.modelData.host || "")
              color: Aranea.DesignTokens.accentSecondary
              font.family: Aranea.Typography.monoFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: String(item.modelData.status || "")
              color: item.modelData.tone === "accent" ? Aranea.DesignTokens.accent : item.modelData.tone === "amber" ? Aranea.DesignTokens.attention : item.modelData.tone === "urgent" ? Aranea.DesignTokens.urgent : Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
              font.family: Aranea.Typography.monoFamily
              font.pixelSize: Style.font.bodySmall
            }

            Text {
              textFormat: Text.PlainText
              visible: String(item.modelData.specs || "") !== ""
              text: String(item.modelData.specs || "")
              color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
              font.family: Aranea.Typography.monoFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              Layout.fillWidth: true
            }
          }
        }

        Aranea.FilamentPill {
          refined: true
          visible: !!item.modelData.canLaunch
          text: ">_"
          pointerGate: section.pointerGate
          onClicked: section.modelAction("launchLocalModel", item.modelData)
        }

        Aranea.FilamentPill {
          refined: true
          visible: !!item.modelData.canStart
          text: "Start"
          pointerGate: section.pointerGate
          onClicked: section.modelAction("startLocalModel", item.modelData)
        }

        Aranea.FilamentPill {
          refined: true
          visible: !!item.modelData.canStop
          text: "Stop"
          pointerGate: section.pointerGate
          onClicked: section.modelAction("stopLocalModel", item.modelData)
        }

        Aranea.FilamentPill {
          refined: true
          visible: !!item.modelData.canDismiss
          text: "Dismiss"
          pointerGate: section.pointerGate
          onClicked: section.modelAction("dismissLocalSetup", item.modelData)
        }
      }
    }
  }
}
