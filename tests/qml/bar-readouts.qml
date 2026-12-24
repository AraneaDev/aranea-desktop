// The audio and network bar buttons show a mono readout beside the glyph:
// the panel's own volume or Wi-Fi signal, through StraylightLogic.readout
// (whose values tests/js/straylight-logic.test.js pins), and none on a
// vertical bar.
import QtQuick
import Quickshell
import Quickshell.Networking
import "lib"
import "plugins/araneadev.audio" as Audio
import "plugins/araneadev.network" as Network
import "plugins/araneadev.shared/StraylightLogic.js" as Logic

ShellRoot {
  QmlTest {
    id: t
  }
  QtObject {
    id: barFixture
    property color barForeground: "white"
    property color foreground: "white"
    property color urgent: "red"
    property string fontFamily: "sans-serif"
    property string position: "top"
    property bool vertical: false
    property bool barHidden: false
    property bool foregroundAnimationEnabled: false
    property int barSize: 32
    function hideTooltip(owner) {
    }
    function moduleWidgets(name) {
      return []
    }
  }
  // The access point the Wi-Fi link is on.
  QtObject {
    id: homeNetwork
    property string name: "Home"
    property bool connected: true
    property bool known: true
    property bool stateChanging: false
    property real signalStrength: 0.71
    signal connectionFailed(int reason)
  }
  // The devices the panels are given instead of this machine's.
  readonly property var wifiLink: ({
      type: DeviceType.Wifi,
      name: "wlan0",
      connected: true,
      networks: {
        values: [homeNetwork]
      }
    })
  // A connected wired port.
  readonly property var wiredLink: ({
      type: DeviceType.Wired,
      name: "eth0",
      connected: true
    })
  Audio.Panel {
    id: audio
    bar: barFixture
  }
  Network.Panel {
    id: network
    bar: barFixture
    // A Wi-Fi link at 71%, so the readout has something to show.
    networkDevices: [wifiLink]
  }
  Network.Panel {
    id: wiredNetwork
    bar: barFixture
    // Ethernet up while a Wi-Fi link is also connected: the bar shows
    // Ethernet, so no Wi-Fi figure.
    networkDevices: [wifiLink, wiredLink]
  }
  Component.onCompleted: t.step(200, function () {
    var audioButton = t.findChild(audio, "barButton")
    var networkButton = t.findChild(network, "barButton")
    t.check(audioButton !== null && networkButton !== null, "both bar buttons are found")
    t.equal(audioButton.readoutText, audio.hasOutput ? Logic.readout("volume", audio.outputVolume, audio.outputMuted) : "", "audio reads out its output volume, nothing without an output")
    t.equal(networkButton.readoutText, Logic.readout("signal", network.signalStrength, false), "network reads out its Wi-Fi signal")
    t.equal(networkButton.readoutText, "71", "a 71% Wi-Fi link reads 71")
    t.equal(networkButton.labelText, "71", "a horizontal bar shows the network readout")
    t.equal(wiredNetwork.kind, "ethernet", "the wired fixture is on Ethernet")
    t.equal(t.findChild(wiredNetwork, "barButton").readoutText, "", "Ethernet shows no Wi-Fi figure even with Wi-Fi up")
    t.equal(audioButton.labelText, audioButton.readoutText, "a horizontal bar shows the audio readout")
    var horizontalWidth = networkButton.implicitWidth
    barFixture.vertical = true
    t.equal(audioButton.labelText, "", "a vertical bar shows the glyph only")
    t.equal(networkButton.labelText, "", "a vertical bar shows the network glyph only")
    barFixture.vertical = false
    t.check(horizontalWidth > networkButton.slotSize, "the readout widens the network slot")
    t.done()
  })
}
