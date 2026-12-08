// Pure emoji catalog parsing, search filtering, and grid navigation.

/**
 * Parses a JSON array of emoji objects ({e, k}), returning [] on error.
 * @param {string} raw - raw JSON text
 * @returns {Array<{e: string, k?: string}>} valid emoji entries
 */
function parseEmojis(raw) {
  try {
    var data = JSON.parse(String(raw || ""))
    if (!Array.isArray(data)) return []
    return data.filter(function (item) {
      return Boolean(item && typeof item.e === "string" && item.e.length > 0)
    })
  } catch (e) {
    return []
  }
}

/**
 * Normalizes a user search string into lowercase trimmed text.
 * @param {string} query - raw filter input
 * @returns {string} normalized query
 */
function normalizedQuery(query) {
  return String(query || "")
    .trim()
    .toLowerCase()
}

/**
 * Filters emojis by whitespace-separated keyword tokens, capped at limit.
 * @param {Array<{e: string, k?: string}>} emojis - full catalog
 * @param {string} query - search text
 * @param {number} limit - maximum matches to return
 * @returns {Array<{e: string, k?: string}>} matching emoji entries
 */
function filterEmojis(emojis, query, limit) {
  var values = Array.isArray(emojis) ? emojis : []
  var needle = normalizedQuery(query)
  var terms = needle ? needle.split(/\s+/).filter(Boolean) : []
  var max = limit === undefined || limit === null ? 1000 : Number(limit)
  if (isNaN(max)) max = 1000
  max = Math.max(0, max)
  if (max === 0) return []

  var out = []
  for (var i = 0; i < values.length; i++) {
    var item = values[i]
    if (!item || !item.e) continue
    var haystack = String(item.k || "").toLowerCase()
    var matched = true
    for (var t = 0; t < terms.length; t++) {
      if (haystack.indexOf(terms[t]) === -1) {
        matched = false
        break
      }
    }
    if (matched) {
      out.push(item)
      if (out.length >= max) break
    }
  }
  return out
}

/**
 * Steps linearly across a grid with wrap-around.
 * @param {number} count - total visible items
 * @param {number} current - current index
 * @param {boolean} active - whether the keyboard cursor is active
 * @param {number} delta - positive or negative step
 * @returns {number} next selected index
 */
function stepLinear(count, current, active, delta) {
  if (count <= 0) return 0
  if (!active) return delta < 0 ? count - 1 : 0
  return (((current + delta) % count) + count) % count
}

/**
 * Steps vertically by row or page inside a fixed-column grid, clamped to bounds.
 * @param {number} count - total visible items
 * @param {number} current - current index
 * @param {boolean} active - whether the keyboard cursor is active
 * @param {number} columns - columns per row
 * @param {number} rowDelta - rows to move (negative for up, positive for down)
 * @returns {number} clamped target index
 */
function stepRows(count, current, active, columns, rowDelta) {
  if (count <= 0) return 0
  if (!active) return rowDelta < 0 ? count - 1 : 0
  var cols = Math.max(1, Number(columns) || 1)
  var next = current + rowDelta * cols
  if (next < 0) return 0
  if (next >= count) return count - 1
  return next
}

/**
 * Builds the keyboard hint footer for the emoji picker.
 * @param {boolean} hasFilter - whether a search query is active
 * @returns {string} Straylight key hint line
 */
function hintText(hasFilter) {
  return "ARROWS MOVE  ·  ENTER INSERT  ·  " + (hasFilter ? "ESC CLEAR" : "ESC CLOSE")
}

if (typeof module !== "undefined") {
  module.exports = {
    parseEmojis: parseEmojis,
    normalizedQuery: normalizedQuery,
    filterEmojis: filterEmojis,
    stepLinear: stepLinear,
    stepRows: stepRows,
    hintText: hintText
  }
}
