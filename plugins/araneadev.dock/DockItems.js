// The dock's apps: which it shows, in what order, which window a click brings
// forward and how a slot is marked. From Omarchy's DockModel.js; the click modes
// and marks are Aranea's. DockLogic.js holds the settings.
// No QML, no I/O; tests/js/dock-items.test.js runs this under Node.

/**
 * @typedef {object} DockWindow
 * @property {string} [key] - desktop id of the entry that claims it, or its app id
 * @property {boolean} [hasEntry] - whether a visible desktop entry claims it
 * @property {number} [workspaceId] - the workspace it is on
 * @property {boolean} [minimized] - whether it waits in the dock
 * @property {boolean} [activated] - whether it has the focus
 */

/**
 * @typedef {object} DockItem
 * @property {string} key - desktop id, or the app id of an unclaimed window
 * @property {boolean} [pinned] - whether it is kept in the dock
 * @property {Array<DockWindow>} [windows] - its windows
 */

/** Where minimizing moves a window. */
var MINIMIZED_WORKSPACE = "special:minimized"

/** Launchers that stand for whichever app is the default of its category. */
var STAND_INS = [
  { id: "omarchy-terminal", category: "TerminalEmulator" },
  { id: "omarchy-browser", category: "WebBrowser" }
]

/**
 * A desktop id without its .desktop suffix.
 * @param {*} value - the id as written
 * @returns {string} the id
 */
function normalizeId(value) {
  var id = String(value || "").trim()
  if (id.slice(-8) === ".desktop") id = id.slice(0, -8)
  return id
}

/**
 * The pinned desktop ids in dock order: the user's, or the defaults when the
 * user never saved any.
 * @param {*} dockConfig - the user's dock settings
 * @param {*} defaultsConfig - Omarchy's default dock settings
 * @returns {Array<string>} ids, each once
 */
function pinnedIds(dockConfig, defaultsConfig) {
  var source =
    dockConfig && Array.isArray(dockConfig.pinned)
      ? dockConfig.pinned
      : defaultsConfig && Array.isArray(defaultsConfig.pinned)
        ? defaultsConfig.pinned
        : []
  var ids = []
  for (var i = 0; i < source.length; i++) {
    var id = normalizeId(source[i])
    if (id && ids.indexOf(id) === -1) ids.push(id)
  }
  return ids
}

/**
 * Whether a window belongs in the dock: app windows on regular workspaces.
 * Helpers without a visible desktop entry and anything parked on a special
 * workspace, such as the scratchpad, stay out. A minimized window always
 * belongs, entry or not, since the dock is the only way back to it.
 * @param {DockWindow} window - the window
 * @returns {boolean} true when it is shown
 */
function isDockWindow(window) {
  if (!window || !window.key) return false
  if (window.minimized === true) return true
  return window.hasEntry === true && window.workspaceId >= 1
}

/**
 * Whether a workspace is the special one minimized windows wait on.
 * @param {*} name - the workspace's name
 * @returns {boolean} true for special:minimized
 */
function isMinimizedWorkspace(name) {
  return String(name || "") === MINIMIZED_WORKSPACE
}

/**
 * The desktop entry that claims a terminal app's window. Such a window carries
 * the app id its launcher gave the terminal, which no entry names as its
 * class: the entry that passes that id claims it, and so does a terminal entry
 * for the command Omarchy's TUI launcher named it after (org.omarchy.nvim for
 * nvim).
 * @param {*} appId - the window's app id
 * @param {Array<{id: string, execString?: string, command?: Array<string>, runInTerminal?: boolean}>} entries - the terminal entries
 * @returns {string} the entry's id, or empty
 */
function claimingEntryId(appId, entries) {
  var id = String(appId || "")
  if (!id) return ""
  var list = entries || []
  var flag = "--app-id=" + id
  for (var i = 0; i < list.length; i++) {
    var words = String(list[i].execString || "").split(/\s+/)
    if (words.indexOf(flag) >= 0) return list[i].id
  }
  if (id.indexOf("org.omarchy.") !== 0) return ""
  var command = id.slice("org.omarchy.".length)
  for (var j = 0; j < list.length; j++) {
    var program = String((list[j].command || [])[0] || "")
    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command)
      return list[j].id
  }
  return ""
}

/**
 * The desktop entry that claims a web app's window. The window is named after
 * the address it opened at and its launcher names only the start page, so the
 * entry whose own window is on the same host claims it.
 * @param {*} appId - the window's app id
 * @param {Array<{id: string, startupClass?: string}>} entries - the web app entries
 * @returns {string} the entry's id, or empty
 */
function webAppEntryId(appId, entries) {
  var id = String(appId || "")
  var end = id.indexOf("__")
  if (id.indexOf("chrome-") !== 0 || end <= "chrome-".length) return ""
  var host = id.slice(0, end + 2)
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    if (String(list[i].startupClass || "").indexOf(host) === 0) return list[i].id
  }
  return ""
}

/**
 * Icon names to try for a slot, in order: the entry's icon, else the window's
 * app id, and for unclaimed Omarchy windows the suffix and Omarchy's own icon.
 * @param {*} entryIcon - the icon the entry names
 * @param {*} key - the slot's key
 * @returns {Array<string>} the names
 */
function iconCandidates(entryIcon, key) {
  var icon = String(entryIcon || "").trim()
  if (icon) return [icon]
  var id = String(key || "").trim()
  if (!id) return []
  var names = [id]
  if (id.indexOf("org.omarchy.") === 0) {
    var suffix = id.slice("org.omarchy.".length)
    if (suffix && suffix !== "omarchy") names.push(suffix)
    names.push("omarchy")
  } else if (id.toLowerCase() === "omarchy" && id !== "omarchy") {
    names.push("omarchy")
  }
  return names
}

/**
 * The key a window is filed under. The launcher's Terminal and Browser open the
 * default app, whose windows carry that app's own id: a pinned Terminal or
 * Browser claims the windows of any app in its category, unless that app is
 * pinned itself.
 * @param {string} key - the id of the entry that claims the window
 * @param {Array<string>} categories - that entry's categories
 * @param {Array<string>} pinned - the pinned ids
 * @returns {string} the key
 */
function standInKey(key, categories, pinned) {
  var pins = pinned || []
  if (pins.indexOf(key) >= 0) return key
  for (var i = 0; i < STAND_INS.length; i++) {
    var standIn = STAND_INS[i]
    if (
      key !== standIn.id &&
      pins.indexOf(standIn.id) >= 0 &&
      (categories || []).indexOf(standIn.category) >= 0
    )
      return standIn.id
  }
  return key
}

/**
 * The dock's items: pinned apps first, in pin order, whether or not they run,
 * then the other running apps in the order their first window appeared.
 * @param {Array<string>} pinned - the pinned ids
 * @param {Array<DockWindow>} windows - every window
 * @returns {Array<DockItem>} the items
 */
function buildItems(pinned, windows) {
  /** @type {Array<DockItem>} */
  var items = []
  /** @type {{[key: string]: DockItem}} */
  var byKey = {}

  /**
   * The item for a key, added when it is new.
   * @param {string} key - the item's key
   * @param {boolean} isPinned - whether a new item is pinned
   * @returns {DockItem} the item
   */
  function itemFor(key, isPinned) {
    if (!byKey[key]) {
      byKey[key] = { key: key, pinned: isPinned, windows: [] }
      items.push(byKey[key])
    }
    return byKey[key]
  }

  for (var i = 0; i < (pinned || []).length; i++) {
    if (pinned[i]) itemFor(pinned[i], true)
  }

  for (var j = 0; j < (windows || []).length; j++) {
    var window = windows[j]
    if (isDockWindow(window)) itemFor(window.key, false).windows.push(window)
  }

  return items
}

/**
 * The items in the order the dock keeps for the session: an app keeps its slot
 * while it stays, and one the order does not know goes at the end.
 * @param {Array<DockItem>} items - the items
 * @param {Array<string>} order - keys in session order
 * @returns {Array<DockItem>} the items, ordered
 */
function orderItems(items, order) {
  /** @type {{[key: string]: DockItem}} */
  var byKey = {}
  for (var i = 0; i < (items || []).length; i++) byKey[items[i].key] = items[i]
  var result = []
  /** @type {{[key: string]: boolean}} */
  var placed = {}
  for (var j = 0; j < (order || []).length; j++) {
    var key = order[j]
    if (byKey[key] && !placed[key]) {
      result.push(byKey[key])
      placed[key] = true
    }
  }
  for (var k = 0; k < (items || []).length; k++) {
    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

/**
 * Whether the session order still shows the pins in the order they are saved
 * in. Pins set outside the dock, such as a reset, can disagree with it.
 * @param {Array<string>} order - keys in session order
 * @param {Array<string>} pins - the saved pins
 * @returns {boolean} true when they agree
 */
function orderKeepsPins(order, pins) {
  var items = (pins || []).map(function (key) {
    return { key: key }
  })
  var shown = orderItems(items, order)
  for (var i = 0; i < shown.length; i++) {
    if (shown[i].key !== pins[i]) return false
  }
  return true
}

/**
 * The order with a key moved to an index, counted once it has left its slot.
 * @param {Array<string>} order - the keys
 * @param {string} key - the key to move
 * @param {number} index - where it goes
 * @returns {Array<string>} the new order
 */
function orderWithKeyAt(order, key, index) {
  var keys = (order || []).filter(function (other) {
    return other !== key
  })
  keys.splice(Math.max(0, Math.min(keys.length, index)), 0, key)
  return keys
}

/**
 * The pins to save for the dock's order: the pinned apps in that order, then
 * pins the dock does not show, because their app is not installed.
 * @param {Array<string>} order - the keys shown, in order
 * @param {{[key: string]: boolean}} pinned - the pinned ids as keys
 * @param {Array<string>} allPinned - every pin as saved
 * @returns {Array<string>} the pins
 */
function pinsInOrder(order, pinned, allPinned) {
  var result = (order || []).filter(function (key) {
    return pinned[key] === true
  })
  for (var i = 0; i < (allPinned || []).length; i++) {
    if (result.indexOf(allPinned[i]) === -1 && (order || []).indexOf(allPinned[i]) === -1)
      result.push(allPinned[i])
  }
  return result
}

/**
 * The window a click on an app brings forward: those on the workspace in front
 * of the user first, then minimized ones, then the rest. Clicking again while
 * one of them is focused moves on to the next.
 * @param {Array<DockWindow>} windows - the app's windows
 * @param {number} workspaceId - the workspace in front
 * @returns {number} an index, or -1 for none
 */
function pickWindow(windows, workspaceId) {
  var list = windows || []
  if (list.length === 0) return -1

  /**
   * How soon a window is picked, lowest first.
   * @param {DockWindow} window - the window
   * @returns {number} its rank
   */
  function rank(window) {
    if (window.minimized) return 1
    return window.workspaceId === workspaceId ? 0 : 2
  }

  var order = list.map(function (window, index) {
    return index
  })
  order.sort(function (a, b) {
    return rank(list[a]) - rank(list[b]) || a - b
  })

  for (var i = 0; i < order.length; i++) {
    if (list[order[i]].activated) return order[(i + 1) % order.length]
  }
  return order[0]
}

/**
 * The window a click brings forward under the app's X-Omarchy-Dock-Click mode,
 * or -1 to launch it: "new" launches, "workspace" brings back only a window of
 * this workspace, and either way a minimized window comes back first. Any other
 * mode picks among all the windows.
 * @param {string} mode - the app's mode
 * @param {Array<DockWindow>} windows - the app's windows
 * @param {number} workspaceId - the workspace in front
 * @returns {number} an index, or -1
 */
function pickClickWindow(mode, windows, workspaceId) {
  var list = windows || []
  if (mode !== "new" && mode !== "workspace") return pickWindow(list, workspaceId)

  var candidates = []
  for (var i = 0; i < list.length; i++) {
    if (list[i].minimized || (mode === "workspace" && list[i].workspaceId === workspaceId))
      candidates.push(i)
  }
  var picked = pickWindow(
    candidates.map(function (index) {
      return list[index]
    }),
    workspaceId
  )
  return picked < 0 ? -1 : candidates[picked]
}

/**
 * The click modes in the output of Omarchy's desktop-entries.sh.
 * @param {string} text - its lines, dock-click<TAB>mode<TAB>id among them
 * @returns {{[id: string]: string}} desktop id to mode
 */
function clickModes(text) {
  /** @type {{[id: string]: string}} */
  var modes = {}
  String(text || "")
    .split("\n")
    .forEach(function (line) {
      var fields = line.split("\t")
      if (fields[0] === "dock-click" && fields.length === 3)
        modes[normalizeId(fields[2])] = fields[1]
    })
  return modes
}

/**
 * The mark under an app's icon.
 * @param {DockItem | null} item - the app
 * @param {boolean} launching - whether it is starting
 * @returns {string} launching, active, running, minimized or none
 */
function markFor(item, launching) {
  if (launching) return "launching"
  var windows = (item && item.windows) || []
  if (windows.length === 0) return "none"
  var open = windows.filter(function (window) {
    return !window.minimized
  })
  if (open.length === 0) return "minimized"
  return open.some(function (window) {
    return !!window.activated
  })
    ? "active"
    : "running"
}

/**
 * The command that launches an app the way Omarchy's app library does: a
 * terminal app through its TUI launcher, which names the window after the
 * command, and any other through its desktop entry.
 * @param {{id: string, runInTerminal?: boolean, command?: Array<string>}} entry - the app
 * @returns {Array<string>} the command's words
 */
function launchWords(entry) {
  /** @type {Array<string>} */
  var command = Array.prototype.slice.call(entry.command || [])
  var words = command.filter(function (word) {
    return !/^%[a-zA-Z]$/.test(word)
  })
  if (entry.runInTerminal && words.length > 0) return ["omarchy-launch-tui"].concat(words)
  return ["uwsm-app", "--", "gtk-launch", "--", entry.id + ".desktop"]
}

if (typeof module !== "undefined") {
  module.exports = {
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    webAppEntryId: webAppEntryId,
    iconCandidates: iconCandidates,
    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
    orderKeepsPins: orderKeepsPins,
    orderWithKeyAt: orderWithKeyAt,
    pinsInOrder: pinsInOrder,
    pickWindow: pickWindow,
    pickClickWindow: pickClickWindow,
    clickModes: clickModes,
    markFor: markFor,
    launchWords: launchWords
  }
}
