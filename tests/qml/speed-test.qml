// The Aranea speed test card, driven with stand-in helpers: the internet
// test starts on opening and measures both halves; the disk test waits for
// Run; Tab changes test and stops the other; Enter stops and reruns; a
// failure shows its reason; closing stops the traffic.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.speedtest" as Speed
import "plugins/araneadev.disk-speedtest" as DiskSpeed

ShellRoot {
  id: shell

  // Host hide calls.
  property var hidden: []

  QmlTest {
    id: t
  }

  Speed.SpeedTest {
    id: speed
    windowEnabled: false
    manifest: ({
        id: "araneadev.speedtest"
      })
    shell: ({
        hide: function (id) {
          shell.hidden = shell.hidden.concat([id])
        }
      })
  }

  DiskSpeed.DiskSpeedTest {
    id: diskEntry
    windowEnabled: false
  }

  Speed.SpeedCard {
    id: card
    width: 320
    root: speed
  }

  // Sends one key press to the card's state.
  function press(key, repeat) {
    return speed.handleKey({
      key: key,
      isAutoRepeat: repeat === true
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

  // Makes RUN's helper print SCRIPT's output for each phase.
  function fake(run, script) {
    run.commandFor = function (phase) {
      return ["bash", "-c", script, "fake", phase]
    }
  }

  // A disk run that finishes, then one that fails.
  function diskChecks() {
    fake(speed.disk, "echo 'disk SAMSUNG SSD'; echo 'read 2940'; echo 'write 1610'")
    speed.freeBytes = "672162381824"
    t.check(press(Qt.Key_Tab), "Tab is taken")
    t.equal(speed.mode, "disk", "Tab shows the disk")
    t.check(!speed.disk.running, "the disk test does not start by itself")
    t.equal(speed.action, "Run", "it offers to run")
    t.equal(find(card, "subject").text, "626 GB free", "free space shows before the first run")
    press(Qt.Key_Return)
    t.waitFor(function () {
      return speed.disk.second > 0 && !speed.disk.running
    }, 15000, "the disk run finishes", function () {
      t.equal([speed.disk.first, speed.disk.second], [2940, 1610], "both disk figures are kept")
      t.equal(find(card, "figure").text, "2,940", "the dial settles on the first half")
      t.equal(find(card, "value-1").text, "1,610", "the second half is in the legend")
      t.equal(find(card, "subject").text, "SAMSUNG SSD · 626 GB free", "the disk is named")
      t.equal(find(card, "action").action, "Run again", "it offers another run")
      fake(speed.disk, "echo 'no direct access' >&2; exit 1")
      find(card, "action").clicked()
      t.waitFor(function () {
        return speed.disk.error === "no direct access"
      }, 15000, "a failure shows the helper's reason", function () {
        t.check(!speed.disk.running, "a failed run has ended")
        t.equal(find(card, "subject").text, "no direct access", "the reason is on the card")
        stopChecks()
      })
    })
  }

  // Stopping, restarting while the helper still exits, and closing.
  function stopChecks() {
    fake(speed.internet, "trap 'sleep 0.3; exit 0' TERM; echo 55; sleep 30 & wait")
    find(card, "tab-internet").clicked()
    t.equal(speed.internet.first, 412, "the earlier internet figures are still there")
    press(Qt.Key_Return)
    t.waitFor(function () {
      return speed.internet.first === 55
    }, 15000, "a second run measures", function () {
      press(Qt.Key_Return, true)
      t.check(speed.internet.running, "a held Enter does not stop it")
      press(Qt.Key_Return)
      t.check(!speed.internet.running, "Enter stops it")
      t.equal(speed.internet.first, 55, "the figure so far stays")
      fake(speed.internet, "echo 77; [ \"$1\" = up ] && exit 0; exit 0")
      press(Qt.Key_Return)
      t.check(speed.internet.running && speed.internet.pending, "a run asked for while stopping waits its turn")
      t.waitFor(function () {
        return !speed.internet.running && speed.internet.second === 77
      }, 15000, "and then measures both halves", function () {
        fake(speed.internet, "echo 5; sleep 30")
        press(Qt.Key_Return)
        t.waitFor(function () {
          return speed.internet.first === 5
        }, 15000, "a run is under way", function () {
          press(Qt.Key_Escape)
          t.check(!speed.opened && !speed.internet.running, "Escape closes and stops the traffic")
          t.equal(shell.hidden, ["araneadev.speedtest"], "the host is told once")
          stuckCheck()
        })
      })
    })
  }

  // A helper that never exits, and the disk entry's own start.
  function stuckCheck() {
    fake(speed.internet, "sleep 30")
    speed.internet.watchdogMs = 200
    speed.open("{}")
    t.equal(speed.internet.first, 0, "opening again starts clean")
    t.waitFor(function () {
      return speed.internet.error !== ""
    }, 15000, "a stuck helper ends in an error", function () {
      speed.close()
      diskEntry.open("{}")
      t.equal(diskEntry.mode, "disk", "the disk entry opens on the disk")
      t.check(!diskEntry.disk.running && !diskEntry.internet.running, "and measures nothing until asked")
      diskEntry.close()
      t.done()
    })
  }

  Component.onCompleted: {
    fake(speed.internet, "[ \"$1\" = down ] && echo 412 || echo 87")
    speed.open('{"connection": "Example Home"}')
    t.check(speed.opened && speed.internet.running, "opening starts the internet test")
    t.equal(find(card, "subject").text, "Example Home", "the connection is named")
    t.waitFor(function () {
      return !speed.internet.running
    }, 15000, "the internet run finishes", function () {
      t.equal([speed.internet.first, speed.internet.second], [412, 87], "download, then upload")
      t.equal(find(card, "figure").text, "412", "the dial settles on the download")
      t.equal(find(card, "dial").first, 412 / 500, "the web is lit to scale")
      diskChecks()
    })
  }
}
