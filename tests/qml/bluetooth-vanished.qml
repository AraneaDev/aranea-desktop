// A Bluetooth device that disappears by itself never hands its keyboard
// selection to a neighbour: Enter and Forget act on the device that was
// selected or on nothing, and the next key only shows the selection again.
// The controller is real; the device list and the actions are stand-ins.
import QtQuick
import Quickshell
import "fixtures/bluetooth-host" as Host
import "lib"
import "plugins/araneadev.bluetooth" as Bluetooth

ShellRoot {
  QmlTest {
    id: t
  }

  // Requested actions, as "intent address", in order.
  property var requests: []

  // A paired device fixture, connected when CONNECTED.
  function dev(address, name, connected) {
    return {
      address: address,
      name: name,
      deviceName: name,
      paired: true,
      bonded: true,
      trusted: true,
      connected: !!connected
    }
  }

  // Three paired devices; the names sort in this order.
  readonly property var three: [dev("AA:1", "Buds"), dev("AA:2", "Keyboard"), dev("AA:3", "Mouse")]

  Bluetooth.Panel {
    id: panel
    embedded: true
    function requestDeviceAction(device, intent) {
      requests = requests.concat([intent + " " + device.address])
    }
  }

  // Shows the keyboard selection on row INDEX of SECTION.
  function select(section, index) {
    requests = []
    panel.focusSection = section
    panel.selectedIndex = index
    panel.updateFocusedAddress()
    panel.actionFocused = false
    panel.cursorActive = true
    panel.keyboardCursor = true
  }

  // Runs STEPS one after another, each once the list change has settled.
  function run(steps) {
    if (steps.length === 0) {
      t.done()
      return
    }
    t.step(60, function () {
      steps[0]()
      run(steps.slice(1))
    })
  }

  Component.onCompleted: run([function () {
      Host.Bluetooth.devices.values = three
    }, function () {
      t.equal(panel.knownDevices.length, 3, "the stand-in devices are listed")
      select("known", 1)
      panel.activateKeyboard()
      t.equal(requests, ["connect AA:2"], "Enter acts on the selected device")

      // Gone in the same moment as the key: the list has not settled yet.
      select("known", 1)
      Host.Bluetooth.devices.values = [three[0], three[2]]
      panel.activateKeyboard()
      t.equal(requests, [], "Enter as the device disappears does nothing")
    }, function () {
      Host.Bluetooth.devices.values = three
    }, function () {
      select("known", 1)
      Host.Bluetooth.devices.values = [three[0], three[2]]
    }, function () {
      panel.activateKeyboard()
      t.equal(requests, [], "Enter after the device disappeared does nothing")
      t.check(panel.cursorActive, "that key shows the selection again")
      panel.activateKeyboard()
      t.equal(requests, ["connect AA:3"], "the next Enter acts on the row now shown")
      Host.Bluetooth.devices.values = three
    }, function () {
      select("known", 2)
      Host.Bluetooth.devices.values = [three[0], three[1]]
    }, function () {
      panel.deleteKeyboard()
      t.equal(requests, [], "Forget after the last device disappeared does nothing")
      Host.Bluetooth.devices.values = three
    }, function () {
      // The connected section empties: its device is gone.
      Host.Bluetooth.devices.values = [dev("AA:9", "Speaker", true)].concat(three)
    }, function () {
      select("connected", 0)
      Host.Bluetooth.devices.values = three
    }, function () {
      panel.activateKeyboard()
      t.equal(requests, [], "Enter after its section emptied does nothing")
      // The connected section appears around the selected device.
      select("known", 1)
      Host.Bluetooth.devices.values = [three[0], dev("AA:2", "Keyboard", true), three[2]]
    }, function () {
      t.check(panel.focusSection === "connected" && panel.cursorActive, "the selection follows a device that connects")
      Host.Bluetooth.devices.values = three
    }, function () {
      t.check(panel.focusSection === "known" && panel.selectedIndex === 1 && panel.cursorActive, "and back again when it disconnects")
    }])
}
