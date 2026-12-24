// The real Shure MV7+ panel against a stand-in microphone kept in a file:
// it appears only with the microphone, keys reveal and then change, the
// thread explains the chosen filter, automatic mode leaves two filters to
// the microphone, two bars agree, a refused change goes back, and
// unplugging closes it.
import QtQuick
import Quickshell
import Quickshell.Io
import "lib"
import "plugins/araneadev.mv7plus" as Microphone

ShellRoot {
  id: shell

  // Where the stand-in microphone keeps its settings.
  readonly property string statePath: Quickshell.env("XDG_RUNTIME_DIR") + "/microphone.json"
  // The sound devices the panels see.
  property var devices: ["alsa_input.pci-0000_00_1f.3.analog-stereo"]

  QmlTest {
    id: t
  }
  QtObject {
    id: fakeBar
    property string position: "top"
    property bool vertical: false
    property int barSize: 26
    property color foreground: "white"
    property color barForeground: "white"
    property color background: "#17151f"
    property string fontFamily: "monospace"
    property bool foregroundAnimationEnabled: false
    property color urgent: "#ff6688"
    property var activePopout: null
    function requestPopout(owner) {
      activePopout = owner
    }
    function releasePopout(owner) {
      if (activePopout === owner)
        activePopout = null
    }
    function hideTooltip(owner) {
    }
    function moduleWidgets(name) {
      return []
    }
  }
  component TestPanel: Microphone.Panel {
    bar: fakeBar
    deviceNames: shell.devices
    commandFor: function (args) {
      return ["python3", Quickshell.shellPath("fixtures/microphone.py"), shell.statePath].concat(args)
    }
  }
  TestPanel {
    id: mic
  }
  TestPanel {
    id: other
    ipcTarget: "omarchy.mv7plus.other"
  }
  // The same view without a window: inside the panel's never-mapped one
  // every item reads as hidden.
  Microphone.MicDropdown {
    id: bare
    width: 340
    values: mic.values
    selected: mic.selected
  }
  Process {
    id: setup
  }

  // The first item under PARENT with this objectName, or null.
  function find(parent, name) {
    for (var i = 0; i < parent.children.length; i++) {
      var child = parent.children[i]
      var hit = child.objectName === name ? child : find(child, name)
      if (hit)
        return hit
    }
    return null
  }

  // Part of the dropdown by its objectName.
  function part(name) {
    return find(mic.dropdown, name)
  }

  // Whether a part of the dropdown shows.
  function shows(name) {
    return find(bare, name).visible
  }

  // Checks the thread, the cursor and automatic mode.
  function keyChecks() {
    t.equal(mic.cursorRow, "", "opening shows no cursor")
    mic.press()
    t.equal([mic.cursorRow, mic.values.denoiser], ["filters", false], "the first Enter only reveals it")
    mic.press()
    t.check(mic.values.denoiser, "the next one switches the chosen filter")
    t.check(other.values.denoiser, "and the other bar shows it at once")
    t.equal(find(part("point-denoiser"), "word").text, "on", "the thread says so")
    mic.move(1, 0)
    mic.move(1, 0)
    t.equal(part("filterTitle").text, "Peak limiter", "left and right choose a filter")
    t.check(!shows("filterSwitch"), "one the microphone sets has no switch")
    mic.press()
    t.check(!mic.values.limiter, "and Enter leaves it alone")
    find(part("modes"), "pill-1").clicked()
    t.check(!mic.values.auto && shows("gain"), "Manual shows the gain")
    t.check(shows("filterSwitch"), "and hands the filter over")
    var before = bare.implicitHeight
    part("thread").select("compressor")
    t.check(shows("filterChoice"), "a filter with steps shows pills")
    t.equal(bare.implicitHeight, before, "without changing the panel's height")
    find(part("filterChoice"), "pill-2").clicked()
    t.equal(mic.values.compressor, 2, "a pill sets its step")
    t.waitFor(function () {
      return !mic.connected || mic.values.compressor === 2 && settled()
    }, 15000, "the microphone takes the changes", rowChecks)
  }

  // Whether every command has been answered.
  function settled() {
    log.reload()
    return log.text().indexOf("compressor medium") >= 0
  }

  FileView {
    id: log
    path: shell.statePath + ".log"
    blockLoading: true
    printErrors: false
  }

  // Checks the rows that hold numbers, reverb's own rows and the presets.
  function rowChecks() {
    t.equal(log.text().trim().split("\n"), ["denoiser on", "mode manual", "compressor medium"], "each change is sent once, in order")
    mic.move(0, -1)
    t.equal(mic.cursorRow, "tone", "up goes to the tone")
    mic.move(-1, 0)
    t.equal(mic.values.tone, -10, "left makes it darker")
    find(part("tone"), "slider").committed(47)
    t.equal(mic.values.tone, 50, "a dragged tone lands on a step")
    t.equal(find(part("tone"), "figure").text, "Bright +50%", "and is named")
    part("thread").select("reverb")
    mic.change("reverb", true)
    t.check(shows("reverbRows"), "reverb shows its own settings")
    mic.cursorRow = "reverbType"
    mic.press()
    t.equal(mic.values.reverbType, 1, "Enter steps the kind of reverb")
    part("thread").select("hpf")
    mic.cursorRow = "presets"
    mic.move(1, 0)
    mic.press()
    t.waitFor(function () {
      return mic.values.auto && mic.values.tone === 0 && !mic.values.reverb
    }, 15000, "a preset brings every setting back", function () {
      t.equal(other.values.tone, 0, "on every bar")
      setup.command = ["touch", shell.statePath + ".refuse"]
      setup.running = true
      t.step(500, refusalChecks)
    })
  }

  // A change the microphone refuses, then unplugging it.
  function refusalChecks() {
    mic.toggleMute()
    t.check(mic.values.muted, "a change shows at once")
    t.waitFor(function () {
      return !mic.values.muted
    }, 15000, "a refused one goes back", function () {
      shell.devices = []
      t.check(!mic.connected && !mic.visible && !mic.opened, "unplugging closes and hides it")
      t.equal(mic.implicitWidth, 0, "and frees its place on the bar")
      t.done()
    })
  }

  Component.onCompleted: {
    t.check(!mic.visible, "without the microphone there is no button")
    mic.open()
    mic.toggle()
    t.check(!mic.opened && !mic.frame.open, "and nothing to open")
    shell.devices = ["alsa_input.usb-Shure_Inc_Shure_MV7+-00.analog-stereo"]
    t.waitFor(function () {
      return mic.connected && other.connected
    }, 15000, "plugging it in shows it on both bars", function () {
      t.equal(mic.values.gain, 28, "with the microphone's own settings")
      mic.open()
      t.step(300, keyChecks)
    })
  }
}
