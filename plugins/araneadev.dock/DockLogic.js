// The dock's settings and geometry: where it sits, when it is out, which edge a
// drag points at. From Omarchy's DockModel.js. DockItems.js holds the apps.
// No QML, no I/O; tests/js/dock-logic.test.js runs this under Node.

/** Edges the dock can sit on. */
var POSITIONS = ["top", "bottom", "left", "right"]

/** When the dock can be out. */
var VISIBILITIES = ["always", "first-app", "hidden", "off"]

/**
 * The screen edge the dock sits on.
 * @param {*} value - the saved position
 * @returns {string} top, bottom, left or right; bottom for anything else
 */
function normalizePosition(value) {
  var position = String(value || "")
    .trim()
    .toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

/**
 * Whether a dock at a position runs down a side of the screen.
 * @param {*} position - the position
 * @returns {boolean} true for left and right
 */
function isVertical(position) {
  var normalized = normalizePosition(position)
  return normalized === "left" || normalized === "right"
}

/**
 * When the dock is out. A config from before this setting said autohide
 * instead, which hid the dock always.
 * @param {*} value - the saved visibility
 * @param {*} autohide - the old setting
 * @returns {string} always, first-app, hidden or off
 */
function normalizeVisibility(value, autohide) {
  var visibility = String(value || "")
    .trim()
    .toLowerCase()
  if (VISIBILITIES.indexOf(visibility) >= 0) return visibility
  return autohide === true ? "hidden" : "first-app"
}

/**
 * The dock's background setting; a config from before it said backdrop.
 * @param {*} dockConfig - the dock settings
 * @returns {string} auto, glassy or none
 */
function normalizeBackground(dockConfig) {
  var config = dockConfig || {}
  if (config.background) return String(config.background)
  if (config.backdrop === false) return "none"
  return config.backdrop === true ? "glassy" : "auto"
}

/**
 * A shell.json text as Omarchy's shell accepts it: an object of version 1.
 * @param {string} text - the file's contents
 * @returns {*} the settings, or null
 */
function readConfig(text) {
  try {
    var parsed = JSON.parse(text)
    return parsed && !Array.isArray(parsed) && parsed.version === 1 ? parsed : null
  } catch (error) {
    return null
  }
}

/**
 * The dock settings in effect. The user's file replaces the defaults whole, as
 * in Omarchy's shell, so a file it cannot read means the defaults.
 * @param {string} userText - the user's shell.json
 * @param {string} defaultsText - Omarchy's shell.json
 * @returns {{dock: *, defaults: *}} the dock settings and the default ones
 */
function dockSettings(userText, defaultsText) {
  var defaults = readConfig(defaultsText) || {}
  var user = readConfig(userText) || defaults
  return { dock: user.dock || {}, defaults: defaults.dock || {} }
}

/**
 * The screen edge a point is closest to, for the dock dragged by its apps
 * button. The bar's edge is left out: the dock would sit on top of the bar.
 * @param {number} x - the point's x on the screen
 * @param {number} y - the point's y on the screen
 * @param {number} width - the screen's width
 * @param {number} height - the screen's height
 * @param {string} excluded - the bar's edge, or empty
 * @returns {string} the edge
 */
function nearestEdge(x, y, width, height, excluded) {
  /** @type {{[edge: string]: number}} */
  var distances = { left: x, right: width - x, top: y, bottom: height - y }
  var best = ""
  for (var i = 0; i < POSITIONS.length; i++) {
    var edge = POSITIONS[i]
    if (edge === excluded) continue
    if (!best || distances[edge] < distances[best]) best = edge
  }
  return best
}

/**
 * Where a dragged icon lands: its slot moved by however many slots the pointer
 * has travelled, kept within the dock.
 * @param {number} fromIndex - its slot
 * @param {number} offset - how far the pointer went
 * @param {number} slotSize - the length of a slot
 * @param {number} count - how many slots there are
 * @returns {number} the slot it lands in
 */
function dropIndex(fromIndex, offset, slotSize, count) {
  if (count <= 0 || !(slotSize > 0)) return fromIndex
  var target = fromIndex + Math.round(offset / slotSize)
  return Math.max(0, Math.min(count - 1, target))
}

/**
 * The shelf's lit edge: the one that faces the desktop.
 * @param {string} position - where the dock sits
 * @returns {string} the opposite edge
 */
function litSide(position) {
  if (position === "top") return "bottom"
  if (position === "left") return "right"
  return position === "right" ? "left" : "top"
}

/**
 * The space other surfaces, such as the bar, keep on a monitor.
 * @param {*} monitor - Hyprland's monitor, or null
 * @returns {{left: number, top: number, right: number, bottom: number}} pixels
 */
function reservedSpace(monitor) {
  var ipc = monitor && monitor.lastIpcObject
  var sides = (ipc && ipc.reserved) || []
  return { left: sides[0] || 0, top: sides[1] || 0, right: sides[2] || 0, bottom: sides[3] || 0 }
}

if (typeof module !== "undefined") {
  module.exports = {
    normalizePosition: normalizePosition,
    isVertical: isVertical,
    normalizeVisibility: normalizeVisibility,
    normalizeBackground: normalizeBackground,
    dockSettings: dockSettings,
    nearestEdge: nearestEdge,
    dropIndex: dropIndex,
    litSide: litSide,
    reservedSpace: reservedSpace
  }
}
