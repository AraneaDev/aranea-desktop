// Behaviour of the Aranea reminders overlay entry (ReminderFlow.qml) offscreen:
// validates minutes, advances to message, steps back on Backspace, and runs
// omarchy-reminder on submit.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.reminders" as Reminders

ShellRoot {
  id: shell

  // Commands dispatched by the plugin during the test.
  property var ran: []
  // Host hide calls recorded during dismiss.
  property var hidden: []

  QmlTest {
    id: t
  }

  Reminders.ReminderFlow {
    id: flow
    windowEnabled: false
    omarchyPath: "/opt/omarchy"
    manifest: ({
        id: "araneadev.reminders"
      })
    shell: ({
        hide: function (id) {
          shell.hidden = shell.hidden.concat([id])
        }
      })
    run: function (argv) {
      shell.ran = shell.ran.concat([argv])
    }
  }

  Component.onCompleted: {
    flow.open("{}")
    t.check(flow.opened, "open sets opened")
    t.equal(flow.step, "minutes", "starts on minutes step")

    flow.setFilter("abc")
    flow.submit()
    t.equal(flow.step, "minutes", "invalid minutes stay on step 1")
    t.equal(shell.ran.length, 1, "invalid minutes sends notification")
    t.check(String(shell.ran[0][0]).indexOf("omarchy-notification-send") >= 0, "notification command")

    flow.setFilter("15")
    flow.submit()
    t.equal(flow.step, "message", "valid minutes advance to message step")
    t.equal(flow.minutes, "15", "minutes saved")
    t.equal(flow.filterText, "", "message input cleared")

    flow.handleKey({
      key: Qt.Key_Backspace,
      text: ""
    })
    t.equal(flow.step, "minutes", "empty backspace returns to minutes step")
    t.equal(flow.filterText, "15", "minutes restored for editing")

    flow.submit()
    flow.setFilter("Check tea")
    flow.submit()
    t.check(!flow.opened, "submit closes overlay")
    t.equal(shell.hidden.length, 1, "dismiss notifies shell host")
    t.equal(shell.ran.length, 2, "reminder command dispatched")
    t.equal(shell.ran[1][0], "/opt/omarchy/bin/omarchy-reminder", "reminder script path")
    t.equal(shell.ran[1][1], "15", "minutes arg")
    t.equal(shell.ran[1][2], "Check tea", "message arg")

    t.done()
  }
}
