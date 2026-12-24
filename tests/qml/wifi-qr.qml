// The Aranea Wi-Fi sharing card, driven with stand-in helpers: the code is
// drawn from the helper's output, the password is read only when asked for
// and forgotten on hiding and closing, copying never shows it, a failure
// shows its reason, and an answer for an earlier opening is dropped.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.wifiqr" as Wifi

ShellRoot {
  id: shell

  // Host hide calls.
  property var hidden: []

  QmlTest {
    id: t
  }

  Wifi.WifiQr {
    id: wifi
    windowEnabled: false
    manifest: ({
        id: "araneadev.wifiqr"
      })
    shell: ({
        hide: function (id) {
          shell.hidden = shell.hidden.concat([id])
        }
      })
    passwordCommand: ["bash", "-c", "[ \"$1\" = wlan0 ] && echo 'silk thread 42'", "fake"]
  }

  Wifi.WifiQrCard {
    id: card
    width: 320
    root: wifi
  }

  // Sends one key press to the card's state.
  function press(key) {
    return wifi.handleKey({
      key: key,
      isAutoRepeat: false
    })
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

  // Makes the code helper run SCRIPT.
  function fake(script) {
    wifi.codeCommand = ["bash", "-c", script, "fake"]
  }

  // Showing, hiding and copying the password.
  function passwordChecks() {
    t.equal(wifi.password, "", "the password is not read by itself")
    t.check(find(card, "cardActionValue").text.indexOf("•") === 0, "it shows as dots")
    press(Qt.Key_Return)
    t.waitFor(function () {
      return wifi.passwordVisible
    }, 15000, "Enter reads the password", function () {
      t.equal(find(card, "cardActionValue").text, "silk thread 42", "and shows it as it is")
      find(card, "action").clicked()
      t.equal(wifi.password, "", "hiding forgets it")
      wifi.copyCommand = ["bash", "-c", "[ \"$(\"$@\")\" = 'silk thread 42' ]", "fake"]
      press(Qt.Key_C)
      t.waitFor(function () {
        return wifi.notice === "Password copied"
      }, 15000, "C copies and says so", function () {
        t.equal(wifi.password, "", "copying does not show it")
        wifi.copyCommand = ["false"]
        press(Qt.Key_C)
        t.waitFor(function () {
          return wifi.noticeFailed
        }, 15000, "a failed copy says so", closeChecks)
      })
    })
  }

  // Closing forgets everything; the next opening is for another network.
  function closeChecks() {
    press(Qt.Key_Return)
    t.waitFor(function () {
      return wifi.passwordVisible
    }, 15000, "the password is on the card again", function () {
      press(Qt.Key_Escape)
      t.equal([wifi.opened, wifi.password, wifi.ssid, wifi.codeSize], [false, "", "", 0], "closing forgets the network and password")
      t.equal(shell.hidden, ["araneadev.wifiqr"], "the host is told once")
      fake("trap '' TERM; sleep 0.5; printf 'meta\\twlan0\\tWPA\\tOld\\n1\\n'")
      wifi.open("{}")
      t.step(200, function () {
        fake("printf 'meta\\twlan1\\tnopass\\tCafe\\n10\\n01\\n'")
        wifi.open("{}")
        t.waitFor(function () {
          return wifi.ready
        }, 15000, "a second opening gets its own code", openChecks)
      })
    })
  }

  // An open network has nothing to show; then a helper that fails.
  function openChecks() {
    t.equal(wifi.ssid, "Cafe", "the earlier answer was dropped")
    t.check(!find(card, "action").visible, "an open network has no password row")
    press(Qt.Key_Return)
    press(Qt.Key_C)
    t.equal([wifi.password, wifi.notice], ["", ""], "Enter and C do nothing there")
    fake("echo 'Enterprise Wi-Fi cannot be shared' >&2; exit 1")
    wifi.open("{}")
    t.waitFor(function () {
      return wifi.error !== ""
    }, 15000, "a failure is reported", function () {
      t.equal(find(card, "message").text, "Enterprise Wi-Fi cannot be shared", "with the helper's reason")
      fake("exit 0")
      wifi.open("{}")
      t.waitFor(function () {
        return wifi.error !== ""
      }, 15000, "no output is a failure too", function () {
        t.done()
      })
    })
  }

  Component.onCompleted: {
    fake("printf 'meta\\t%s\\tWPA\\tExample Home\\n1100\\n0011\\n1111\\n0000\\n' \"$1\"")
    wifi.open('{"iface": "wlan0", "ssid": "Example Home"}')
    t.equal(find(card, "network").text, "Example Home", "the network is named at once")
    t.waitFor(function () {
      return wifi.ready
    }, 15000, "the code arrives", function () {
      t.equal([wifi.iface, wifi.codeSize, wifi.codeRuns.length], ["wlan0", 4, 3], "it is read from the helper")
      t.check(find(card, "code").visible, "and drawn")
      passwordChecks()
    })
  }
}
