// Overlay window for the Aranea reminders flow. Created by ReminderFlow.qml
// when running on-screen; tests leave it out and drive ReminderFlow directly.
// Host Style.font exposes dynamic QObject tokens; PanelWindow is provided at runtime.
// qmllint disable missing-property
// qmllint disable uncreatable-type

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../araneadev.shared" as Aranea

PanelWindow {
  id: panel

  // Owning ReminderFlow entry holding all state and actions.
  required property var root
  // Card width capped to screen gaps.
  property int cardWidth: Math.min(Style.space(420), panel.width - Style.gapsOut * 2)

  // Gives keyboard focus to the reminder key handler.
  function focusKeys(): void {
    keyCatcher.forceActiveFocus()
  }

  Aranea.OverlayRevealGate {
    id: revealGate
    window: panel
    active: panel.visible
  }

  Aranea.SurfaceMotion {
    id: surfaceMotion
    opened: panel.root.opened
    motionEnabled: panel.root.motionEnabled
  }

  visible: surfaceMotion.present
  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  color: "transparent"
  WlrLayershell.namespace: "omarchy-reminders"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: surfaceMotion.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  mask: Region {
    width: surfaceMotion.opened ? panel.width : 0
    height: surfaceMotion.opened ? panel.height : 0
  }
  exclusionMode: ExclusionMode.Ignore

  Rectangle {
    anchors.fill: parent
    color: panel.root.scrim
    opacity: surfaceMotion.opacity
  }

  MouseArea {
    anchors.fill: parent
    enabled: surfaceMotion.opened
    onClicked: panel.root.dismiss()
  }

  Aranea.SurfaceCard {
    id: card
    scale: surfaceMotion.scale
    opacity: surfaceMotion.opacity
    enabled: surfaceMotion.opened
    width: panel.cardWidth
    height: contentColumn.implicitHeight + card.contentTopInset + card.contentBottomInset
    anchors.centerIn: parent
    contentPadding: panel.root.contentMargin

    MouseArea {
      anchors.fill: parent
      onClicked: {}
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function (event) {
        if (panel.root.handleKey(event))
          event.accepted = true
      }
    }

    ColumnLayout {
      id: contentColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.topMargin: card.contentTopInset
      anchors.leftMargin: card.contentLeftInset
      anchors.rightMargin: card.contentRightInset
      spacing: Style.space(10)

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        Aranea.StraylightLabel {
          text: "REMINDER"
        }

        Item {
          Layout.fillWidth: true
        }

        Aranea.StraylightLabel {
          text: panel.root.subtitleText
          color: panel.root.accent
        }
      }

      Aranea.WebDivider {
        Layout.fillWidth: true
      }

      Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(Style.space(38), inputText.implicitHeight + Style.space(12))

        Rectangle {
          anchors.fill: parent
          color: Util.alpha(panel.root.foreground, 0.04)
          border.width: 1
          border.color: Util.alpha(panel.root.accent, 0.55)
        }

        Text {
          id: inputText
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          text: panel.root.filterText || panel.root.promptText
          color: panel.root.foreground
          opacity: panel.root.filterText ? 1 : 0.58
          font.family: panel.root.step === "minutes" ? Aranea.Typography.technicalFamily : panel.root.fontFamily
          font.pixelSize: Style.font.heading
          elide: Text.ElideRight
        }
      }

      Aranea.WebDivider {
        Layout.fillWidth: true
      }

      Aranea.KeyHintStrip {
        Layout.fillWidth: true
        text: panel.root.hintText
      }
    }
  }
}
