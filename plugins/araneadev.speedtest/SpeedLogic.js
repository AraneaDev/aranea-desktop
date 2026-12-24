// Pure parsing, scaling, wording and web geometry for the speed test card.

/**
 * Full-scale values of the dial, smallest first, per test.
 * @type {Record<string, number[]>}
 */
var SCALES = {
  internet: [100, 250, 500, 1000, 2500, 5000, 10000],
  disk: [500, 1000, 2500, 5000, 10000, 15000]
}

/**
 * The two halves of each test, in the order they run.
 * @type {Record<string, string[]>}
 */
var PHASES = {
  internet: ["down", "up"],
  disk: ["read", "write"]
}

/** Spokes of the web, both edges included. */
var SPOKES = 9

/**
 * Reads one line of a speed test helper. The internet helper prints bare
 * figures for the phase it was started for; the disk helper names each line.
 * @param {string} mode - "internet" or "disk"
 * @param {string} phase - the phase now running
 * @param {string} line - one line of output
 * @returns {{name: string}|{phase: string, value: number}|null} what it says, null for noise
 */
function parseLine(mode, phase, line) {
  var text = String(line || "").trim()
  if (mode === "internet") return reading(phase, text)
  var parts = text.split(/\s+/)
  if (parts[0] === "disk" && parts.length > 1) return { name: parts.slice(1).join(" ") }
  return PHASES.disk.indexOf(parts[0]) >= 0 ? reading(parts[0], parts[1]) : null
}

/**
 * A reading, or null when the figure is not a usable number.
 * @param {string} phase - the phase it belongs to
 * @param {string} raw - the figure as printed
 * @returns {{phase: string, value: number}|null} the reading
 */
function reading(phase, raw) {
  var value = parseFloat(raw)
  return isFinite(value) && value >= 0 ? { phase: phase, value: value } : null
}

/**
 * The dial's full-scale value: the smallest that leaves the peak some room.
 * @param {string} mode - "internet" or "disk"
 * @param {number} peak - highest reading so far
 * @returns {number} full scale
 */
function scaleFor(mode, peak) {
  var stops = SCALES[mode]
  for (var i = 0; i < stops.length; i++) if (peak <= stops[i] * 0.92) return stops[i]
  return stops[stops.length - 1]
}

/**
 * How far round the web a reading reaches.
 * @param {number} value - the reading
 * @param {number} scale - full-scale value
 * @returns {number} 0..1
 */
function fraction(value, scale) {
  return scale > 0 ? Math.max(0, Math.min(1, value / scale)) : 0
}

/**
 * A figure for reading: one decimal below ten, thousands separated above.
 * @param {number} value - Mbps or MB/s
 * @returns {string} the figure
 */
function formatRate(value) {
  if (!(value > 0)) return "0"
  if (value < 10) return value.toFixed(1)
  return String(Math.round(value)).replace(/\B(?=(\d{3})+$)/g, ",")
}

/**
 * The connection line from omarchy-network-status, e.g. "Home · Wi-Fi 5GHz".
 * Behind a VPN the helper answers "ethernet" for its tunnel whatever carries
 * it, so that never replaces a connection already known.
 * @param {string} raw - "kind\tname\tsignal\tfrequency"
 * @param {string} known - the line so far, "" for none
 * @returns {string} the line, KNOWN when offline or unknown
 */
function connectionLine(raw, known) {
  var fields = String(raw || "")
    .replace(/[\r\n]+$/, "")
    .split("\t")
  if (fields[0] === "ethernet") return known || "Ethernet"
  if (fields[0] !== "wifi") return known
  var mhz = parseInt(fields[3], 10)
  var band = mhz >= 5925 ? " 6GHz" : mhz >= 5000 ? " 5GHz" : mhz > 0 ? " 2.4GHz" : ""
  return (fields[1] ? fields[1] + " · " : "") + "Wi-Fi" + band
}

/**
 * The disk line, e.g. "SAMSUNG SSD · 626 GB free".
 * @param {string} name - the disk's model, "" before the first run
 * @param {string} rawBytes - free bytes as printed by df
 * @returns {string} the line, "" when neither is known
 */
function diskLine(name, rawBytes) {
  var digits = /(\d+)\s*$/.exec(String(rawBytes || ""))
  var free = digits ? Math.round(Number(digits[1]) / 1073741824) + " GB free" : ""
  return [name, free]
    .filter(function (part) {
      return !!part
    })
    .join(" · ")
}

/**
 * What the action row does now.
 * @param {boolean} running - whether the test is running
 * @param {boolean} measured - whether it has a figure to show
 * @returns {string} "Stop", "Run" or "Run again"
 */
function actionText(running, measured) {
  return running ? "Stop" : measured ? "Run again" : "Run"
}

/**
 * The key hint under the card.
 * @param {string} mode - "internet" or "disk"
 * @param {string} action - the action row's text
 * @returns {string} the hint
 */
function hint(mode, action) {
  return (
    "enter " +
    action.toLowerCase() +
    " · tab " +
    (mode === "disk" ? "internet" : "disk") +
    " · esc close"
  )
}

/**
 * A point on the web: 240 degrees from lower left, over the top, to lower right.
 * @param {number} centre - x and y of the hub
 * @param {number} radius - distance from the hub
 * @param {number} t - 0..1 along the sweep
 * @returns {{x: number, y: number}} the point
 */
function webPoint(centre, radius, t) {
  var angle = ((150 + 240 * t) * Math.PI) / 180
  return { x: centre + radius * Math.cos(angle), y: centre + radius * Math.sin(angle) }
}

/**
 * One thread of the web as an SVG path, sagging between spokes, from the
 * start of the sweep to t.
 * @param {number} centre - x and y of the hub
 * @param {number} radius - the thread's radius at the spokes
 * @param {number} t - 0..1, where the thread ends
 * @returns {string} SVG path data
 */
function webThread(centre, radius, t) {
  var stops = []
  for (var i = 0; i < SPOKES && i / (SPOKES - 1) < t; i++) stops.push(i / (SPOKES - 1))
  stops.push(t)
  var start = webPoint(centre, radius, stops[0])
  var path = "M" + start.x.toFixed(2) + " " + start.y.toFixed(2)
  for (var j = 1; j < stops.length; j++) {
    // The sag grows with the length covered, so a moving end stays smooth.
    var share = (stops[j] - stops[j - 1]) * (SPOKES - 1)
    var sag = webPoint(centre, radius * (1 - 0.1 * share), (stops[j - 1] + stops[j]) / 2)
    var end = webPoint(centre, radius, stops[j])
    path +=
      " Q" +
      sag.x.toFixed(2) +
      " " +
      sag.y.toFixed(2) +
      " " +
      end.x.toFixed(2) +
      " " +
      end.y.toFixed(2)
  }
  return path
}

/**
 * All spokes of the web as one SVG path.
 * @param {number} centre - x and y of the hub
 * @param {number} radius - the outer thread's radius
 * @param {number} hub - radius of the clear middle, where the spokes start
 * @returns {string} SVG path data
 */
function webSpokes(centre, radius, hub) {
  var path = ""
  for (var i = 0; i < SPOKES; i++) {
    var start = webPoint(centre, hub, i / (SPOKES - 1))
    var end = webPoint(centre, radius, i / (SPOKES - 1))
    path +=
      "M" +
      start.x.toFixed(2) +
      " " +
      start.y.toFixed(2) +
      " L" +
      end.x.toFixed(2) +
      " " +
      end.y.toFixed(2) +
      " "
  }
  return path.trim()
}

if (typeof module !== "undefined") {
  module.exports = {
    PHASES: PHASES,
    parseLine: parseLine,
    scaleFor: scaleFor,
    fraction: fraction,
    formatRate: formatRate,
    connectionLine: connectionLine,
    diskLine: diskLine,
    actionText: actionText,
    hint: hint,
    webPoint: webPoint,
    webThread: webThread,
    webSpokes: webSpokes
  }
}
