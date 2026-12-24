// Pure navigation and text helpers of the app grid (AppGrid.qml).
// tests/js/app-grid-logic.test.js covers them.

/**
 * Moves the cursor by a step and stops at the first and last app.
 * @param {number} count - apps shown
 * @param {number} current - current index
 * @param {number} delta - cells to move, negative towards the start
 * @returns {number} next index
 */
function step(count, current, delta) {
  if (count <= 0) return 0
  return Math.max(0, Math.min(count - 1, current + delta))
}

/**
 * How many columns of a minimum width fit, between one and a limit.
 * @param {number} width - width available
 * @param {number} minimum - narrowest useful cell
 * @param {number} limit - most columns
 * @returns {number} column count
 */
function columnsFor(width, minimum, limit) {
  if (!(width > 0) || !(minimum > 0)) return 1
  return Math.max(1, Math.min(limit, Math.floor(width / minimum)))
}

/**
 * Key hints for the grid's current state.
 * @param {boolean} hasFilter - whether a search is typed
 * @param {boolean} hasTarget - whether Enter has an app to open
 * @returns {string} hint line
 */
function hintText(hasFilter, hasTarget) {
  var parts = hasTarget ? ["ARROWS MOVE", "ENTER OPEN", "DELETE UNINSTALL"] : []
  parts.push(hasFilter ? "ESC CLEAR" : "ESC CLOSE")
  return parts.join("  ·  ")
}

/**
 * Reads the dock's visibility and pinned apps: the visibility on the first
 * line, then one desktop id per line.
 * @param {string} raw - output of omarchy-dock visibility and pinned
 * @returns {{enabled: boolean, pinned: Array<string>}} dock state
 */
function parseDock(raw) {
  var lines = String(raw || "")
    .split("\n")
    .map(function (line) {
      return line.trim()
    })
    .filter(Boolean)
  var visibility = lines.shift() || "off"
  return { enabled: visibility !== "off", pinned: lines }
}

if (typeof module !== "undefined") {
  module.exports = {
    step: step,
    columnsFor: columnsFor,
    hintText: hintText,
    parseDock: parseDock
  }
}
