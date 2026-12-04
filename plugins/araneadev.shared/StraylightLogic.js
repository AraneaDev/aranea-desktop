// Straylight geometry, contrast and readout text. The glass slab's
// readability floor is checked with contrastRatio over composite(); the cut
// slab and slanted tabs draw from cutPolygon() and slantPolygon(). No QML,
// no I/O; tests/js/straylight-logic.test.js runs this under Node.

/**
 * The Straylight fills that set text contrast, shared with Straylight.qml so
 * the floor tests check the values the surfaces draw.
 */
var values = {
  glassOpacity: 0.84,
  solidOpacity: 0.97,
  glassTop: "#141c1e",
  glassBottom: "#050709",
  selectionAlpha: 0.12,
  hoverAlpha: 0.05
}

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
    values: values,
    contrastRatio: contrastRatio,
    composite: composite,
    cutPolygon: cutPolygon,
    slantPolygon: slantPolygon,
    readout: readout
  }
