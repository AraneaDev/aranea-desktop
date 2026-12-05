const assert = require("node:assert/strict")
const { test } = require("node:test")
const { loadPragma } = require("./lib/load-pragma.js")

const search = loadPragma("plugins/araneadev.menu/MenuSearch.js")

test("menu search normalizes names and matches aliases and descriptions", () => {
  const entry = {
    id: "system.power-save",
    label: "Power Saver",
    aliases: ["battery_mode"],
    description: "Reduce battery usage"
  }

  assert.equal(search.searchableToken("battery_mode"), "battery mode")
  assert.equal(search.leafIdFor(entry.id), "power-save")
  assert.match(search.nameSearchText(entry), /battery mode/)
  assert.equal(search.matchesQuery(entry, "power", true), true)
  assert.equal(search.matchesQuery(entry, "battery usage", true), true)
  assert.equal(search.matchesQuery(entry, "usag", true), false)
})

test("menu search scores exact labels ahead of descriptions", () => {
  const items = {
    root: { id: "root" },
    exact: { id: "exact", parent: "root", label: "Power", kind: "action", order: 0 },
    description: {
      id: "description",
      parent: "root",
      label: "Battery",
      description: "power management",
      kind: "action",
      order: 1
    }
  }

  assert.ok(
    search.searchScore(items, items.exact, "power") <
      search.searchScore(items, items.description, "power")
  )
})

test("an app whose label has a word starting with the query beats a contains-match", () => {
  const items = {
    root: { id: "root" },
    setup: { id: "setup", parent: "root", label: "Setup", kind: "menu", order: 0 },
    chromeSetup: { id: "setup.chrome", parent: "setup", label: "Chrome", kind: "action", order: 0 },
    chrome: { id: "app.chrome", parent: "root", label: "Google Chrome", kind: "app", order: 1 },
    vim: { id: "app.vim", parent: "root", label: "Vim", kind: "app", order: 2 },
    viewer: { id: "app.viewer", parent: "root", label: "Document Viewer", kind: "app", order: 3 },
    bookmark: {
      id: "app.bookmarks",
      parent: "root",
      label: "Bookmarks Chromatic",
      kind: "action",
      order: 4
    }
  }

  assert.equal(search.termPrefixesWord("chro", "google chrome"), true)
  assert.equal(search.termPrefixesWord("hrom", "google chrome"), false)
  assert.equal(search.termPrefixesWord("", "google chrome"), false)
  assert.ok(
    search.searchScore(items, items.chrome, "chro") <
      search.searchScore(items, items.chromeSetup, "chro")
  )
  // Just under a label prefix: "vi" still puts Vim above Document Viewer.
  assert.ok(
    search.searchScore(items, items.vim, "vi") < search.searchScore(items, items.viewer, "vi")
  )
  // Only apps get the word-prefix tier.
  assert.ok(
    search.searchScore(items, items.bookmark, "chro") >
      search.searchScore(items, items.chrome, "chro")
  )
})
