const test = require("node:test")
const assert = require("node:assert/strict")
const model = require("../../plugins/araneadev.image-picker/ImagePickerModel.js")

test("path stem, labels, and theme-name parsing normalize entries", () => {
  assert.equal(model.nameForPath("/a/b/silken-vault.jpg"), "silken-vault")
  assert.equal(model.labelForPath("/a/b/silken_vault.png"), "Silken Vault")
  assert.deepEqual(model.parseThemeNames("aranea\n\n tokyo-night \n"), ["aranea", "tokyo-night"])
  assert.equal(model.canDeleteTheme("custom", ["custom", "nord"], ["nord"]), true)
  assert.equal(model.canDeleteTheme("nord", ["custom", "nord"], ["nord"]), false)
  assert.equal(model.canDeleteTheme("", ["custom"], []), false)
})

test("loadRows deduplicates by basename and filters/selects cleanly", () => {
  const images = model.loadRows(
    "/dir/01-aranea.png\t/thumbs/01.png\n/other/01-aranea.png\n/dir/02-vault.png\n\n"
  )
  assert.equal(images.length, 2)
  assert.equal(images[0].thumbnailPath, "/thumbs/01.png")
  assert.equal(images[1].thumbnailPath, "/dir/02-vault.png")

  assert.equal(model.indexForSelectedImage(images, "/dir/02-vault.png"), 1)
  assert.equal(model.indexForSelectedImage(images, "/missing.png"), 0)
  assert.equal(model.itemMatches(images, 1, "vault"), true)
  assert.equal(model.itemMatches(images, 0, "vault"), false)
  assert.equal(model.firstMatchingIndex(images, "vault"), 1)
  assert.equal(model.firstMatchingIndex(images, "none"), -1)
  assert.equal(model.filteredPosition(images, 1, ""), 1)
  assert.equal(model.filteredPosition(images, 1, "vault"), 0)
  assert.equal(model.selectedFilteredPosition(images, 1, "vault"), 0)
  assert.equal(model.selectedFilteredPosition(images, 0, "vault"), 0)
  assert.equal(model.selectedFilteredPosition(images, 1, ""), 1)
  assert.equal(model.nextSelectedIndexForFilter(images, 0, "vault"), 1)
  assert.equal(model.nextSelectedIndexForFilter(images, 1, "vault"), 1)
  assert.deepEqual(model.matchingIndices(images, "vault"), [1])
  assert.equal(model.replacementSelectionPath(images, 1, ""), "/dir/01-aranea.png")
  assert.equal(model.replacementSelectionPath(images, 0, ""), "/dir/02-vault.png")
  assert.equal(model.replacementSelectionPath(images, 5, ""), "")
})

test("visibleWindow, syncWindow, and pointer scrubbing behave deterministically", () => {
  const win = model.visibleWindow([0, 2, 4, 6], 4, 1)
  assert.deepEqual(win, [
    { imageIndex: 2, relativeIndex: -1 },
    { imageIndex: 4, relativeIndex: 0 },
    { imageIndex: 6, relativeIndex: 1 }
  ])
  assert.equal(model.visibleWindow([0, 2], 99, 1)[0].imageIndex, 0)

  const list = []
  const fakeListModel = {
    get count() {
      return list.length
    },
    get(i) {
      return list[i]
    },
    insert(i, item) {
      list.splice(i, 0, { ...item })
    },
    remove(i) {
      list.splice(i, 1)
    },
    move(from, to) {
      const [item] = list.splice(from, 1)
      list.splice(to, 0, item)
    },
    setProperty(i, key, value) {
      list[i][key] = value
    }
  }
  model.syncWindow(fakeListModel, win)
  assert.equal(list.length, 3)
  model.syncWindow(fakeListModel, [
    { imageIndex: 6, relativeIndex: -1 },
    { imageIndex: 4, relativeIndex: 0 }
  ])
  assert.deepEqual(list, [
    { imageIndex: 6, relativeIndex: -1 },
    { imageIndex: 4, relativeIndex: 0 }
  ])

  const anchor = model.createScrubAnchor(5, 2, 500, 1000)
  assert.equal(model.scrubPosition(5, 2, anchor, 502), 2)
  assert.equal(model.scrubPosition(5, 2, anchor, 700), 4)
  assert.equal(model.scrubPosition(5, 2, anchor, 300), 0)
  assert.equal(model.scrubPosition(0, 0, anchor, 300), 0)
})

test("headerTitle and footerHints format Straylight chrome labels", () => {
  assert.equal(model.headerTitle(true, false), "THEMES // SWITCH")
  assert.equal(model.headerTitle(false, true), "WALLPAPERS // SELECT")
  assert.equal(model.headerTitle(false, false), "IMAGES // SELECT")
  assert.match(model.footerHints(true, true, true), /TYPE FILTER.*DEL REMOVE.*ESC CLEAR/)
  assert.match(model.footerHints(false, false, false), /ESC CLOSE/)
})

test("wallpapers in the manifest show their name, aliases included", () => {
  const fs = require("node:fs")
  const path = require("node:path")
  const root = path.join(__dirname, "../..")
  const names = model.parseWallpaperNames(
    fs.readFileSync(path.join(root, "wallpapers/manifest.toml"), "utf8")
  )
  const themed = "/home/u/.local/state/omarchy/current/theme/backgrounds/"
  assert.equal(model.labelForPath(themed + "background-day.jpg", names), "Rain City")
  assert.equal(model.labelForPath(themed + "00-default.jpg", names), "Silken Vault")
  // The alias names the wallpaper its link really points at.
  const target = fs.readlinkSync(path.join(root, "backgrounds/00-default.jpg"))
  assert.equal(names["backgrounds/00-default.jpg"], names["backgrounds/" + target])
  // A file of the user's own keeps its file name, as does any without a manifest.
  assert.equal(
    model.labelForPath("/home/u/.config/omarchy/backgrounds/aranea/background-day.jpg", names),
    "Background Day"
  )
  assert.equal(model.labelForPath(themed + "00-default.jpg"), "00 Default")
  assert.deepEqual(model.parseWallpaperNames(""), {})
})
