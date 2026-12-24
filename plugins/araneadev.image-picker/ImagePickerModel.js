// Pure catalog parsing, filtering, windowing, and pointer-scrub math for the
// Aranea image picker overlay.

/**
 * Extracts the file stem (basename without final extension) from a file path.
 * @param {string} path - absolute or relative image path
 * @returns {string} file stem
 */
function nameForPath(path) {
  return String(path || "")
    .split("/")
    .pop()
    .replace(/\.[^/.]+$/, "")
}

/**
 * Reads the wallpaper names out of wallpapers/manifest.toml.
 * @param {string} text - manifest contents
 * @returns {{[key: string]: string}} label by theme-relative path, aliases included
 */
function parseWallpaperNames(text) {
  /** @type {{[key: string]: string}} */
  var names = {}
  String(text || "")
    .split("[[wallpapers]]")
    .slice(1)
    .forEach(function (entry) {
      var label = /^label = "(.*)"$/m.exec(entry)
      if (!label) return
      var paths = /^(?:path|alias) = "(.*)"$/gm
      for (var match = paths.exec(entry); match; match = paths.exec(entry))
        names[match[1]] = label[1]
    })
  return names
}

/**
 * Names an image: its wallpaper name when names has it, else its title-cased file stem.
 * @param {string} path - absolute or relative image path
 * @param {{[key: string]: string}} [names] - labels from parseWallpaperNames
 * @returns {string} display label
 */
function labelForPath(path, names) {
  var themed = /\/theme\/(backgrounds\/.*)$/.exec(String(path || ""))
  if (names && themed && names[themed[1]]) return names[themed[1]]
  return nameForPath(path)
    .replace(/[-_]+/g, " ")
    .replace(/\b\w/g, function (match) {
      return match.toUpperCase()
    })
}

/**
 * Parses newline-delimited theme directory names, skipping blank lines.
 * @param {string} text - raw listing output
 * @returns {Array<string>} trimmed theme names
 */
function parseThemeNames(text) {
  var names = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var name = lines[i].trim()
    if (name) names.push(name)
  }
  return names
}

/**
 * Returns true only for user-installed extra themes that do not shadow a stock theme.
 * @param {string} name - theme directory slug
 * @param {Array<string>} extraNames - user themes directory entries
 * @param {Array<string>} stockNames - stock themes directory entries
 * @returns {boolean} whether the theme may be deleted from the picker
 */
function canDeleteTheme(name, extraNames, stockNames) {
  if (!name || !Array.isArray(extraNames) || extraNames.indexOf(name) === -1) return false
  return !Array.isArray(stockNames) || stockNames.indexOf(name) === -1
}

/**
 * Picks the replacement path after deleting the currently selected image.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {number} selectedIndex - index being removed
 * @param {string} filterText - active filter query
 * @returns {string} previous matching path, or next matching path, or ""
 */
function replacementSelectionPath(images, selectedIndex, filterText) {
  var values = Array.isArray(images) ? images : []
  if (selectedIndex < 0 || selectedIndex >= values.length) return ""
  for (var i = selectedIndex - 1; i >= 0; i--) {
    if (itemMatches(values, i, filterText)) return values[i].filePath
  }
  for (var j = selectedIndex + 1; j < values.length; j++) {
    if (itemMatches(values, j, filterText)) return values[j].filePath
  }
  return ""
}

/**
 * Parses tab-separated image rows (filePath[\tthumbnailPath]), deduping by basename.
 * @param {string} rows - newline-separated rows
 * @returns {Array<{filePath: string, fileName: string, thumbnailPath: string}>} normalized entries
 */
function loadRows(rows) {
  var images = []
  /** @type {{[key: string]: boolean}} */
  var seen = {}
  var paths = String(rows || "").split("\n")

  for (var i = 0; i < paths.length; i++) {
    var row = paths[i]
    if (!row) continue

    var columns = row.split("\t")
    var path = columns[0]
    if (!path) continue

    var fileName = path.split("/").pop()
    if (seen[fileName]) continue
    seen[fileName] = true

    images.push({
      filePath: path,
      fileName: fileName,
      thumbnailPath: columns[1] || path
    })
  }

  return images
}

/**
 * Checks whether the image at index matches filterText against its stem or label.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {number} index - candidate index
 * @param {string} filterText - query string
 * @returns {boolean} true when matching
 */
function itemMatches(images, index, filterText) {
  if (!Array.isArray(images) || index < 0 || index >= images.length) return false
  var needle = String(filterText || "").toLowerCase()
  if (!needle) return true

  var path = String(images[index].filePath || "")
  return (
    nameForPath(path).toLowerCase().indexOf(needle) !== -1 ||
    labelForPath(path).toLowerCase().indexOf(needle) !== -1
  )
}

/**
 * Returns the first matching index in images, or -1 when none match.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {string} filterText - query string
 * @returns {number} index or -1
 */
function firstMatchingIndex(images, filterText) {
  var values = Array.isArray(images) ? images : []
  for (var i = 0; i < values.length; i++) {
    if (itemMatches(values, i, filterText)) return i
  }
  return -1
}

/**
 * Counts how many matching items precede index under filterText.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {number} index - target index
 * @param {string} filterText - query string
 * @returns {number} zero-based filtered position
 */
function filteredPosition(images, index, filterText) {
  if (!filterText) return index
  var position = 0
  for (var i = 0; i < index; i++) {
    if (itemMatches(images, i, filterText)) position++
  }
  return position
}

/**
 * Returns the filtered position of selectedIndex, or 0 if it does not match.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {number} selectedIndex - current selection index
 * @param {string} filterText - query string
 * @returns {number} zero-based filtered position
 */
function selectedFilteredPosition(images, selectedIndex, filterText) {
  if (!filterText) return selectedIndex
  return itemMatches(images, selectedIndex, filterText)
    ? filteredPosition(images, selectedIndex, filterText)
    : 0
}

/**
 * Finds the index of selectedImage in images, defaulting to 0 when absent.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {string} selectedImage - file path to locate
 * @returns {number} matching index or 0
 */
function indexForSelectedImage(images, selectedImage) {
  var values = Array.isArray(images) ? images : []
  for (var i = 0; i < values.length; i++) {
    if (values[i].filePath === selectedImage) return i
  }
  return 0
}

/**
 * Keeps selectedIndex if it matches filterText, else picks the first match.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {number} selectedIndex - current index
 * @param {string} filterText - query string
 * @returns {number} next selected index or -1
 */
function nextSelectedIndexForFilter(images, selectedIndex, filterText) {
  if (itemMatches(images, selectedIndex, filterText)) return selectedIndex
  return firstMatchingIndex(images, filterText)
}

/**
 * Collects all indices in images matching filterText.
 * @param {Array<{filePath: string}>} images - loaded image entries
 * @param {string} filterText - query string
 * @returns {Array<number>} matching indices
 */
function matchingIndices(images, filterText) {
  var indices = []
  var values = Array.isArray(images) ? images : []
  for (var i = 0; i < values.length; i++) {
    if (itemMatches(values, i, filterText)) indices.push(i)
  }
  return indices
}

/**
 * Computes the visible carousel slice window around selectedIndex.
 * @param {Array<number>} indices - matching image indices
 * @param {number} selectedIndex - active image index
 * @param {number} radius - number of neighbors per side
 * @returns {Array<{imageIndex: number, relativeIndex: number}>} visible descriptors
 */
function visibleWindow(indices, selectedIndex, radius) {
  var position = indices.indexOf(selectedIndex)
  if (position < 0) position = 0
  var items = []
  for (
    var i = Math.max(0, position - radius);
    i < Math.min(indices.length, position + radius + 1);
    i++
  ) {
    items.push({ imageIndex: indices[i], relativeIndex: i - position })
  }
  return items
}

var SCRUB_EDGE_MARGIN = 40
var SCRUB_MIN_PITCH = 32
var SCRUB_MAX_PITCH = 96
var SCRUB_HYSTERESIS = 6

/**
 * Creates a horizontal pointer-scrub anchor centered on the active item.
 * @param {number} count - number of matching items
 * @param {number} selectedPos - filtered position of current selection
 * @param {number} currX - pointer reading-order X
 * @param {number} panelWidth - available scrub band width
 * @returns {{anchorX: number, anchorPos: number, leftPitch: number, rightPitch: number}} scrub anchor
 */
function createScrubAnchor(count, selectedPos, currX, panelWidth) {
  var anchorPos = Math.max(0, Math.min(Math.max(0, count - 1), selectedPos))
  var viewLeft = SCRUB_EDGE_MARGIN
  var viewRight = Math.max(viewLeft, panelWidth - SCRUB_EDGE_MARGIN)
  var leftCount = anchorPos
  var rightCount = Math.max(0, count - 1 - anchorPos)
  return {
    anchorX: currX,
    anchorPos: anchorPos,
    leftPitch:
      leftCount > 0
        ? Math.max(
            SCRUB_MIN_PITCH,
            Math.min(SCRUB_MAX_PITCH, Math.max(0, currX - viewLeft) / leftCount)
          )
        : SCRUB_MAX_PITCH,
    rightPitch:
      rightCount > 0
        ? Math.max(
            SCRUB_MIN_PITCH,
            Math.min(SCRUB_MAX_PITCH, Math.max(0, viewRight - currX) / rightCount)
          )
        : SCRUB_MAX_PITCH
  }
}

/**
 * Maps a pointer X coordinate to a clamped filtered item position with hysteresis.
 * @param {number} count - number of matching items
 * @param {number} selectedPos - current filtered position
 * @param {{anchorX: number, anchorPos: number, leftPitch: number, rightPitch: number}} anchor - scrub anchor
 * @param {number} currX - pointer reading-order X
 * @returns {number} next filtered position
 */
function scrubPosition(count, selectedPos, anchor, currX) {
  if (count <= 0 || selectedPos < 0 || selectedPos >= count || !anchor) return selectedPos
  /**
   * Computes the horizontal center of a filtered position relative to anchor.
   * @param {number} pos - filtered item position
   * @returns {number} center X coordinate
   */
  function centerOf(pos) {
    return pos >= anchor.anchorPos
      ? anchor.anchorX + (pos - anchor.anchorPos) * anchor.rightPitch
      : anchor.anchorX - (anchor.anchorPos - pos) * anchor.leftPitch
  }
  var leftBound =
    selectedPos > 0 ? (centerOf(selectedPos - 1) + centerOf(selectedPos)) / 2 : -Infinity
  var rightBound =
    selectedPos < count - 1 ? (centerOf(selectedPos) + centerOf(selectedPos + 1)) / 2 : Infinity
  if (currX >= leftBound - SCRUB_HYSTERESIS && currX <= rightBound + SCRUB_HYSTERESIS)
    return selectedPos
  var raw =
    currX >= anchor.anchorX
      ? anchor.anchorPos + Math.round((currX - anchor.anchorX) / anchor.rightPitch)
      : anchor.anchorPos - Math.round((anchor.anchorX - currX) / anchor.leftPitch)
  return Math.max(0, Math.min(count - 1, raw))
}

/**
 * Synchronizes a Qt ListModel in-place to preserve overlapping decoded delegates.
 * @param {*} model - QML ListModel instance
 * @param {Array<{imageIndex: number, relativeIndex: number}>} items - desired window items
 * @returns {void}
 */
function syncWindow(model, items) {
  /** @type {{[key: string]: boolean}} */
  var wanted = {}
  for (var i = 0; i < items.length; i++) wanted[String(items[i].imageIndex)] = true
  for (var r = model.count - 1; r >= 0; r--) {
    if (!wanted[String(model.get(r).imageIndex)]) model.remove(r)
  }
  for (var j = 0; j < items.length; j++) {
    var existing = j
    while (existing < model.count && model.get(existing).imageIndex !== items[j].imageIndex)
      existing++
    if (existing === model.count) {
      model.insert(j, items[j])
    } else {
      if (existing !== j) model.move(existing, j, 1)
      model.setProperty(j, "relativeIndex", items[j].relativeIndex)
    }
  }
}

/**
 * Returns the Straylight header label for the current picker mode.
 * @param {boolean} themeMode - whether switching themes
 * @param {boolean} backgroundMode - whether switching wallpapers
 * @returns {string} spaced mono surface label
 */
function headerTitle(themeMode, backgroundMode) {
  if (themeMode) return "THEMES // SWITCH"
  if (backgroundMode) return "WALLPAPERS // SELECT"
  return "IMAGES // SELECT"
}

/**
 * Builds the Straylight keyboard hint footer for the image picker.
 * @param {boolean} filterable - whether typing filters the carousel
 * @param {boolean} hasFilter - whether a filter query is active
 * @param {boolean} canDelete - whether Delete can remove the selected extra theme
 * @returns {string} formatted hint line
 */
function footerHints(filterable, hasFilter, canDelete) {
  var parts = ["ARROWS / TAB BROWSE", "ENTER APPLY"]
  if (filterable) parts.push("TYPE FILTER")
  if (canDelete) parts.push("DEL REMOVE")
  parts.push(hasFilter ? "ESC CLEAR" : "ESC CLOSE")
  return parts.join("  ·  ")
}

if (typeof module !== "undefined") {
  module.exports = {
    nameForPath: nameForPath,
    parseWallpaperNames: parseWallpaperNames,
    labelForPath: labelForPath,
    parseThemeNames: parseThemeNames,
    canDeleteTheme: canDeleteTheme,
    replacementSelectionPath: replacementSelectionPath,
    loadRows: loadRows,
    itemMatches: itemMatches,
    firstMatchingIndex: firstMatchingIndex,
    filteredPosition: filteredPosition,
    selectedFilteredPosition: selectedFilteredPosition,
    indexForSelectedImage: indexForSelectedImage,
    nextSelectedIndexForFilter: nextSelectedIndexForFilter,
    matchingIndices: matchingIndices,
    visibleWindow: visibleWindow,
    createScrubAnchor: createScrubAnchor,
    scrubPosition: scrubPosition,
    syncWindow: syncWindow,
    headerTitle: headerTitle,
    footerHints: footerHints
  }
}
