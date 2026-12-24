// Aranea app grid: every app on one card. Takes over the `omarchy.dock apps`
// call (Super+Alt+Space) from the dock; Aranea's dock also reaches it through
// `araneadev.apps`. Holds state and keys; AppGridWindow.qml draws it on-screen.
// Menu.qml owns one and performs its launches and uninstalls.
import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "AppGridLogic.js" as Logic

Item {
  id: root

  // Shared app library (Menu.qml's appLibrary).
  property var appLibrary: null
  // Menu style tokens (MenuStyle.qml).
  required property var style
  // Whether the session is locked; the grid closes and stays closed.
  property bool sessionLocked: false
  // Whether to create the on-screen window; tests switch it off.
  property bool windowEnabled: true
  // Runs a detached shell command; tests replace it with a recorder.
  property var run: function (command) {
    Util.execDetached(command)
  }
  // The window, once created; null offscreen.
  property var view: null

  // Whether the grid is showing.
  property bool opened: false
  // Current search text.
  property string filterText: ""
  // Desktop entries shown, in order.
  property var apps: []
  // Index of the app Enter opens.
  property int selectedIndex: 0
  // Column count, reported by the window.
  property int columns: 7
  // Rows in view, reported by the window for Page Up and Page Down.
  property int visibleRows: 4
  // App whose right-click menu is open, or null.
  property var menuEntry: null
  // App waiting for its uninstall to be confirmed, or null.
  property var uninstallEntry: null
  // Dock state read on each open: whether it is on, and its pinned ids.
  property var dock: ({
      enabled: false,
      pinned: []
    })

  // App under the cursor, or null when nothing matches.
  readonly property var selectedEntry: root.apps[root.selectedIndex] || null
  // Header line: the selected app's name and kind.
  readonly property string subtitle: {
    if (!root.selectedEntry)
      return "SEARCH // OPEN"
    var parts = [root.nameOf(root.selectedEntry), root.appLibrary.entrySubtext(root.selectedEntry)]
    return parts.filter(Boolean).join("  //  ").toUpperCase()
  }
  // Key hints for the footer.
  readonly property string hints: Logic.hintText(root.filterText !== "", root.selectedEntry !== null)

  // The grid is about to open; the menu closes itself.
  signal aboutToOpen
  // Asks the menu to open an app.
  signal launchRequested(string appId, string label)
  // Asks the menu to uninstall an app; already confirmed.
  signal removeRequested(string appId, string label)

  // Display name of a desktop entry.
  function nameOf(entry): string {
    return entry && root.appLibrary ? root.appLibrary.entryName(entry) : ""
  }

  // Icon URL of a desktop entry.
  function iconOf(entry): string {
    return entry && root.appLibrary ? root.appLibrary.iconSource(entry.icon) : ""
  }

  // Opens the grid on its first app with an empty search.
  function open(): void {
    if (root.sessionLocked)
      return
    root.aboutToOpen()
    root.filterText = ""
    root.selectedIndex = 0
    if (root.appLibrary)
      root.appLibrary.refreshIcons()
    root.rebuild()
    dockState.running = true
    root.opened = true
    Qt.callLater(root.focusKeys)
  }

  // Closes the grid with its menu and prompt.
  function close(): void {
    root.opened = false
    root.menuEntry = null
    root.uninstallEntry = null
  }

  // Opens or closes the grid.
  function toggle(): void {
    if (root.opened)
      root.close()
    else
      root.open()
  }

  // Gives keyboard focus to the window's key handler.
  function focusKeys(): void {
    if (root.view)
      root.view.focusKeys()
  }

  // Reads the matching apps again and keeps the cursor inside them.
  function rebuild(): void {
    var rows = root.appLibrary ? root.appLibrary.sortedEntries(root.filterText) : []
    root.apps = rows.map(function (row) {
      return row.entry
    })
    root.selectedIndex = Logic.step(root.apps.length, root.selectedIndex, 0)
    Qt.callLater(root.revealSelected)
  }

  // Scrolls the cursor into view and ignores hover until the mouse moves.
  function revealSelected(): void {
    if (root.view)
      root.view.reveal(root.selectedIndex)
  }

  // Sets the search text and puts the cursor on the best match.
  function setFilter(text: string): void {
    root.menuEntry = null
    root.filterText = text
    root.selectedIndex = 0
    root.rebuild()
  }

  // Moves the cursor by delta cells.
  function select(delta: int): void {
    root.menuEntry = null
    root.selectedIndex = Logic.step(root.apps.length, root.selectedIndex, delta)
    root.revealSelected()
  }

  // Closes the grid and opens an app.
  function launch(entry): void {
    if (!entry)
      return
    root.close()
    root.launchRequested(String(entry.id || ""), root.nameOf(entry))
  }

  // Puts the cursor on an app and opens its right-click menu.
  function openMenu(index: int): void {
    root.selectedIndex = index
    root.menuEntry = root.selectedEntry
  }

  // Whether an app is kept in the dock.
  function isPinned(entry): bool {
    return !!entry && root.dock.pinned.indexOf(String(entry.id || "")) >= 0
  }

  // Keeps an app in the dock, or takes it out.
  function togglePinned(entry): void {
    var id = String((entry && entry.id) || "")
    root.menuEntry = null
    if (!id)
      return
    var pinned = root.isPinned(entry)
    root.run("omarchy-dock " + (pinned ? "unpin " : "pin ") + Util.shellQuote(id))
    root.dock = {
      enabled: root.dock.enabled,
      pinned: pinned ? root.dock.pinned.filter(function (other) {
        return other !== id
      }) : root.dock.pinned.concat([id])
    }
  }

  // Asks before uninstalling an app.
  function requestUninstall(entry): void {
    root.menuEntry = null
    if (!entry)
      return
    if (root.view)
      root.view.resetConfirm()
    root.uninstallEntry = entry
  }

  // Drops the uninstall prompt.
  function cancelUninstall(): void {
    root.uninstallEntry = null
    Qt.callLater(root.focusKeys)
  }

  // Closes the grid and uninstalls the app from the prompt.
  function confirmUninstall(): void {
    var entry = root.uninstallEntry
    root.close()
    if (entry)
      root.removeRequested(String(entry.id || ""), root.nameOf(entry))
  }

  // Handles a key press; true when it was used.
  function handleKey(event): bool {
    if (root.uninstallEntry)
      return root.view ? root.view.confirmHandleKey(event) : false
    if (event.key === Qt.Key_Escape) {
      if (root.menuEntry)
        root.menuEntry = null
      else if (root.filterText)
        root.setFilter("")
      else
        root.close()
    } else if (event.key === Qt.Key_Delete)
      root.requestUninstall(root.selectedEntry)
    else if (Util.editsFilter(event, root.filterText))
      root.setFilter(Util.editedFilter(event, root.filterText))
    else if (Util.readingKey(event) === Qt.Key_Left)
      root.select(-1)
    else if (Util.readingKey(event) === Qt.Key_Right)
      root.select(1)
    else if (event.key === Qt.Key_Up)
      root.select(-root.columns)
    else if (event.key === Qt.Key_Down)
      root.select(root.columns)
    else if (event.key === Qt.Key_PageUp)
      root.select(-root.columns * root.visibleRows)
    else if (event.key === Qt.Key_PageDown)
      root.select(root.columns * root.visibleRows)
    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
      root.launch(root.selectedEntry)
    else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
      root.setFilter(root.filterText + event.text)
    else
      return false
    return true
  }

  // The dock's own handlers for this target, behind ours.
  function dockHandlers(): var {
    return Commons.IpcRegistry.handlers.filter(function (handler) {
      return handler && handler !== appsIpc && handler.target === appsIpc.target
    })
  }

  // Moves our handler in front of the dock's: the first live one answers.
  // Registers ours first, as the shell loads plugins in slices and this can
  // run before the handler has registered itself.
  function claimAppsCall(): void {
    Commons.IpcRegistry.register(appsIpc)
    var others = root.dockHandlers()
    others.forEach(function (handler) {
      Commons.IpcRegistry.unregister(handler)
    })
    others.forEach(function (handler) {
      Commons.IpcRegistry.register(handler)
    })
  }

  onSessionLockedChanged: if (root.sessionLocked)
    root.close()

  Connections {
    target: root.appLibrary
    ignoreUnknownSignals: true
    // An app came or went while the grid is open.
    function onAppsChanged() {
      if (root.opened)
        root.rebuild()
    }
  }

  Process {
    id: dockState
    command: ["bash", "-c", "omarchy-dock visibility && omarchy-dock pinned"]
    stdout: StdioCollector {
      onStreamFinished: root.dock = Logic.parseDock(text)
    }
  }

  Commons.ShellIpc {
    id: appsIpc
    target: "omarchy.dock"

    // Passes the layout commands' refresh on to the dock.
    function refresh(): void {
      root.dockHandlers().forEach(function (handler) {
        handler.refresh()
      })
    }
    // Opens or closes the grid.
    function apps(): void {
      root.toggle()
    }
  }

  // What the grid offers Aranea's dock (araneadev.dock). The host gives its app
  // library to menus only, and plugins no other way to reach each other.
  Commons.ShellIpc {
    target: "araneadev.apps"

    // Opens the grid.
    function open(): void {
      root.open()
    }
    // Closes the grid.
    function close(): void {
      if (root.opened)
        root.close()
    }
    // Opens or closes the grid.
    function toggle(): void {
      root.toggle()
    }
    // Launches an app by desktop id, with Omarchy's launch feedback.
    function launch(appId: string, label: string): void {
      if (root.appLibrary)
        root.appLibrary.launch(appId, label)
    }
    // Icon URL for the first name found in a JSON list of them.
    function icon(names: string): string {
      return root.appLibrary ? root.appLibrary.iconSource(JSON.parse(names)) : ""
    }
  }

  Component.onCompleted: {
    Qt.callLater(root.claimAppsCall)
    if (!root.windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("AppGridWindow.qml"))
    if (component.status === Component.Ready)
      root.view = component.createObject(root, {
        root: root
      })
    else
      console.warn("app grid: window failed to load:", component.errorString())
  }
}
