// Fingerprint setup: reading the helper's lines, wording and web geometry.
// The helper (omarchy-setup-security-fingerprint-enroll) runs as root and its
// lines cross a pipe, so every value is checked before it is used.

// The order fingers are registered in: the index fingers, then outward.
var FINGERS = [
  "right-index-finger",
  "left-index-finger",
  "right-thumb",
  "left-thumb",
  "right-middle-finger",
  "left-middle-finger",
  "right-ring-finger",
  "left-ring-finger",
  "right-little-finger",
  "left-little-finger"
]
var STEPS = ["packages", "sensor", "enroll", "verify", "secure"]
var HINTS = ["short", "center", "lift", "fast", "again", "nomatch"]
// Failures the status line explains.
var PLAIN_FAILURES = [
  "no-reader",
  "duplicate",
  "full",
  "disconnected",
  "enroll",
  "no-match",
  "denied"
]
// Events that carry no value.
var BARE_EVENTS = ["enrolled", "matched", "done", "ready"]
var MAX_STAGES = 100
// Spokes of the web around the print.
var SPOKES = 12

// The print as five ridges on a 24-unit grid, core first, with their lengths:
// the centre lines of the Material Design fingerprint icon (Apache 2.0), as
// Omarchy draws them.
var RIDGES = [
  {
    length: 8.82,
    path: "M11.94 14.66C11.94 16.25 12.75 17.7 14.1 18.63C14.9 19.17 15.85 19.44 16.92 19.44C17.2 19.44 17.6 19.4 18.05 19.33"
  },
  {
    length: 23.25,
    path: "M9.75 21.29C8.9 20.4 8.45 19.9 7.83 18.8C7.2 17.65 6.84 16.2 6.84 14.66C6.84 11.96 9.15 9.77 12 9.77C14.85 9.77 17.16 11.96 17.16 14.66"
  },
  {
    length: 52.72,
    path: "M14.91 21.5C13.4 21.08 12.4 20.5 11.4 19.5C10.1 18.2 9.39 16.5 9.39 14.66C9.39 13.3 10.55 12.22 11.97 12.22C13.39 12.22 14.55 13.3 14.55 14.66C14.55 16 15.7 17.1 17.13 17.1C18.56 17.1 19.71 16 19.71 14.66C19.71 10.6 16.25 7.33 12 7.33C8.95 7.33 6.2 9.03 4.94 11.65C4.5 12.55 4.3 13.55 4.3 14.66C4.3 15.5 4.4 16.8 5 18.4"
  },
  {
    length: 19.81,
    path: "M3.5 9.22C4.45 7.9 5.65 6.85 7.07 6.1C10.1 4.55 14 4.55 17 6.1C18.4 6.85 19.6 7.9 20.5 9.22"
  },
  { length: 12.11, path: "M6.2 3.97C7.9 3 9.9 2.5 12.01 2.5C14.1 2.5 15.9 2.95 17.81 3.97" }
]

/**
 * One line of the helper's output.
 * @param {string} line - e.g. "stage 3"
 * @returns {?{kind: string, value: (string|number)}} the event, null for a line without use
 */
function parseEvent(line) {
  var parts = String(line || "")
    .trim()
    .split(" ")
  var kind = parts[0]
  var bare = BARE_EVENTS.indexOf(kind) !== -1
  if (parts.length !== (bare ? 1 : 2)) return null
  if (bare) return { kind: kind, value: "" }
  var value = parts[1]
  switch (kind) {
    case "step":
      return STEPS.indexOf(value) !== -1 ? { kind: kind, value: value } : null
    case "finger":
      return FINGERS.indexOf(value) !== -1 ? { kind: kind, value: value } : null
    case "scan":
      return { kind: kind, value: value === "press" || value === "swipe" ? value : "" }
    case "retry":
      return { kind: kind, value: HINTS.indexOf(value) !== -1 ? value : "again" }
    case "fail":
      return /^[a-z][a-z-]*$/.test(value) ? { kind: kind, value: value } : null
    case "stages":
    case "stage": {
      var count = /^[0-9]+$/.test(value) ? parseInt(value, 10) : 0
      return count > 0 && count <= MAX_STAGES ? { kind: kind, value: count } : null
    }
  }
  return null
}

/**
 * How a failure is shown.
 * @param {string} code - the helper's failure code
 * @returns {string} "line" (the status line explains it), "terminal" (a reader
 *   its platform keeps off: the terminal setup asks first) or "log"
 */
function failureKind(code) {
  if (PLAIN_FAILURES.indexOf(code) !== -1) return "line"
  return code === "platform" ? "terminal" : "log"
}

/**
 * The share of the print to light.
 * @param {string} phase - the current step
 * @param {number} stage - accepted touches
 * @param {number} stages - touches wanted, 0 while unknown
 * @returns {number} 0..1
 */
function progress(phase, stage, stages) {
  if (phase === "verify" || phase === "secure" || phase === "done") return 1
  if (phase !== "enroll") return 0
  // Until the reader says how many touches it wants, close in on full.
  if (stages <= 0) return 1 - Math.pow(0.85, stage)
  return Math.min(0.96, stage / stages)
}

/**
 * The next finger to register.
 * @param {Array<string>} enrolled - fingers the reader holds
 * @returns {string} the finger, "" once the reader holds all ten
 */
function suggestFinger(enrolled) {
  for (var i = 0; i < FINGERS.length; i++)
    if (enrolled.indexOf(FINGERS[i]) === -1) return FINGERS[i]
  return ""
}

/**
 * The translation key of the status line.
 * @param {{phase: string, hint: string, failure: string, scanType: string, stage: number}} state - the run
 * @returns {string} the key, "" for no line
 */
function statusKey(state) {
  var retry = {
    short: "retryShort",
    center: "retryCenter",
    lift: "retryLift",
    fast: "retryFast",
    nomatch: "retryNoMatch",
    again: "retryAgain"
  }[state.hint]
  var swipe = state.scanType === "swipe"
  switch (state.phase) {
    case "full":
      return "fingerprint.allEnrolled"
    case "setup":
      return "fingerprint.preparing"
    case "enroll":
      return (
        "fingerprint." + (retry || (swipe ? "swipe" : "touch") + (state.stage > 0 ? "Again" : ""))
      )
    case "verify":
      return "fingerprint." + (retry || (swipe ? "verifySwipe" : "verifyTouch"))
    case "secure":
      return "fingerprint.secure"
    case "done":
      return "fingerprint.done"
    case "failed":
      return (
        "fingerprint." +
        ({
          "no-reader": "failNoReader",
          duplicate: "failDuplicate",
          full: "failFull",
          disconnected: "failDisconnected",
          enroll: "failEnroll",
          "no-match": "failNoMatch",
          denied: "failDenied"
        }[state.failure] || "failStopped")
      )
  }
  return ""
}

/**
 * The readout under the status: which finger, and how many touches are in.
 * @param {string} finger - e.g. "right-index-finger"
 * @param {string} phase - the current step
 * @param {number} stage - accepted touches
 * @param {number} stages - touches wanted, 0 while unknown
 * @returns {string} e.g. "right index finger · 3 / 8"
 */
function readout(finger, phase, stage, stages) {
  var name = String(finger || "").replace(/-/g, " ")
  if (!name || phase !== "enroll" || stages <= 0) return name
  return name + " · " + Math.min(stage, stages) + " / " + stages
}

/**
 * The key hint under the card.
 * @param {string} phase - the current step
 * @returns {string} the hint
 */
function hint(phase) {
  if (phase === "failed") return "enter try again · esc close"
  return phase === "full" || phase === "done" ? "esc close" : "esc cancel"
}

/**
 * How much of one ridge is lit when the print fills from its core outward.
 * @param {number} index - which ridge
 * @param {number} filled - 0..1 of the whole print
 * @returns {number} lit length in grid units
 */
function litLength(index, filled) {
  var total = 0
  var before = 0
  RIDGES.forEach(function (ridge, i) {
    if (i < index) before += ridge.length
    total += ridge.length
  })
  return Math.max(0, Math.min(RIDGES[index].length, filled * total - before))
}

/**
 * A point on the round web, from the top, clockwise.
 * @param {number} centre - x and y of the hub
 * @param {number} radius - distance from the hub
 * @param {number} t - 0..1 of the way round
 * @returns {{x: number, y: number}} the point
 */
function webPoint(centre, radius, t) {
  var angle = (t - 0.25) * 2 * Math.PI
  return { x: centre + radius * Math.cos(angle), y: centre + radius * Math.sin(angle) }
}

/**
 * One coordinate pair as SVG path text.
 * @param {{x: number, y: number}} point - the point
 * @returns {string} "x y"
 */
function pair(point) {
  return point.x.toFixed(2) + " " + point.y.toFixed(2)
}

/**
 * One thread of the web, sagging between spokes, from the top to t.
 * @param {number} centre - x and y of the hub
 * @param {number} radius - the thread's radius at the spokes
 * @param {number} t - 0..1, where the thread ends
 * @returns {string} SVG path data
 */
function webThread(centre, radius, t) {
  var path = "M" + pair(webPoint(centre, radius, 0))
  for (var i = 0; i < SPOKES && i / SPOKES < t; i++) {
    var from = i / SPOKES
    var to = Math.min(t, (i + 1) / SPOKES)
    // The sag grows with the length covered, so a moving end stays smooth.
    var sag = webPoint(centre, radius * (1 - 0.07 * (to - from) * SPOKES), (from + to) / 2)
    path += " Q" + pair(sag) + " " + pair(webPoint(centre, radius, to))
  }
  return path
}

/**
 * All spokes of the web.
 * @param {number} centre - x and y of the hub
 * @param {number} inner - radius where the spokes start
 * @param {number} outer - radius where they end
 * @returns {string} SVG path data
 */
function webSpokes(centre, inner, outer) {
  var path = []
  for (var i = 0; i < SPOKES; i++)
    path.push(
      "M" +
        pair(webPoint(centre, inner, i / SPOKES)) +
        " L" +
        pair(webPoint(centre, outer, i / SPOKES))
    )
  return path.join(" ")
}

if (typeof module !== "undefined") {
  module.exports = {
    FINGERS: FINGERS,
    RIDGES: RIDGES,
    parseEvent: parseEvent,
    failureKind: failureKind,
    progress: progress,
    suggestFinger: suggestFinger,
    statusKey: statusKey,
    readout: readout,
    hint: hint,
    litLength: litLength,
    webPoint: webPoint,
    webThread: webThread,
    webSpokes: webSpokes
  }
}
