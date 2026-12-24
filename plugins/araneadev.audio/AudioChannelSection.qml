// One audio channel (Output or Input) in the Aranea audio dropdown: the
// caption and level, a filament slider with the live signal glow, and
// the device list. Pure view: plain inputs in, signals out. A press on
// the slider within 300 ms of the dropdown's layout shifting
// (pointerGate.layoutChangedAt) is ignored unless the pointer has really
// moved onto it since, and so is a wheel step; device rows settle their clicks the same way, and
// the pending default's row pulses (busy).
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Ui
import "../araneadev.shared" as Aranea
import "../araneadev.shared/ClickSettle.js" as ClickSettle

Column {
  id: section

  // Section caption, e.g. "OUTPUT".
  property string caption: ""
  // Text shown instead of the slider when there is no device.
  property string emptyText: ""
  // A direct input mute control shares the existing caption row, keeping
  // microphone controls compact and the keyboard's slider stop unchanged.
  property bool microphoneControl: false
  // Channel state: {present, volume, muted, level}.
  property var channel: ({
      present: false,
      volume: 0,
      muted: false,
      level: 0
    })
  // Device rows: [{key, label, glyph, detail, available}]; the key is the
  // node's id and name (AudioLogic.deviceKey).
  property var devices: []
  // The key of the device shown as the default (marked active), "" for
  // none. Kept apart from devices, so a pending switch never rebuilds the
  // rows.
  property string shownKey: ""
  // Whether a switch to the shown default is pending: its row pulses.
  property bool shownBusy: false
  // Cursor here: -2 none, -1 the slider row, 0.. a device row.
  property int cursor: -2
  // Optional PointerMoveGate (qs.Ui) filtering synthetic hover from the
  // slider row or a device row moving under a still pointer.
  property var pointerGate: null

  // Emitted with a new volume from the slider.
  signal volumeMoved(real value)
  // Emitted when the slider is right-clicked (settled, as a press is).
  signal muteToggled
  // Emitted when device row INDEX, holding KEY, is chosen.
  signal deviceChosen(int index, string key)
  // Emitted when the pointer enters the slider row (-1) or device row INDEX.
  signal rowHovered(int index)

  spacing: Style.space(6)

  Item {
    id: captionRow
    property real pointerMovedAt: 0
    function clickSettled() {
      return ClickSettle.clickSettled({
        now: Date.now(),
        movedAt: captionRow.pointerMovedAt,
        layoutChangedAt: section.pointerGate ? Number(section.pointerGate.layoutChangedAt) || 0 : 0
      })
    }
    width: parent.width
    implicitHeight: Math.max(captionText.implicitHeight, levelText.implicitHeight)
    Text {
      id: captionText
      anchors.left: parent.left
      anchors.right: microphoneSwitch.visible ? microphoneSwitch.left : levelText.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      text: section.caption
      elide: Text.ElideRight
      color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
      font.family: Aranea.Typography.technicalFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: true
      font.letterSpacing: Aranea.Typography.captionTracking
    }
    Aranea.FilamentSwitch {
      id: microphoneSwitch
      objectName: "microphoneMute"
      Accessible.name: "Microphone"
      anchors.right: levelText.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      visible: section.microphoneControl && section.channel.present
      checked: !section.channel.muted
      clickGate: captionRow
      pointerGate: section.pointerGate
      onToggled: section.muteToggled()
      HoverHandler {
        id: muteHover
        onHoveredChanged: if (hovered && !section.pointerGate)
          section.rowHovered(-1)
        onPointChanged: if (section.pointerGate && muteHover.hovered && section.pointerGate.moved(muteHover.parent, {
          x: muteHover.point.position.x,
          y: muteHover.point.position.y
        })) {
          captionRow.pointerMovedAt = Date.now()
          section.rowHovered(-1)
        }
      }
      PanelToolTip {
        visible: muteHover.hovered
        text: section.channel.muted ? "Unmute microphone" : "Mute microphone"
        fontFamily: Aranea.Typography.uiFamily
      }
    }
    Text {
      id: levelText
      objectName: "levelText"
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      visible: section.channel.present
      text: section.channel.muted ? "muted" : Math.round((slider.dragging ? slider.liveValue : section.channel.volume) * 100) + "%"
      color: Aranea.DesignTokens.foreground
      font.family: Aranea.Typography.technicalFamily
      font.pixelSize: Style.font.body
    }
  }
  Text {
    objectName: "emptyText"
    visible: !section.channel.present
    text: section.emptyText
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.body
  }
  Item {
    id: sliderRow
    // When the gate last accepted a real pointer move over the slider row
    // (Date.now()), 0 for never.
    property real pointerMovedAt: 0

    // Whether a pointer press may move the slider (its clickGate): settled
    // since the dropdown's last layout shift, or moved onto since.
    function clickSettled() {
      return ClickSettle.clickSettled({
        now: Date.now(),
        movedAt: sliderRow.pointerMovedAt,
        layoutChangedAt: section.pointerGate ? Number(section.pointerGate.layoutChangedAt) || 0 : 0
      })
    }

    width: parent.width
    height: slider.implicitHeight + Style.space(6)
    visible: section.channel.present
    Aranea.FocusFrame {
      objectName: "cursorOutline"
      anchors.fill: parent
      focused: section.cursor === -1
    }
    Aranea.FilamentSlider {
      id: slider
      objectName: "channelSlider"
      Accessible.name: section.microphoneControl ? "Microphone volume" : "Output volume"
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      value: section.channel.volume
      muted: section.channel.muted
      level: section.channel.level
      clickGate: sliderRow
      // A wheel step right after a layout shift is settled too.
      gateWheel: true
      pointerGate: section.pointerGate
      onMoved: function (value) {
        section.volumeMoved(value)
      }
      onRightClicked: if (sliderRow.clickSettled())
        section.muteToggled()
    }
    HoverHandler {
      id: sliderHover
      onHoveredChanged: if (hovered && !section.pointerGate)
        section.rowHovered(-1)
      onPointChanged: if (section.pointerGate && sliderHover.hovered && section.pointerGate.moved(sliderHover.parent, {
        x: sliderHover.point.position.x,
        y: sliderHover.point.position.y
      })) {
        sliderRow.pointerMovedAt = Date.now()
        section.rowHovered(-1)
      }
    }
  }
  Repeater {
    model: section.devices
    Aranea.NodeDeviceRow {
      refined: true
      required property var modelData
      required property int index
      objectName: "deviceRow"
      width: section.width
      glyph: modelData.glyph
      label: modelData.label
      detail: modelData.detail
      active: !!modelData.available && String(modelData.key) === section.shownKey
      // The default device carries the selected highlight.
      selected: active
      available: modelData.available
      busy: active && section.shownBusy
      hasCursor: section.cursor === index
      pointerGate: section.pointerGate
      onChosen: section.deviceChosen(index, String(modelData.key))
      onEntered: if (modelData.available)
        section.rowHovered(index)
    }
  }
}
