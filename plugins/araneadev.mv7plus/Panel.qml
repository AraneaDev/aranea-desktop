// Aranea Shure MV7+ (araneadev.mv7plus, cloned from omarchy.mv7plus): the
// microphone's bar button and dropdown, present only while it is plugged in.
// The settings live in the microphone and are read and written through
// omarchy-audio-mv7plus; MicBridge.js shares them between monitors,
// MicLogic.js holds the rules and MicDropdown.qml draws them.
// Host Style exposes dynamic QObject token properties.
// qmllint disable missing-property
import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "MicLogic.js" as MicLogic
import "MicBridge.js" as MicBridge
import "../araneadev.shared" as Aranea

Panel {
  id: root
  moduleName: "omarchy.mv7plus"
  ipcTarget: "omarchy.mv7plus"

  // Builds the helper's command line; tests replace it.
  property var commandFor: function (args) {
    return ["omarchy-audio-mv7plus", "--json"].concat(args)
  }
  // Names of the sound devices now present; tests replace them.
  property var deviceNames: (Pipewire.nodes ? Pipewire.nodes.values : []).map(function (node) {
    return node && node.name ? String(node.name) : ""
  })
  // Whether a Shure microphone is plugged in. The older MV7 matches too, so
  // the helper has the last word (connected).
  readonly property bool present: deviceNames.some(function (name) {
    return /shure_mv7|mv7\+/i.test(name)
  })
  // Whether the helper found an MV7+.
  property bool connected: false
  // Why the last command failed, "" otherwise.
  property string error: ""
  // The microphone's settings (MicLogic.defaults names them).
  property var values: MicLogic.defaults()
  // The filter chosen on the thread.
  property string selected: "denoiser"
  // The row the keyboard is on, "" until a key reveals it.
  property string cursorRow: ""
  // The preset the keyboard is on.
  property int presetIndex: 0
  // A refused first read is tried once more: the system hands out access to
  // the device just after it appears.
  property bool retried: false
  // The rows the keyboard walks.
  readonly property var rows: MicLogic.rows(values, selected)
  // What the panel says about a failure.
  readonly property string problem: error === "permission" ? Commons.I18n.t("mv7plus.errorPermission").arg("/etc/udev/rules.d/62-shure-mv7plus.rules") : error
  // The dropdown's view, for tests.
  readonly property alias dropdown: dropdown
  // The dropdown's keyboard frame, for tests.
  readonly property alias frame: panel

  visible: connected
  implicitWidth: visible ? button.implicitWidth : 0
  implicitHeight: visible ? button.implicitHeight : 0

  // Opens the panel. The shell can ask at any time, but without the
  // microphone there are no settings to show.
  function open(): void {
    if (connected)
      controller.show()
  }

  // Takes the shared state (called by MicBridge).
  function show(state): void {
    connected = state.connected
    error = state.error
    values = state.values
    if (!connected && opened)
      close()
    if (MicBridge.leads(root) && error === "permission" && !retried) {
      retried = true
      settle.interval = 600
      settle.restart()
    } else if (error === "")
      retried = false
  }

  // Whether a Shure microphone is plugged in (called by MicBridge when this
  // widget takes over).
  function plugged(): bool {
    return present
  }

  // Runs the helper (called by MicBridge on one widget at a time).
  function run(args): void {
    helper.command = commandFor(args)
    helper.running = true
  }

  // Reads every setting again.
  function refresh(): void {
    MicBridge.send("status", ["status"])
  }

  // Changes one setting.
  function change(field: string, value: var): void {
    if (values[field] !== value)
      MicBridge.change(field, value, MicLogic.commandFor(field, value))
  }

  // Makes a change from MicLogic, if there is one.
  function make(wanted): void {
    if (wanted)
      change(wanted.field, wanted.value)
  }

  // Mutes or unmutes.
  function toggleMute(): void {
    change("muted", !values.muted)
  }

  // Applies a preset by its position.
  function applyPreset(index: int): void {
    MicBridge.send("preset", ["preset", MicLogic.PRESETS[index].name])
  }

  // Shows the keyboard cursor; true when a key only revealed it.
  function revealed(): bool {
    if (cursorRow !== "")
      return false
    cursorRow = "filters"
    return true
  }

  // Up and down walk the rows; left and right change the row they are on.
  function move(dx: int, dy: int): void {
    if (revealed())
      return
    if (dy !== 0)
      cursorRow = rows[Math.max(0, Math.min(rows.length - 1, rows.indexOf(cursorRow) + dy))]
    else if (cursorRow === "filters")
      selected = MicLogic.nextFilter(selected, dx)
    else if (cursorRow === "presets")
      presetIndex = Math.max(0, Math.min(MicLogic.PRESETS.length - 1, presetIndex + dx))
    else
      make(MicLogic.adjust(values, cursorRow, dx))
  }

  // Enter on the row the keyboard is on.
  function press(): void {
    if (revealed())
      return
    if (cursorRow === "presets")
      applyPreset(presetIndex)
    else
      make(MicLogic.press(values, cursorRow, selected))
  }

  // A row can go while the keyboard is on it, such as reverb's own.
  onRowsChanged: {
    if (cursorRow !== "" && rows.indexOf(cursorRow) < 0)
      cursorRow = "filters"
  }
  onPresentChanged: {
    if (!MicBridge.leads(root))
      return
    if (present) {
      retried = false
      settle.interval = 300
      settle.restart()
    } else {
      settle.stop()
      MicBridge.unplug()
    }
  }
  onOpenedChanged: {
    cursorRow = ""
    if (opened)
      refresh()
  }
  Component.onCompleted: {
    MicBridge.join(root, MicLogic.defaults())
    if (present && MicBridge.leads(root))
      refresh()
  }
  Component.onDestruction: MicBridge.leave(root)

  // The device needs a moment after it is plugged in, and after a refusal.
  Timer {
    id: settle
    onTriggered: root.refresh()
  }

  Process {
    id: helper
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: MicBridge.finish(MicLogic.readAnswer(text))
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: MicLogic.glyph(root.values.muted)
    tooltipText: "Shure MV7+ · " + MicLogic.caption(root.values)
    onPressed: function (which) {
      if (which === Qt.LeftButton)
        root.toggle()
      else
        root.toggleMute()
    }
  }

  Aranea.KeyboardPanelFrame {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(dropdown.implicitHeight)
    onCloseRequested: root.close()
    onTabRequested: function (direction) {
      root.switchPanel(direction)
    }
    onMoveRequested: function (dx, dy) {
      root.move(dx, dy)
    }
    onActivateRequested: root.press()
    onTextKey: function (text) {
      if (text.toLowerCase() === "m")
        root.toggleMute()
    }

    Flickable {
      id: scroller
      anchors.fill: parent
      contentWidth: width
      contentHeight: dropdown.implicitHeight
      clip: contentHeight > height
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds

      MicDropdown {
        id: dropdown
        width: scroller.width
        values: root.values
        selected: root.selected
        cursorRow: root.cursorRow
        presetIndex: root.presetIndex
        problem: root.problem
        onChange: function (field, value) {
          root.change(field, value)
        }
        onSelect: function (field) {
          root.selected = field
        }
        onPreset: function (index) {
          root.applyPreset(index)
        }
        // Keeps the keyboard's row on screen when the panel has to scroll.
        onCursorMoved: function (top, bottom) {
          if (scroller.interactive)
            scroller.contentY = Math.max(0, Math.min(Math.max(scroller.contentY, bottom - scroller.height), top))
        }
      }
    }
  }
}
