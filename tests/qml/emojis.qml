// Behaviour of the Aranea emoji picker entry (Emojis.qml) offscreen:
// filters by keyword, navigates across rows, clears filter before closing,
// and dispatches omarchy-menu-emoji-insert on activation.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.emojis" as EmojisPlugin

ShellRoot {
  id: shell

  // Commands dispatched by the plugin during the test.
  property var ran: []
  // Host hide calls recorded during dismiss.
  property var hidden: []

  QmlTest {
    id: t
  }

  EmojisPlugin.Emojis {
    id: picker
    windowEnabled: false
    loadCatalogFromDisk: false
    columns: 2
    omarchyPath: "/opt/omarchy"
    manifest: ({
        id: "araneadev.emojis"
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
    picker.loadEmojis(JSON.stringify([
      {
        e: "🕷️",
        k: "spider web"
      },
      {
        e: "🕸️",
        k: "cobweb spider"
      },
      {
        e: "🔥",
        k: "fire flame"
      },
      {
        e: "⚡",
        k: "zap lightning"
      }
    ]))
    picker.open("{}")
    t.check(picker.opened, "picker opened")
    t.equal(picker.filteredEmojis.length, 4, "all emojis shown initially")

    picker.selectRow(1)
    t.equal(picker.selectedIndex, 2, "down moves by columns")

    picker.setFilter("spider")
    t.equal(picker.filteredEmojis.length, 2, "filter narrows grid")
    t.equal(picker.selectedIndex, 0, "filter resets selection")

    picker.handleKey({
      key: Qt.Key_Escape,
      text: ""
    })
    t.equal(picker.filterText, "", "first Escape clears filter")
    t.check(picker.opened, "clearing filter keeps picker open")

    picker.select(1)
    picker.activateIndex(picker.selectedIndex)
    t.check(!picker.opened, "activation closes picker")
    t.equal(shell.hidden.length, 1, "dismiss notifies shell host")
    t.equal(shell.ran.length, 1, "insert command dispatched")
    t.equal(shell.ran[0][0], "/opt/omarchy/bin/omarchy-menu-emoji-insert", "insert script")
    t.equal(shell.ran[0][1], "🕸️", "inserted selected emoji")

    t.done()
  }
}
