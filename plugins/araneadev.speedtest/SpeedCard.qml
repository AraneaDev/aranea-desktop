// The speed test card: which test, the web dial, both figures, what is being
// measured, and the action row.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../araneadev.shared" as Aranea
import "SpeedLogic.js" as SpeedLogic

ColumnLayout {
  id: card

  // Owning SpeedTest entry holding all state and actions.
  required property var root
  // The test now shown.
  readonly property var test: root.current
  // Whether the disk is shown.
  readonly property bool disk: root.mode === "disk"
  // The half in the middle of the dial: the running one, else the first.
  readonly property bool secondShown: test.running && test.phase === test.phases[1]
  // Unit of every figure on the card.
  readonly property string unit: disk ? "MB/s" : "Mbps"
  // Names of the two halves.
  readonly property var names: disk ? ["Read", "Write"] : ["Download", "Upload"]
  // Muted text colour.
  readonly property color muted: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)

  spacing: Style.space(12)

  Aranea.StraylightLabel {
    text: card.disk ? "STORAGE // SPEED" : "UPLINK // SPEED"
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: Style.space(8)
    Repeater {
      model: [["internet", "Internet"], ["disk", "Disk"]]
      Aranea.FilamentPill {
        id: tab
        required property var modelData
        objectName: "tab-" + modelData[0]
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        refined: true
        labelFontFamily: Aranea.Typography.technicalFamily
        text: modelData[1]
        selected: card.root.mode === modelData[0]
        onClicked: card.root.showMode(tab.modelData[0])
      }
    }
  }

  WebDial {
    id: dial
    objectName: "dial"
    Layout.alignment: Qt.AlignHCenter
    Layout.topMargin: Style.space(4)
    first: SpeedLogic.fraction(card.test.first, scaleValue)
    second: SpeedLogic.fraction(card.test.second, scaleValue)
    // The reading at the end of the web.
    readonly property real scaleValue: SpeedLogic.scaleFor(card.root.mode, card.test.peak)

    Column {
      x: dial.centre - width / 2
      y: dial.centre - height / 2
      width: dial.hub * 2
      Text {
        objectName: "figure"
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: SpeedLogic.formatRate(card.secondShown ? card.test.second : card.test.first)
        color: Aranea.DesignTokens.foreground
        font.family: Aranea.Typography.technicalFamily
        font.pixelSize: Style.space(26)
      }
      Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: card.unit + " " + (card.disk ? card.names[card.secondShown ? 1 : 0].toLowerCase() : card.secondShown ? "up" : "down")
        color: card.muted
        font.family: Aranea.Typography.uiFamily
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: Style.space(20)
    Repeater {
      model: 2
      RowLayout {
        id: legend
        required property int index
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: Style.space(8)
        Rectangle {
          implicitWidth: Style.space(8)
          implicitHeight: implicitWidth
          radius: width / 2
          color: legend.index === 0 ? dial.firstColor : dial.secondColor
        }
        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: card.names[legend.index]
          color: Aranea.DesignTokens.foreground
          font.family: Aranea.Typography.uiFamily
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          objectName: "value-" + legend.index
          textFormat: Text.PlainText
          text: SpeedLogic.formatRate(legend.index === 0 ? card.test.first : card.test.second)
          color: Aranea.DesignTokens.foreground
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }

  Text {
    objectName: "subject"
    Layout.fillWidth: true
    visible: text !== ""
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    wrapMode: card.test.error !== "" ? Text.Wrap : Text.NoWrap
    elide: Text.ElideRight
    text: card.test.error || card.root.subject
    color: card.test.error !== "" ? Aranea.DesignTokens.urgent : card.muted
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  Aranea.CardActionRow {
    objectName: "action"
    Layout.fillWidth: true
    label: card.disk ? "Disk test" : "Internet test"
    action: card.root.action
    onClicked: card.root.toggleRun()
  }

  Aranea.KeyHintStrip {
    Layout.fillWidth: true
    text: SpeedLogic.hint(card.root.mode, card.root.action)
  }
}
