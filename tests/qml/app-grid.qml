// Behaviour of the app grid (AppGrid.qml) offscreen: it answers Omarchy's
// `omarchy.dock apps` call in place of the dock, passes `refresh` on, filters
// and moves by columns, launches and uninstalls through its owner, and stays
// closed while the session is locked.
import QtQuick
import Quickshell
import qs.Commons as Commons
import "lib"
import "plugins/araneadev.menu" as Menu

ShellRoot {
  id: shell

  // Calls that reached the stand-in dock.
  property var dockCalls: []
  // Apps the grid asked to open or uninstall.
  property var requests: []
  // Shell commands the grid ran.
  property var ran: []

  // An entry the fake library lists.
  function app(id: string, name: string): var {
    return {
      id: id,
      name: name,
      icon: id
    }
  }

  // A key press as the window passes it on.
  function key(code: int, text: string): var {
    return {
      key: code,
      text: text || "",
      modifiers: Qt.NoModifier
    }
  }

  QmlTest {
    id: t
  }

  // Omarchy's dock, registered before the grid as in the real shell.
  Commons.ShellIpc {
    id: dockIpc
    target: "omarchy.dock"
    // Records a refresh.
    function refresh(): void {
      shell.dockCalls = shell.dockCalls.concat(["refresh"])
    }
    // Records a call that should have been the grid's.
    function apps(): void {
      shell.dockCalls = shell.dockCalls.concat(["apps"])
    }
  }

  // Stands in for the shared app library.
  QtObject {
    id: library
    // Apps on this desktop.
    property var entries: [shell.app("blender", "Blender"), shell.app("files", "Files"), shell.app("firefox", "Firefox"), shell.app("foot", "Foot"), shell.app("htop", "Htop")]
    // An app came or went.
    signal appsChanged
    // Apps whose name holds the query.
    function sortedEntries(query) {
      return library.entries.filter(function (entry) {
        return entry.name.toLowerCase().indexOf(String(query).toLowerCase()) >= 0
      }).map(function (entry) {
        return {
          entry: entry
        }
      })
    }
    // Display name.
    function entryName(entry) {
      return entry.name
    }
    // Kind of app.
    function entrySubtext(entry) {
      return entry.id === "firefox" ? "Web Browser" : ""
    }
    // Icon URL.
    function iconSource(icon) {
      return ""
    }
    // Nothing to scan here.
    function refreshIcons() {
    }
  }

  Menu.MenuStyle {
    id: menuStyle
  }

  Menu.AppGrid {
    id: grid
    windowEnabled: false
    appLibrary: library
    style: menuStyle
    columns: 2
    run: function (command) {
      shell.ran = shell.ran.concat([command])
    }
    onLaunchRequested: function (appId, label) {
      shell.requests = shell.requests.concat(["open " + appId + " " + label])
    }
    onRemoveRequested: function (appId, label) {
      shell.requests = shell.requests.concat(["remove " + appId + " " + label])
    }
  }

  // Runs once the grid has taken the call over.
  Timer {
    interval: 200
    running: true
    onTriggered: shell.runChecks()
  }

  // Every check, in order.
  function runChecks(): void {
    var registry = Commons.IpcRegistry
    t.check(registry.call("omarchy.dock", "apps", []).ran, "the apps call is answered")
    t.check(grid.opened, "the apps call opens the grid")
    registry.call("omarchy.dock", "apps", [])
    t.check(!grid.opened, "a second call closes it")
    registry.call("omarchy.dock", "refresh", [])
    t.equal(shell.dockCalls.join(), "refresh", "only refresh reaches the dock")

    // The slice-loading race: the takeover runs before ours has registered.
    var ours = registry.handlerFor("omarchy.dock")
    registry.unregister(ours)
    grid.claimAppsCall()
    t.check(registry.handlerFor("omarchy.dock") === ours, "the takeover wins even before our handler registered")

    grid.open()
    t.equal(grid.apps.length, 5, "every app is listed")
    grid.handleKey(shell.key(Qt.Key_Down))
    t.equal(grid.selectedIndex, 2, "down moves by the columns")
    t.equal(grid.subtitle, "FIREFOX  //  WEB BROWSER", "the header names the selected app")
    grid.handleKey(shell.key(Qt.Key_PageDown))
    t.equal(grid.selectedIndex, 4, "paging stops at the last app")

    grid.handleKey(shell.key(Qt.Key_F, "f"))
    grid.handleKey(shell.key(Qt.Key_O, "o"))
    grid.handleKey(shell.key(Qt.Key_O, "o"))
    t.equal(grid.apps.length, 1, "typing narrows the apps")
    t.equal(grid.selectedIndex, 0, "typing selects the best match")
    grid.handleKey(shell.key(Qt.Key_Escape))
    t.check(grid.opened && grid.filterText === "", "the first Escape clears the search")

    grid.setFilter("nothing")
    grid.handleKey(shell.key(Qt.Key_Return))
    grid.handleKey(shell.key(Qt.Key_Delete))
    t.check(grid.opened && !grid.uninstallEntry && shell.requests.length === 0, "keys do nothing without a match")
    t.equal(grid.hints, "ESC CLEAR", "the hints drop keys without a target")

    grid.setFilter("")
    grid.openMenu(1)
    t.check(grid.menuEntry && grid.selectedIndex === 1, "a right click selects the app and opens its menu")
    grid.handleKey(shell.key(Qt.Key_Escape))
    t.check(grid.opened && !grid.menuEntry, "Escape closes that menu first")

    grid.dock = {
      enabled: true,
      pinned: ["files"]
    }
    grid.togglePinned(library.entries[1])
    grid.togglePinned(library.entries[3])
    t.equal(shell.ran.join("|"), "omarchy-dock unpin 'files'|omarchy-dock pin 'foot'", "pinning goes through omarchy-dock")
    t.equal(grid.dock.pinned.join(), "foot", "the menu shows the new pins at once")

    grid.selectedIndex = 4
    library.entries = library.entries.slice(0, 4)
    library.appsChanged()
    t.equal(grid.selectedIndex, 3, "an app that goes leaves the cursor on one that stays")

    grid.handleKey(shell.key(Qt.Key_Return))
    t.check(!grid.opened, "Enter closes the grid")
    t.equal(shell.requests.join("|"), "open foot Foot", "Enter opens the selected app")

    shell.requests = []
    grid.open()
    grid.handleKey(shell.key(Qt.Key_Delete))
    t.check(grid.uninstallEntry !== null && shell.requests.length === 0, "Delete asks first")
    grid.cancelUninstall()
    t.check(grid.opened && shell.requests.length === 0, "cancel uninstalls nothing")
    grid.handleKey(shell.key(Qt.Key_Delete))
    grid.confirmUninstall()
    t.equal(shell.requests.join("|"), "remove blender Blender", "confirming uninstalls the app")

    grid.open()
    grid.sessionLocked = true
    t.check(!grid.opened, "locking closes the grid")
    grid.toggle()
    t.check(!grid.opened, "it stays closed while locked")
    t.done()
  }
}
