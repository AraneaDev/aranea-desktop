// The real Network panel's Wi-Fi, band, DNS, Saved and keyboard behaviour,
// driven only through its view data, actions and key presses, so it holds
// wherever the panel keeps that state. NetworkManager and commands are fake.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking
import "fixtures/network-host" as NetworkBoundary
import "lib"
import "plugins/araneadev.network" as Network

ShellRoot {
  id: shell
  // The panel under test.
  readonly property var network: panelLoader.item
  // The network joined at first.
  property var home: null
  // A saved network.
  property var cafe: null
  // An unknown network with a passphrase.
  property var stranger: null
  // An unknown 802.1X network.
  property var office: null

  QmlTest {
    id: t
  }
  TestCase {
    id: keys
    when: false
  }
  NetworkFixture {
    id: fixture
  }
  // One access point as NetworkManager's service presents it; calls records
  // what the panel asked of it.
  component FakeNetwork: QtObject {
    property string name
    property bool connected: false
    property bool known: false
    property bool stateChanging: false
    property real signalStrength: 0.5
    property int security: WifiSecurityType.Wpa2Psk
    property var calls: []
    // NetworkManager gave up joining, for REASON.
    signal connectionFailed(int reason)
    // Records a join without a passphrase.
    function connect() {
      calls = calls.concat(["connect"])
    }
    // Records a disconnect.
    function disconnect() {
      calls = calls.concat(["disconnect"])
    }
    // Records a forget.
    function forget() {
      calls = calls.concat(["forget"])
    }
    // Records a join with the passphrase PSK.
    function connectWithPsk(psk) {
      calls = calls.concat(["psk " + psk])
    }
  }
  Component {
    id: fakeNetwork
    FakeNetwork {}
  }
  QtObject {
    id: radio
    property int type: DeviceType.Wifi
    property string name: "wlan0"
    property bool connected: true
    property bool scannerEnabled: false
    property var networks: ({
        values: []
      })
  }
  // The bar, as far as the panel asks of it.
  QtObject {
    id: host
    property string position: "top"
    property string fontFamily: "sans-serif"
    property color foreground: "white"
    property color barForeground: "white"
    property color urgent: "red"
    property bool vertical: false
    property bool foregroundAnimationEnabled: false
    property int sizeHorizontal: 32
    property int iconSize: 16
    property int barSize: 32
    property int iconCanvas: 24
    property int iconSlot: 32
    function showTooltip() {
    }
    function hideTooltip() {
    }
  }
  Window {
    visible: true
    width: 1000
    height: 900
    Loader {
      id: panelLoader
      active: false
      sourceComponent: Component {
        Network.Panel {}
      }
    }
  }

  // Publishes LIST as the access points in range.
  function publish(list) {
    radio.networks = {
      values: list
    }
  }
  // The listed networks, in order.
  function ssids() {
    return network.networkView.wifi.rows.map(function (row) {
      return row.key
    })
  }
  // The action argument naming SSID's row.
  function rowArg(ssid) {
    return {
      index: ssids().indexOf(ssid),
      key: ssid
    }
  }
  // The drawn cursor: shown, section, index, on the forget button.
  function cursor() {
    var c = network.networkView.cursor
    return [c.active, c.section, c.index, c.action]
  }
  // Presses KEY in the panel.
  function press(key) {
    network.keyCatcher.forceActiveFocus()
    keys.keyClick(key)
  }
  // The uuids of the Saved rows, in order.
  function savedKeys() {
    return network.networkView.saved.map(function (row) {
      return row.key
    })
  }

  Component.onCompleted: {
    home = fakeNetwork.createObject(shell, {
      name: "Home",
      connected: true,
      known: true
    })
    cafe = fakeNetwork.createObject(shell, {
      name: "Cafe",
      known: true,
      signalStrength: 0.8
    })
    stranger = fakeNetwork.createObject(shell, {
      name: "Stranger",
      signalStrength: 0.4
    })
    office = fakeNetwork.createObject(shell, {
      name: "Office",
      signalStrength: 0.2,
      security: WifiSecurityType.Wpa2Eap
    })
    fixture.configure({
      delay: 0,
      response: "iface\twlan0\ntype\twifi\nssid\tHome",
      band: {
        band: "5",
        selected: "auto",
        available: "2.4 5"
      },
      bandDelay: 0.5,
      dnsDelay: 0.3,
      deleteDelay: 0.3,
      vpnApps: {
        apps: [
          {
            name: "Work VPN",
            label: "Work VPN app",
            open: ["work-vpn"],
            detect: {
              interface: "tun*"
            }
          }
        ]
      },
      links: [
        {
          ifname: "wlan0",
          operstate: "UP",
          addr_info: [
            {
              local: "192.0.2.10"
            }
          ]
        },
        {
          ifname: "tun0",
          operstate: "UNKNOWN",
          addr_info: [
            {
              local: "198.51.100.7"
            }
          ]
        }
      ],
      profiles: [
        {
          name: "Hotel profile",
          uuid: "u-hotel",
          ssid: "Hotel",
          timestamp: 200
        },
        {
          name: "Train",
          uuid: "u-train",
          ssid: "Train",
          timestamp: 100
        },
        {
          name: "Cafe",
          uuid: "u-cafe",
          ssid: "Cafe",
          timestamp: 50
        }
      ]
    }, start)
  }

  // Opens the panel and waits for its first scan.
  function start() {
    NetworkBoundary.Networking.wifiEnabled = true
    publish([stranger, office, cafe, home])
    NetworkBoundary.Networking.devices = {
      values: [radio]
    }
    panelLoader.active = true
    network.bar = host
    t.waitFor(function () {
      return network.networkView.wifi.rows.length === 4
    }, 2000, "the panel lists the networks in range", function () {
      t.equal(ssids(), ["Home", "Cafe", "Stranger", "Office"], "connected first, then known, then by signal")
      t.check(!radio.scannerEnabled, "a closed panel never claims the scanner")
      network.open()
      t.check(!radio.scannerEnabled, "opening defers the scan past the first frame")
      t.equal(cursor(), [false, "wifi", 0, false], "a fresh open puts a hidden cursor on the first network")
      t.waitFor(function () {
        return radio.scannerEnabled
      }, 2000, "the scan starts", function () {
        t.waitFor(function () {
          return savedKeys().length === 2
        }, 3000, "saved profiles are read", wifiChecks)
      })
    })
  }

  // Joining, a wrong password, stale rows and a completed join.
  function wifiChecks() {
    t.equal(savedKeys(), ["u-hotel", "u-train"], "saved leaves out networks in range, most recent first")
    t.equal(network.networkView.interfaces.map(function (row) {
      return [row.key, row.detail]
    }), [["wlan0", "Wi-Fi · connected · 192.0.2.10"]], "the interface row carries its address")
    t.equal(network.networkView.vpnLine, "VPN · Work VPN up", "a VPN app is seen by its interface")
    network.handleAction("wifiPrimary", {
      index: 2,
      key: "Cafe"
    })
    t.check(cafe.calls.length === 0 && stranger.calls.length === 0 && network.promptView.ssid === "", "a click on a row that changed does nothing")
    network.handleAction("wifiPrimary", rowArg("Stranger"))
    t.equal([network.promptView.ssid, network.promptView.enterprise], ["Stranger", false], "an unknown secured network asks for its passphrase")
    network.handleAction("promptSubmit")
    t.equal(stranger.calls, [], "an empty passphrase is not sent")
    network.handleAction("passphraseEdited", {
      text: "wrong"
    })
    network.handleAction("promptSubmit")
    t.equal(stranger.calls, ["psk wrong"], "the passphrase goes to the chosen network")
    t.check(network.promptView.busy && network.networkView.wifi.disabled, "joining locks the rows")
    network.handleAction("wifiPrimary", rowArg("Cafe"))
    t.equal(cafe.calls, [], "a second join is refused while one runs")
    stranger.connectionFailed(ConnectionFailReason.WifiAuthTimeout)
    t.equal([network.promptView.ssid, network.promptView.failed, network.wifiStatusView["Stranger"].failed], ["Stranger", true, true], "a wrong password keeps the prompt and says so")
    t.waitFor(function () {
      return !network.promptView.failed
    }, 4000, "the failure clears so the field comes back", function () {
      cafe.connectionFailed(ConnectionFailReason.WifiAuthTimeout)
      t.equal(network.promptView.ssid, "Stranger", "a background failure elsewhere does not move the prompt")
      network.handleAction("passphraseEdited", {
        text: "right"
      })
      network.handleAction("promptSubmit")
      home.connected = false
      stranger.connected = true
      t.equal([network.promptView.ssid, network.promptView.passphrase, network.networkView.wifi.disabled], ["", "", false], "a completed join closes the prompt and drops the passphrase")
      t.equal([ssids()[0], network.wifiStatusView["Stranger"].text], ["Stranger", "Connected"], "the joined network leads the list")
      enterpriseChecks()
    })
  }

  // An 802.1X join needs an identity and keeps its password off argv.
  function enterpriseChecks() {
    network.handleAction("wifiPrimary", rowArg("Office"))
    t.check(network.promptView.enterprise, "an 802.1X network asks for an identity")
    network.handleAction("passphraseEdited", {
      text: "s3cret"
    })
    network.handleAction("promptSubmit")
    t.check(!network.networkView.wifi.disabled, "a missing identity is not sent")
    network.handleAction("identityEdited", {
      text: "someone"
    })
    network.handleAction("promptSubmit")
    t.equal(network.wifiStatusView["Office"].busy, true, "the 802.1X join is tracked")
    t.waitFor(function () {
      return fixture.state.enterpriseInput !== undefined
    }, 3000, "the 802.1X profile is created", function () {
      t.check(fixture.state.enterpriseArgv.indexOf("someone") >= 0, "the identity is in the profile")
      t.check(fixture.state.enterpriseArgv.join(" ").indexOf("s3cret") < 0 && fixture.state.enterpriseInput.indexOf("s3cret") >= 0, "the password goes over stdin only")
      stranger.connected = false
      office.connected = true
      t.check(!network.networkView.wifi.disabled, "the 802.1X join completes")
      office.connected = false
      home.connected = true
      network.refresh()
      bandChecks()
    })
  }

  // The band switch and DNS share one command at a time; the last pick wins.
  function bandChecks() {
    t.waitFor(function () {
      return network.networkView.band.visible
    }, 6000, "the band section appears with two bands", function () {
      var band = network.networkView.band
      t.check(band.auto && !band.pillsVisible, "Automatic hides the band pills")
      network.handleAction("bandAuto")
      band = network.networkView.band
      t.equal([band.auto, band.busy, band.pillsVisible, band.selectedBand], [false, true, true, "5"], "leaving Automatic pins the live band at once")
      network.handleAction("band", {
        key: "2.4"
      })
      t.equal(network.networkView.band.selectedBand, "5", "a second band pick is refused while one runs")
      network.handleAction("dns", {
        key: "Google"
      })
      network.handleAction("dns", {
        key: "Cloudflare"
      })
      t.equal(network.networkView.dns.selectedProvider, "Cloudflare", "a DNS pick shows at once")
      t.waitFor(function () {
        return !network.networkView.band.busy && network.networkView.dns.pendingProvider === "" && (fixture.state.log || []).length === 2
      }, 5000, "both changes settle", function () {
        t.equal(fixture.state.log, ["band 5", "dns Cloudflare"], "the queued DNS pick runs after the band, last pick only")
        t.equal([network.networkView.band.selectedBand, network.networkView.dns.selectedProvider], ["5", "Cloudflare"], "both settled choices stay")
        fixture.configure({
          bandExit: 1
        }, function () {
          network.handleAction("band", {
            key: "2.4"
          })
          t.waitFor(function () {
            return !network.networkView.band.busy
          }, 5000, "a refused pin settles", function () {
            t.equal(network.networkView.band.selectedBand, "5", "a refused pin goes back to the band in force")
            keyboardChecks()
          })
        })
      })
    })
  }

  // The keyboard cursor follows its row and never acts on another.
  function keyboardChecks() {
    network.close()
    t.check(!radio.scannerEnabled, "closing releases the scanner")
    network.open()
    press(Qt.Key_Return)
    t.equal(cursor(), [true, "wifi", 0, false], "the first Enter only reveals the cursor")
    t.equal(home.calls, [], "revealing does not disconnect")
    press(Qt.Key_Down)
    t.equal([cursor()[2], ssids()[1]], [1, "Cafe"], "Down moves to the next network")
    press(Qt.Key_Right)
    t.equal(cursor(), [true, "wifi", 1, true], "Right reaches a saved network's forget button")
    office.known = true
    office.signalStrength = 0.9
    network.refresh()
    t.equal(cursor(), [true, "wifi", 2, true], "a re-sort takes the cursor and its forget focus along")
    office.known = false
    office.signalStrength = 0.2
    network.refresh()
    t.equal(cursor(), [true, "wifi", 1, false], "forget focus drops when a network without one takes the old row")
    press(Qt.Key_Right)
    publish([cafe, stranger])
    t.equal(cursor(), [true, "wifi", 0, false], "also when the list shrinks")
    publish([home, cafe, stranger, office])
    t.equal(cursor(), [true, "wifi", 1, false], "the cursor stays on its network")
    press(Qt.Key_Right)
    cafe.connected = true
    home.connected = false
    network.refresh()
    t.equal(cursor(), [true, "wifi", 0, false], "the cursor follows its network when the list re-sorts, off a forget button that is gone")
    cafe.connected = false
    home.connected = true
    network.refresh()
    t.equal(cursor(), [true, "wifi", 1, false], "and follows it back")
    publish([home, stranger, office])
    t.check(!cursor()[0], "a network vanishing under the outline hides it")
    press(Qt.Key_Return)
    t.check(stranger.calls.length === 2 && network.promptView.ssid === "", "Enter does not act on the row that slid in")
    publish([home, cafe, stranger, office])
    press(Qt.Key_Up)
    press(Qt.Key_Down)
    var at = cursor()
    t.check(at[0] && at[1] === "wifi", "the cursor is usable again")
    network.handleAction("wifiForget", rowArg("Cafe"))
    t.equal([cafe.calls, network.wifiStatusView["Cafe"].text], [["forget"], "Forgetting…"], "forget goes to its network")
    cafe.known = false
    t.check(!network.networkView.wifi.disabled, "a finished forget unlocks the rows")
    publish([])
    t.equal(cursor().slice(0, 2), [false, "dns"], "an emptied list moves a hidden cursor to DNS")
    press(Qt.Key_Down)
    press(Qt.Key_Down)
    t.equal(cursor().slice(0, 3), [true, "saved", 0], "Down goes on from DNS to Saved")
    var wifiOn = NetworkBoundary.Networking.wifiEnabled
    press(Qt.Key_W)
    t.equal(NetworkBoundary.Networking.wifiEnabled, !wifiOn, "w switches the radio")
    savedChecks()
  }

  // Forgetting a saved profile, refused and done, from the keyboard.
  function savedChecks() {
    fixture.configure({
      deleteExit: 1
    }, function () {
      press(Qt.Key_Return)
      t.equal(cursor(), [true, "saved", 0, true], "Enter on Saved only moves to its forget button")
      press(Qt.Key_Return)
      t.equal(network.savedStatusView["u-hotel"].text, "Forgetting…", "a second Enter forgets it")
      t.waitFor(function () {
        var status = network.savedStatusView["u-hotel"]
        return !!status && status.failed
      }, 3000, "a refused forget says so", function () {
        t.waitFor(function () {
          return network.savedStatusView["u-hotel"] === undefined
        }, 6000, "and clears", function () {
          fixture.configure({
            deleteExit: 0
          }, function () {
            network.handleAction("savedForget", {
              index: 0,
              key: "u-hotel"
            })
            t.waitFor(function () {
              return savedKeys().indexOf("u-hotel") < 0 && network.savedStatusView["u-hotel"] === undefined
            }, 5000, "a forgotten profile leaves the list", function () {
              press(Qt.Key_Down)
              publish([home, stranger])
              fixture.configure({
                profiles: []
              }, function () {
                t.waitFor(function () {
                  return savedKeys().length === 0
                }, 8000, "Saved empties", function () {
                  t.equal(cursor(), [false, "wifi", 1, false], "a cursor in an emptied Saved hides on the last network")
                  finish()
                })
              })
            })
          })
        })
      })
    })
  }

  // Closing, reopening and removal.
  function finish() {
    network.handleAction("wifiPrimary", rowArg("Stranger"))
    network.handleAction("passphraseEdited", {
      text: "unsent"
    })
    network.close()
    t.equal([network.promptView.ssid, network.promptView.passphrase], ["", ""], "closing drops an unsent passphrase")
    network.open()
    t.waitFor(function () {
      return radio.scannerEnabled
    }, 2000, "reopening scans again", function () {
      panelLoader.active = false
      t.step(50, function () {
        t.check(!radio.scannerEnabled, "a removed panel releases the scanner")
        t.done()
      })
    })
  }
}
