// The Aranea fingerprint setup, driven through its demo runs with a
// stand-in helper: a run lights the print, signs off and
// closes; a failed one offers another try; Esc stops a run.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.fingerprint" as Print

ShellRoot {
  id: shell

  // Host hide calls.
  property var hidden: []

  QmlTest {
    id: t
  }

  Print.Fingerprint {
    id: setup
    windowEnabled: false
    manifest: ({
        id: "araneadev.fingerprint"
      })
    shell: ({
        hide: function (id) {
          shell.hidden = shell.hidden.concat([id])
        }
      })
  }

  Print.PrintCard {
    id: card
    width: 320
    root: setup
  }

  // Sends one key press to the panel's state.
  function press(key) {
    return setup.handleKey({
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

  // A plain failure stays on the card with a way back.
  function failureChecks() {
    setup.open('{"demo": true}')
    setup.enrollment.fail("duplicate")
    t.check(setup.opened && find(card, "web").failed, "a failure turns the web urgent")
    t.check(find(card, "retry").visible, "and offers another try")
    t.check(press(Qt.Key_Return), "Enter is taken")
    // The run that was stopped may still be winding down.
    t.waitFor(function () {
      return setup.enrollment.phase === "setup"
    }, 10000, "Enter starts over", function () {
      var hides = shell.hidden.length
      t.check(press(Qt.Key_Escape) && !setup.opened && !setup.enrollment.busy, "Esc stops the run and closes")
      t.equal(shell.hidden.slice(hides), ["araneadev.fingerprint"], "the host is told once")
      t.done()
    })
  }

  Component.onCompleted: {
    setup.enrollment.helper = Qt.resolvedUrl("fixtures/fingerprint-enroll").toString().replace("file://", "")
    t.check(!setup.opened, "nothing shows before it is asked for")
    setup.open('{"demo": true}')
    t.waitFor(function () {
      return setup.enrollment.phase === "enroll" && setup.enrollment.stage >= 2
    }, 20000, "touches come in", function () {
      t.check(setup.opened, "the card shows during a run")
      t.check(find(card, "web").progress > 0 && find(card, "web").progress < 1, "the print is partly lit")
      t.check(find(card, "readout").text.indexOf(" / 12") > 0, "the touches are counted")
      t.check(!find(card, "retry").visible, "no retry while it runs")
      t.waitFor(function () {
        return shell.hidden.length === 1
      }, 40000, "a registered finger closes the card", function () {
        t.check(!setup.opened, "and leaves it closed")
        failureChecks()
      })
    })
  }
}
