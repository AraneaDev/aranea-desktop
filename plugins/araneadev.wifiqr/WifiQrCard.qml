// The Wi-Fi sharing card: the network's name, its code, and the password row.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea
import "QrLogic.js" as QrLogic

ColumnLayout {
  id: card

  // Owning WifiQr entry holding all state and actions.
  required property var root
  // Screen pixels per logical pixel, for sharp module edges.
  property real pixelRatio: 1
  // Side of the square kept for the code.
  readonly property int codeSpace: Style.space(272)
  // Muted text colour.
  readonly property color muted: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)

  spacing: Style.space(12)

  Aranea.StraylightLabel {
    text: "UPLINK // SHARE"
  }

  Text {
    objectName: "network"
    Layout.fillWidth: true
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    elide: Text.ElideRight
    text: card.root.ssid || "Wi-Fi"
    color: Aranea.DesignTokens.foreground
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.heading
    font.weight: Font.DemiBold
  }

  Item {
    Layout.alignment: Qt.AlignHCenter
    implicitWidth: card.codeSpace
    // Keeps its place while the code is made, so the card does not jump.
    implicitHeight: card.root.error !== "" ? message.implicitHeight + Style.space(24) : card.codeSpace

    // White with a four-module margin: what a scanner needs on dark glass.
    Rectangle {
      id: code
      objectName: "code"
      // Side of one module.
      readonly property real module: QrLogic.moduleSize(card.codeSpace, card.root.codeSize, card.pixelRatio)
      visible: card.root.ready
      anchors.centerIn: parent
      width: module * card.root.codeSize
      height: width
      color: "white"
      // A mirrored code does not scan, also in right-to-left languages.
      LayoutMirroring.enabled: false
      LayoutMirroring.childrenInherit: true

      Repeater {
        model: card.root.codeRuns
        Rectangle {
          required property var modelData
          x: modelData.x * code.module
          y: modelData.y * code.module
          width: modelData.length * code.module
          height: code.module
          antialiasing: false
          color: "#111111"
        }
      }
    }

    Text {
      id: message
      objectName: "message"
      visible: !card.root.ready
      anchors.centerIn: parent
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: card.root.error || Commons.I18n.t("wifiqr.generating")
      color: card.root.error !== "" ? Aranea.DesignTokens.urgent : card.muted
      font.family: Aranea.Typography.uiFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  Text {
    objectName: "notice"
    Layout.fillWidth: true
    visible: card.root.error === ""
    opacity: card.root.ready ? 1 : 0
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    text: card.root.notice || (card.root.secured ? "Scan to join" : "Scan to join, no password needed")
    color: card.root.noticeFailed ? Aranea.DesignTokens.urgent : card.muted
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  Aranea.CardActionRow {
    objectName: "action"
    Layout.fillWidth: true
    visible: card.root.error === "" && (card.root.secured || !card.root.ready)
    opacity: card.root.ready ? 1 : 0
    enabled: card.root.ready
    label: "Password"
    value: card.root.password || "••••••••••••"
    action: card.root.passwordVisible ? "Hide" : "Show"
    onClicked: card.root.togglePassword()
  }

  Aranea.KeyHintStrip {
    Layout.fillWidth: true
    text: QrLogic.hint(card.root.ready && card.root.secured, card.root.passwordVisible)
  }
}
