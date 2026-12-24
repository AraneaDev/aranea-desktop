// Straylight geometry, contrast and readout text. The glass slab's
// readability floor is checked with contrastRatio over composite(); the cut
// slab and slanted tabs draw from cutPolygon() and slantPolygon(). No QML,
// no I/O; tests/js/straylight-logic.test.js runs this under Node.

/**
 * The red, green and blue channels of a #rrggbb colour.
 * @param {string} hex - a #rrggbb colour
 * @returns {Array<number>} the channels, 0..255
 */
function channels(hex) {
  var h = String(hex).replace("#", "")
  return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)]
}

/**
 * The WCAG relative luminance of a colour.
 * @param {string} hex - a #rrggbb colour
 * @returns {number} the luminance, 0..1
 */
function luminance(hex) {
  var c = channels(hex).map(function (v) {
    var s = v / 255
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4)
  })
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
}

/**
 * The WCAG contrast ratio between two colours.
 * @param {string} fg - a #rrggbb colour
 * @param {string} bg - a #rrggbb colour
 * @returns {number} the ratio, 1..21
 */
function contrastRatio(fg, bg) {
  var a = luminance(fg)
  var b = luminance(bg)
  return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05)
}

/**
 * A fill drawn at an opacity over a backdrop, as one opaque colour.
 * @param {string} fill - the #rrggbb fill
 * @param {number} alpha - the fill's opacity, 0..1
 * @param {string} backdrop - the #rrggbb colour behind it
 * @returns {string} the composited #rrggbb colour
 */
function composite(fill, alpha, backdrop) {
  var f = channels(fill)
  var b = channels(backdrop)
  return (
    "#" +
    f
      .map(function (v, i) {
        var n = Math.round(v * alpha + b[i] * (1 - alpha))
        return (n < 16 ? "0" : "") + n.toString(16)
      })
      .join("")
  )
}

/**
 * A rectangle with its top-left and bottom-right corners cut, clockwise
 * from the end of the top-left cut. The cut is at most half the shorter side.
 * @param {number} width - the width
 * @param {number} height - the height
 * @param {number} cut - the length of each cut along an edge
 * @returns {Array<{x: number, y: number}>} six points
 */
function cutPolygon(width, height, cut) {
  var c = Math.max(0, Math.min(cut, Math.min(width, height) / 2))
  return [
    { x: c, y: 0 },
    { x: width, y: 0 },
    { x: width, y: height - c },
    { x: width - c, y: height },
    { x: 0, y: height },
    { x: 0, y: c }
  ]
}

/**
 * A parallelogram leaning right: the top edge starts slant in, the bottom
 * edge ends slant short.
 * @param {number} width - the width
 * @param {number} height - the height
 * @param {number} slant - the horizontal lean
 * @returns {Array<{x: number, y: number}>} four points
 */
function slantPolygon(width, height, slant) {
  return [
    { x: slant, y: 0 },
    { x: width, y: 0 },
    { x: width - slant, y: height },
    { x: 0, y: height }
  ]
}

/** Spokes of a corner web: degrees round from the top edge, and length share. */
var CORNER_SPOKES = [
  { angle: 0, reach: 1 },
  { angle: 23, reach: 0.84 },
  { angle: 45, reach: 0.95 },
  { angle: 67, reach: 0.84 },
  { angle: 90, reach: 1 }
]

/** Where the threads of a corner web cross its spokes, as shares of a spoke. */
var CORNER_THREADS = [0.22, 0.4, 0.6, 0.82]

/** Where the rungs of a divider's web sit, as shares of the web's length. */
var DIVIDER_RUNGS = [0.24, 0.44, 0.67, 0.91]

/**
 * A point on a corner web spun from the top-right corner of a square.
 * @param {number} size - the square's side
 * @param {number} spoke - index into CORNER_SPOKES
 * @param {number} share - how far along the spoke, 0..1
 * @returns {{x: number, y: number}} the point
 */
function cornerPoint(size, spoke, share) {
  var angle = (CORNER_SPOKES[spoke].angle * Math.PI) / 180
  var reach = size * CORNER_SPOKES[spoke].reach * share
  return { x: size - reach * Math.cos(angle), y: reach * Math.sin(angle) }
}

/**
 * The free spokes of a corner web as an SVG path. The first and last lie on
 * the slab's own edges, so they are left out.
 * @param {number} size - the web's side
 * @returns {string} the path
 */
function cornerSpokes(size) {
  var out = []
  for (var i = 1; i < CORNER_SPOKES.length - 1; i++) {
    var end = cornerPoint(size, i, 1)
    out.push("M" + size + " 0L" + end.x.toFixed(2) + " " + end.y.toFixed(2))
  }
  return out.join("")
}

/**
 * One thread of a corner web as an SVG path, sagging to the corner between
 * the spokes.
 * @param {number} size - the web's side
 * @param {number} thread - index into CORNER_THREADS
 * @returns {string} the path
 */
function cornerThread(size, thread) {
  var share = CORNER_THREADS[thread]
  var from = cornerPoint(size, 0, share)
  var out = "M" + from.x.toFixed(2) + " " + from.y.toFixed(2)
  for (var i = 1; i < CORNER_SPOKES.length; i++) {
    var to = cornerPoint(size, i, share)
    var sagX = size + ((from.x + to.x) / 2 - size) * 0.8
    var sagY = ((from.y + to.y) / 2) * 0.8
    out +=
      "Q" + sagX.toFixed(2) + " " + sagY.toFixed(2) + " " + to.x.toFixed(2) + " " + to.y.toFixed(2)
    from = to
  }
  return out
}

/**
 * The rungs of a divider's web, which opens to the right from its hub: short
 * threads across the web, bowed to the hub, as one SVG path.
 * @param {number} length - the web's length
 * @param {number} height - its height at the open end
 * @returns {string} the path
 */
function dividerRungs(length, height) {
  var mid = height / 2
  return DIVIDER_RUNGS.map(function (share) {
    var x = length * share
    var half = (mid - 0.5) * share
    return (
      "M" +
      x.toFixed(2) +
      " " +
      (mid - half).toFixed(2) +
      "Q" +
      (x - half).toFixed(2) +
      " " +
      mid.toFixed(2) +
      " " +
      x.toFixed(2) +
      " " +
      (mid + half).toFixed(2)
    )
  }).join("")
}

/**
 * The short mono text a bar widget shows beside its glyph.
 * @param {string} kind - "volume" or "signal"
 * @param {number} value - volume 0..1.5, or signal percent (-1 for none)
 * @param {boolean} flag - muted, for volume
 * @returns {string} the readout, "" for none
 */
function readout(kind, value, flag) {
  if (kind === "volume") return flag ? "MUTE" : String(Math.round(value * 100))
  if (kind === "signal") return value < 0 ? "" : String(value)
  return ""
}

if (typeof module !== "undefined")
  module.exports = {
    contrastRatio: contrastRatio,
    composite: composite,
    cutPolygon: cutPolygon,
    slantPolygon: slantPolygon,
    readout: readout,
    cornerPoint: cornerPoint,
    cornerSpokes: cornerSpokes,
    cornerThread: cornerThread,
    dividerRungs: dividerRungs,
    CORNER_THREADS: CORNER_THREADS
  }
