// The dock's apps: which it shows, in which order, with which icon, and the
// pins behind them. DockItems.js holds the rules.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import "../araneadev.shared" as Aranea
import "DockItems.js" as Items

Item {
  id: apps

  // The saved settings (DockConfig.qml).
  required property var config
  // Asks the app grid, which has the host's app library, for an icon or a launch;
  // both do without it while the grid is not loaded.
  required property var askGrid
  // Runs a detached shell command.
  required property var run
  // Every desktop entry; tests put stand-ins here.
  property var entries: DesktopEntries.applications.values
  // Finds a desktop entry by id; tests replace it.
  property var byId: function (id) {
    return DesktopEntries.byId(id)
  }
  // Guesses the desktop entry of a window's app id; tests replace it.
  property var guess: function (appId) {
    return DesktopEntries.heuristicLookup(appId)
  }
  // Every window, as Hyprland lists them; tests put stand-ins here.
  property var toplevels: Hyprland.toplevels.values

  // The slots changed.
  signal itemsSynced

  // The order for the session, as desktop ids, set when the user moves an app.
  // An app it does not know yet goes at the end, and pins are saved in it.
  property var order: []
  // Pins just saved, shown before the settings come back, or null.
  property var pendingPins: null
  // The pinned ids in effect.
  readonly property var pins: apps.pendingPins || apps.config.pins
  // How a click on each running app answers, by desktop id.
  property var clickModes: ({})

  // Pins saved from outside the dock in another order, such as a reset to the
  // defaults, take over from the session's order.
  Connections {
    target: apps.config
    // The settings were read again.
    function onSettingsChanged() {
      if (!apps.pendingPins && !Items.orderKeepsPins(apps.order, apps.config.pins))
        apps.order = []
      apps.pendingPins = null
    }
  }

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
  readonly property var terminalEntries: apps.entries.filter(function (entry) {
    return entry.runInTerminal || String(entry.execString || "").indexOf("--app-id=") >= 0
  }).map(function (entry) {
    return {
      id: entry.id,
      execString: entry.execString,
      command: entry.command,
      runInTerminal: entry.runInTerminal
    }
  })

  // Entries that name a web app's window, which can claim its other windows.
  readonly property var webAppEntries: apps.entries.filter(function (entry) {
    return String(entry.startupClass || "").indexOf("chrome-") === 0
  }).map(function (entry) {
    return {
      id: entry.id,
      startupClass: entry.startupClass
    }
  })

  // The desktop entry with an id, or null.
  function entryById(id: string): var {
    return id ? apps.byId(id) : null
  }

  // The desktop entry that claims a window's app id, or null.
  function entryForAppId(appId: string): var {
    return apps.guess(appId) || apps.entryById(Items.claimingEntryId(appId, apps.terminalEntries) || Items.webAppEntryId(appId, apps.webAppEntries))
  }

  // One window as the rules read it, or null for one the dock never shows.
  function windowFor(source, pinned): var {
    var toplevel = source.wayland
    if (!toplevel || !toplevel.appId)
      return null
    var workspace = source.workspace
    var minimized = !!workspace && Items.isMinimizedWorkspace(workspace.name)
    // A dialog belongs to its parent's window and has no place of its own,
    // unless it is minimized: the dock is then the only way back to it.
    if (toplevel.parent && !minimized)
      return null
    var entry = apps.entryForAppId(toplevel.appId)
    return {
      key: entry ? Items.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
      hasEntry: !!entry && !entry.noDisplay,
      workspaceId: workspace ? workspace.id : -1,
      minimized: minimized,
      address: source.address,
      toplevel: toplevel
    }
  }

  // The slots after the apps button. A pinned app that is not installed has
  // nothing to launch, so it is left out until it is.
  readonly property var items: {
    // Read so an app that is installed or removed is noticed.
    var installed = apps.entries.length
    var pinned = apps.pins.filter(function (id) {
      return installed >= 0 && !!apps.entryById(id)
    })
    var windows = []
    for (let i = 0; i < apps.toplevels.length; i++) {
      let window = apps.windowFor(apps.toplevels[i], pinned)
      if (window)
        windows.push(window)
    }
    return Items.orderItems(Items.buildItems(pinned, windows), apps.order)
  }

  // The items by key.
  readonly property var itemsByKey: {
    var byKey = {}
    apps.items.forEach(function (item) {
      byKey[item.key] = item
    })
    return byKey
  }

  // The item with a key, or null.
  function itemFor(key: string): var {
    return apps.itemsByKey[key] || null
  }

  // Slots follow this model rather than the items, so one survives a window
  // opening or closing instead of being rebuilt under the pointer, and a
  // reorder moves slots rather than replacing them.
  readonly property alias model: itemModel

  ListModel {
    id: itemModel
  }

  onItemsChanged: apps.syncModel()
  Component.onCompleted: {
    apps.syncModel()
    clickModeScan.running = true
  }

  // The keys shown, in order.
  function shownKeys(): var {
    return apps.items.map(function (item) {
      return item.key
    })
  }

  // Moves, adds and removes slots until they match the items.
  function syncModel(): void {
    var keys = apps.shownKeys()
    for (let i = 0; i < keys.length; i++) {
      if (i < itemModel.count && itemModel.get(i).key === keys[i])
        continue
      let found = -1
      for (let j = i + 1; j < itemModel.count && found < 0; j++)
        if (itemModel.get(j).key === keys[i])
          found = j
      if (found >= 0)
        itemModel.move(found, i, 1)
      else
        itemModel.insert(i, {
          key: keys[i]
        })
    }
    if (itemModel.count > keys.length)
      itemModel.remove(keys.length, itemModel.count - keys.length)
    apps.itemsSynced()
  }

  // The desktop entry of an item, or null for an unclaimed window.
  function entryFor(item): var {
    return item ? apps.entryById(item.key) : null
  }

  // Icon URL of an item.
  function iconFor(item): string {
    var entry = apps.entryFor(item)
    var candidates = Items.iconCandidates(entry ? entry.icon : "", item ? item.key : "")
    var found = apps.askGrid("icon", [JSON.stringify(candidates)])
    if (found.output)
      return found.output
    for (let i = 0; i < candidates.length; i++) {
      let themed = candidates[i].charAt(0) === "/" ? Util.fileUrl(candidates[i]) : Quickshell.iconPath(candidates[i], true)
      if (themed)
        return themed
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  // Launches an item's app, as Omarchy's app library does.
  function launch(item): void {
    var entry = apps.entryFor(item)
    if (!entry)
      return
    if (!apps.askGrid("launch", [entry.id, entry.name]).ran)
      apps.run(Items.launchWords(entry).map(function (word) {
        return Util.shellQuote(word)
      }).join(" "))
  }

  // Moves an app to a slot, pinning it there; the pins are saved in the new
  // order. The index counts the slots once the app has left its own.
  function placeAt(key: string, index: int): void {
    if (!key)
      return
    apps.order = Items.orderWithKeyAt(apps.shownKeys(), key, index)
    var pinned = {}
    apps.pins.concat([key]).forEach(function (id) {
      pinned[id] = true
    })
    apps.savePins(Items.pinsInOrder(apps.order, pinned, apps.pins))
  }

  // Shows new pins at once and saves them. Pins that did not change are not
  // saved, as nothing would come back to end the wait for them.
  function savePins(next): void {
    if (next.join("\n") === apps.pins.join("\n"))
      return
    apps.pendingPins = next
    apps.run("omarchy-dock pinned " + next.map(function (id) {
      return Util.shellQuote(id)
    }).join(" "))
  }

  // Moves the app in one slot to another.
  function moveItem(fromIndex: int, toIndex: int): void {
    if (fromIndex !== toIndex)
      apps.placeAt(apps.shownKeys()[fromIndex], toIndex)
  }

  // Keeping an app puts it at the end; taking one out leaves it in its slot
  // while it still runs.
  function setPinned(key: string, pinned: bool): void {
    if (!key)
      return
    if (pinned) {
      apps.placeAt(key, apps.shownKeys().length)
      return
    }
    apps.pendingPins = apps.pins.filter(function (id) {
      return id !== key
    })
    apps.run("omarchy-dock unpin " + Util.shellQuote(key))
  }

  // Desktop entries may name a click mode, which Quickshell does not parse;
  // Omarchy's own scan of them does.
  Process {
    id: clickModeScan
    command: ["bash", Aranea.RuntimePaths.omarchyPath + "/shell/services/desktop-entries.sh"]
    stdout: StdioCollector {
      onStreamFinished: apps.clickModes = Items.clickModes(text)
    }
  }

  // A package install touches many entries; one scan follows them all.
  Timer {
    id: clickModeDelay
    interval: 750
    onTriggered: clickModeScan.running = true
  }

  Connections {
    target: DesktopEntries.applications
    // An app was installed, changed or removed.
    function onValuesChanged() {
      clickModeDelay.restart()
    }
  }
}
