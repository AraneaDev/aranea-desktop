// The microphone panel's view: mute, how the level is set, tone, the filters
// on their thread with the chosen one explained, the headphone mix and the
// presets. Drawn from plain values; every change leaves as a signal.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../araneadev.shared" as Aranea
import "MicLogic.js" as MicLogic

ColumnLayout {
  id: dropdown

  // The microphone's settings (MicLogic.defaults names them).
  property var values: MicLogic.defaults()
  // The filter chosen on the thread.
  property string selected: "denoiser"
  // The row the keyboard is on, "" for none.
  property string cursorRow: ""
  // The preset the keyboard is on.
  property int presetIndex: 0
  // Why the last command failed, "" otherwise.
  property string problem: ""
  // Whether the chosen filter is left to the microphone.
  readonly property bool automatic: MicLogic.automatic(values, selected)
  // The chosen filter.
  readonly property var chosen: MicLogic.filter(selected)

  // Emitted to change a setting.
  signal change(string field, var value)
  // Emitted to choose a filter on the thread.
  signal select(string field)
  // Emitted to apply a preset by its position.
  signal preset(int index)
  // Emitted with the span of the row the keyboard moved to.
  signal cursorMoved(real top, real bottom)

  // Reports where the keyboard's row is.
  function reportCursor(): void {
    var item = {
      muted: header,
      auto: modes,
      gain: gainRow,
      tone: toneRow,
      filters: filters,
      reverbType: detailBox,
      reverbIntensity: detailBox,
      reverbMonitor: detailBox,
      voiceLevel: voiceRow,
      computerLevel: computerRow,
      presets: presetRow
    }[cursorRow]
    if (item)
      cursorMoved(item === header ? 0 : item.y - Style.space(8), item === presetRow ? implicitHeight : item.y + item.height + Style.space(8))
  }

  onCursorRowChanged: reportCursor()
  spacing: Style.space(10)

  // Plain text in the panel's type.
  component Label: Text {
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Aranea.DesignTokens.foreground
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.body
  }

  // A muted caption or value.
  component Quiet: Label {
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    font.pixelSize: Style.font.bodySmall
  }

  // Names a group of rows, as every panel does.
  component Caption: Label {
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    font.family: Aranea.Typography.technicalFamily
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    font.letterSpacing: Aranea.Typography.captionTracking
  }

  // Equal pills, one of them chosen.
  component Choice: RowLayout {
    id: choice
    // The labels.
    property var options: []
    // The chosen position.
    property int current: -1
    // The position the keyboard is on, -1 for none.
    property int cursor: -1
    // Emitted when a pill is clicked.
    signal picked(int index)
    spacing: Style.space(6)
    Repeater {
      model: choice.options
      Aranea.FilamentPill {
        required property int index
        required property string modelData
        objectName: "pill-" + index
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        refined: true
        text: modelData
        selected: choice.current === index
        hasCursor: choice.cursor === index
        onClicked: choice.picked(index)
      }
    }
  }

  // A web thread between groups.
  component Divider: Aranea.WebDivider {
    Layout.fillWidth: true
  }

  // A name, a slider and its value; the slider sits under them when tall.
  component Level: Item {
    id: gauge
    // The setting.
    property string field: ""
    // What it is called.
    property string label: ""
    // The lowest value.
    property real minimum: 0
    // The highest value.
    property real maximum: 100
    // One wheel notch.
    property real step: 5
    // Where the lit part starts.
    property real origin: minimum
    // The value now set.
    property real value: 0
    // Whether the keyboard is on it.
    property bool hasCursor: false
    // Whether the slider takes its own line.
    property bool tall: false
    // Turns a value into text.
    property var format: function (value) {
      return MicLogic.fit(gauge.field, value) + "%"
    }
    // Emitted when the slider is let go.
    signal committed(string field, real value)

    implicitHeight: tall ? name.implicitHeight + slider.implicitHeight + Style.space(6) : Style.space(26)
    Layout.fillWidth: true

    Aranea.FocusFrame {
      anchors.fill: parent
      anchors.leftMargin: -Style.space(6)
      anchors.rightMargin: -Style.space(6)
      focused: gauge.hasCursor
    }
    Label {
      id: name
      anchors.left: parent.left
      anchors.top: gauge.tall ? parent.top : undefined
      anchors.verticalCenter: gauge.tall ? undefined : parent.verticalCenter
      text: gauge.label
    }
    Quiet {
      id: figure
      objectName: "figure"
      anchors.right: parent.right
      anchors.baseline: name.baseline
      width: gauge.tall ? implicitWidth : Style.space(40)
      horizontalAlignment: Text.AlignRight
      font.family: Aranea.Typography.technicalFamily
      text: gauge.format(slider.liveValue)
    }
    Aranea.FilamentSlider {
      id: slider
      objectName: "slider"
      Accessible.name: gauge.label
      anchors.right: gauge.tall ? parent.right : figure.left
      anchors.rightMargin: gauge.tall ? 0 : Style.space(8)
      anchors.bottom: gauge.tall ? parent.bottom : undefined
      anchors.bottomMargin: Style.space(2)
      anchors.verticalCenter: gauge.tall ? undefined : parent.verticalCenter
      width: gauge.tall ? parent.width : Style.space(150)
      minimum: gauge.minimum
      maximum: gauge.maximum
      step: gauge.step
      origin: gauge.origin
      value: gauge.value
      onCommitted: function (value) {
        gauge.committed(gauge.field, MicLogic.fit(gauge.field, value))
      }
    }
  }

  Aranea.DropdownHeader {
    id: header
    objectName: "header"
    Layout.fillWidth: true
    refined: true
    surfaceLabel: "VOICE // MV7+"
    title: "Shure MV7+"
    caption: MicLogic.caption(dropdown.values)
    glyph: MicLogic.glyph(dropdown.values.muted)
    glyphColor: dropdown.values.muted ? Aranea.DesignTokens.urgent : Aranea.DesignTokens.accent
    Aranea.FilamentSwitch {
      objectName: "live"
      Accessible.name: "Microphone"
      checked: !dropdown.values.muted
      hasCursor: dropdown.cursorRow === "muted"
      onToggled: dropdown.change("muted", !dropdown.values.muted)
    }
  }

  Text {
    objectName: "problem"
    Layout.fillWidth: true
    visible: dropdown.problem !== ""
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    text: dropdown.problem
    color: Aranea.DesignTokens.urgent
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  Choice {
    id: modes
    objectName: "modes"
    Layout.fillWidth: true
    options: ["Automatic", "Manual"]
    current: dropdown.values.auto ? 0 : 1
    cursor: dropdown.cursorRow === "auto" ? current : -1
    onPicked: function (index) {
      dropdown.change("auto", index === 0)
    }
  }

  Level {
    id: gainRow
    objectName: "gain"
    visible: !dropdown.values.auto
    tall: true
    field: "gain"
    label: "Gain"
    maximum: 36
    step: 0.5
    value: dropdown.values.gain
    format: MicLogic.gainText
    hasCursor: dropdown.cursorRow === "gain"
    onCommitted: function (field, value) {
      dropdown.change(field, value)
    }
  }

  Level {
    id: toneRow
    objectName: "tone"
    tall: true
    field: "tone"
    label: "Tone"
    minimum: -100
    maximum: 100
    step: 10
    origin: 0
    value: dropdown.values.tone
    format: MicLogic.toneText
    hasCursor: dropdown.cursorRow === "tone"
    onCommitted: function (field, value) {
      dropdown.change(field, value)
    }
  }

  Divider {}

  MicThread {
    id: filters
    objectName: "thread"
    Layout.fillWidth: true
    values: dropdown.values
    selected: dropdown.selected
    hasCursor: dropdown.cursorRow === "filters"
    onSelect: function (field) {
      dropdown.select(field)
    }
  }

  // The chosen filter: its control, what it does, and reverb's own settings.
  Aranea.CutPlate {
    id: detailBox
    Layout.fillWidth: true
    implicitHeight: detail.implicitHeight + Style.space(20)
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.Straylight.chipAlpha)

    ColumnLayout {
      id: detail
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(10)
      spacing: Style.space(6)

      RowLayout {
        Layout.fillWidth: true
        // One height for a switch and for pills, so choosing never jumps.
        Layout.preferredHeight: Style.space(24)
        spacing: Style.space(12)
        Label {
          objectName: "filterTitle"
          Layout.fillWidth: true
          text: dropdown.chosen.title
        }
        Aranea.FilamentSwitch {
          objectName: "filterSwitch"
          Accessible.name: dropdown.chosen.title
          visible: !dropdown.automatic && !dropdown.chosen.options
          checked: !!dropdown.values[dropdown.selected]
          onToggled: dropdown.change(dropdown.selected, !dropdown.values[dropdown.selected])
        }
        Choice {
          objectName: "filterChoice"
          visible: !dropdown.automatic && !!dropdown.chosen.options
          Layout.preferredWidth: Style.space(214)
          options: dropdown.chosen.options || []
          current: Number(dropdown.values[dropdown.selected])
          onPicked: function (index) {
            dropdown.change(dropdown.selected, index)
          }
        }
      }
      Quiet {
        objectName: "filterAbout"
        Layout.fillWidth: true
        text: MicLogic.filterAbout(dropdown.values, dropdown.selected)
      }
      ColumnLayout {
        objectName: "reverbRows"
        Layout.fillWidth: true
        visible: dropdown.selected === "reverb" && !!dropdown.values.reverb
        spacing: Style.space(6)
        Choice {
          objectName: "reverbType"
          Layout.fillWidth: true
          options: MicLogic.REVERBS
          current: dropdown.values.reverbType
          cursor: dropdown.cursorRow === "reverbType" ? current : -1
          onPicked: function (index) {
            dropdown.change("reverbType", index)
          }
        }
        Level {
          field: "reverbIntensity"
          label: "Strength"
          value: dropdown.values.reverbIntensity
          hasCursor: dropdown.cursorRow === "reverbIntensity"
          onCommitted: function (field, value) {
            dropdown.change(field, value)
          }
        }
        RowLayout {
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(26)
          Label {
            Layout.fillWidth: true
            text: "Hear it in headphones"
          }
          Aranea.FilamentSwitch {
            objectName: "reverbMonitor"
            Accessible.name: "Hear it in headphones"
            checked: !!dropdown.values.reverbMonitor
            hasCursor: dropdown.cursorRow === "reverbMonitor"
            onToggled: dropdown.change("reverbMonitor", !dropdown.values.reverbMonitor)
          }
        }
      }
    }
  }

  Divider {}

  Caption {
    text: "HEADPHONES"
  }

  Level {
    id: voiceRow
    objectName: "voiceLevel"
    field: "voiceLevel"
    label: "Your voice"
    value: dropdown.values.voiceLevel
    hasCursor: dropdown.cursorRow === "voiceLevel"
    onCommitted: function (field, value) {
      dropdown.change(field, value)
    }
  }

  Level {
    id: computerRow
    objectName: "computerLevel"
    field: "computerLevel"
    label: "Computer"
    value: dropdown.values.computerLevel
    hasCursor: dropdown.cursorRow === "computerLevel"
    onCommitted: function (field, value) {
      dropdown.change(field, value)
    }
  }

  Divider {}

  Caption {
    text: "PRESETS"
  }

  Choice {
    id: presetRow
    objectName: "presets"
    Layout.fillWidth: true
    options: MicLogic.PRESETS.map(function (preset) {
      return preset.label
    })
    cursor: dropdown.cursorRow === "presets" ? dropdown.presetIndex : -1
    onPicked: function (index) {
      dropdown.preset(index)
    }
  }

  Aranea.KeyHintStrip {
    objectName: "keyHint"
    Layout.fillWidth: true
    text: MicLogic.hint(dropdown.cursorRow, dropdown.values, dropdown.selected)
  }
}
