// The fingerprint setup card: the print on its web, what to do now, which
// finger and how far, and a way to try again after a failure.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea
import "PrintLogic.js" as PrintLogic

ColumnLayout {
  id: card

  // Owning Fingerprint entry holding all state and actions.
  required property var root
  // The registration being shown.
  readonly property var run: root.enrollment
  // Whether the run failed.
  readonly property bool failed: run.phase === "failed"

  spacing: Style.space(12)

  Aranea.StraylightLabel {
    text: "IDENTITY // FINGERPRINT"
  }

  PrintWeb {
    objectName: "web"
    Layout.alignment: Qt.AlignHCenter
    Layout.topMargin: Style.space(4)
    progress: card.run.progress
    failed: card.failed
  }

  Text {
    // The line's translation key, "" for none.
    readonly property string key: PrintLogic.statusKey(card.run)
    objectName: "status"
    Layout.fillWidth: true
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    // A space holds the line's height, so the web never shifts.
    text: key !== "" ? Commons.I18n.t(key) : " "
    color: card.failed ? Aranea.DesignTokens.urgent : Aranea.DesignTokens.foreground
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.heading
  }

  Text {
    objectName: "readout"
    Layout.fillWidth: true
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    text: PrintLogic.readout(card.run.finger, card.run.phase, card.run.stage, card.run.stages) || " "
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    font.family: Aranea.Typography.technicalFamily
    font.pixelSize: Style.font.bodySmall
  }

  Aranea.CardActionRow {
    objectName: "retry"
    Layout.fillWidth: true
    visible: card.failed
    label: "Fingerprint setup"
    action: "Try again"
    onClicked: card.root.retry()
  }

  Aranea.KeyHintStrip {
    Layout.fillWidth: true
    text: PrintLogic.hint(card.run.phase)
  }
}
