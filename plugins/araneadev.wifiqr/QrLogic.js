// Pure parsing and wording for the Wi-Fi sharing card.

/**
 * Parses omarchy-network-qr --meta: a "meta\t<iface>\t<security>\t<ssid>"
 * line, then a square of 0 and 1. A damaged square comes back empty rather
 * than as a code that cannot scan.
 * @param {string} raw - the helper's output
 * @returns {{iface: string, secured: boolean, ssid: string, size: number, runs: Array<{x: number, y: number, length: number}>}} the network and its code
 */
function parseOutput(raw) {
  var lines = String(raw || "")
    .split(/\r?\n/)
    .filter(function (line) {
      return line !== ""
    })
  /** @type {{iface: string, secured: boolean, ssid: string, size: number, runs: Array<{x: number, y: number, length: number}>}} */
  var parsed = { iface: "", secured: false, ssid: "", size: 0, runs: [] }
  if (lines.length > 0 && lines[0].indexOf("meta\t") === 0) {
    var fields = lines.shift().split("\t")
    parsed.iface = safeIface(fields[1])
    parsed.secured = !!fields[2] && fields[2] !== "nopass"
    parsed.ssid = fields.slice(3).join("\t")
  }
  var square =
    lines.length > 0 &&
    lines.every(function (line) {
      return line.length === lines.length && /^[01]+$/.test(line)
    })
  if (square) {
    parsed.size = lines.length
    parsed.runs = darkRuns(lines)
  }
  return parsed
}

/**
 * Joins neighbouring dark modules in each row, so a code is drawn from few
 * rectangles without seams.
 * @param {Array<string>} rows - rows of 0 and 1
 * @returns {Array<{x: number, y: number, length: number}>} dark runs, in modules
 */
function darkRuns(rows) {
  /** @type {Array<{x: number, y: number, length: number}>} */
  var runs = []
  rows.forEach(function (row, y) {
    var pattern = /1+/g
    var match
    while ((match = pattern.exec(row)) !== null)
      runs.push({ x: match.index, y: y, length: match[0].length })
  })
  return runs
}

/**
 * An interface name safe to hand to a command, else "".
 * @param {string} value - the name
 * @returns {string} the name or ""
 */
function safeIface(value) {
  var name = String(value || "").trim()
  return /^[A-Za-z0-9][A-Za-z0-9_.:-]*$/.test(name) ? name : ""
}

/**
 * Module size that fills the space in whole screen pixels, so edges stay sharp.
 * @param {number} space - side to fill, in logical pixels
 * @param {number} size - modules per side
 * @param {number} ratio - screen pixels per logical pixel
 * @returns {number} module size in logical pixels, 0 without a code
 */
function moduleSize(space, size, ratio) {
  if (!(size > 0)) return 0
  var scale = ratio > 0 ? ratio : 1
  return Math.max(1, Math.floor((space * scale) / size)) / scale
}

/**
 * The key hint under the card.
 * @param {boolean} secured - whether there is a password to show
 * @param {boolean} visible - whether it is shown
 * @returns {string} the hint
 */
function hint(secured, visible) {
  return secured ? "enter " + (visible ? "hide" : "show") + " · c copy · esc close" : "esc close"
}

if (typeof module !== "undefined") {
  module.exports = {
    parseOutput: parseOutput,
    darkRuns: darkRuns,
    safeIface: safeIface,
    moduleSize: moduleSize,
    hint: hint
  }
}
