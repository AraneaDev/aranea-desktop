// The dock's settings and geometry: what shell.json means, which edge a drag
// points at and which side of the shelf is lit.
const assert = require("node:assert/strict")
const { test } = require("node:test")

const dock = require("../../plugins/araneadev.dock/DockLogic.js")

test("a position is one of the four edges, bottom otherwise", () => {
  assert.equal(dock.normalizePosition(" Left "), "left")
  assert.equal(dock.normalizePosition("middle"), "bottom")
  assert.equal(dock.normalizePosition(undefined), "bottom")
  assert.equal(dock.isVertical("right"), true)
  assert.equal(dock.isVertical("top"), false)
})

test("visibility falls back to the old autohide setting", () => {
  assert.equal(dock.normalizeVisibility("always", true), "always")
  assert.equal(dock.normalizeVisibility("", true), "hidden")
  assert.equal(dock.normalizeVisibility("sometimes", false), "first-app")
})

test("the background falls back to the old backdrop setting", () => {
  assert.equal(dock.normalizeBackground({ background: "none", backdrop: true }), "none")
  assert.equal(dock.normalizeBackground({ backdrop: true }), "glassy")
  assert.equal(dock.normalizeBackground({ backdrop: false }), "none")
  assert.equal(dock.normalizeBackground(null), "auto")
})

test("the user's shell.json replaces the defaults whole", () => {
  const defaults = JSON.stringify({ version: 1, dock: { position: "bottom", pinned: ["foot"] } })
  const user = JSON.stringify({ version: 1, dock: { visibility: "off" } })
  assert.deepEqual(dock.dockSettings(user, defaults), {
    dock: { visibility: "off" },
    defaults: { position: "bottom", pinned: ["foot"] }
  })
  assert.deepEqual(dock.dockSettings(JSON.stringify({ version: 1 }), defaults).dock, {})
})

test("a shell.json the shell would not read means the defaults", () => {
  const defaults = JSON.stringify({ version: 1, dock: { position: "left" } })
  for (const text of ["", "{", "[]", "null", '{"dock":{"position":"top"}}'])
    assert.deepEqual(dock.dockSettings(text, defaults).dock, { position: "left" }, text)
  assert.deepEqual(dock.dockSettings("", ""), { dock: {}, defaults: {} })
})

test("a dragged dock goes to the nearest edge but the bar's", () => {
  assert.equal(dock.nearestEdge(10, 500, 1600, 900, "top"), "left")
  assert.equal(dock.nearestEdge(1590, 500, 1600, 900, "top"), "right")
  assert.equal(dock.nearestEdge(800, 700, 1600, 900, "top"), "bottom")
  assert.equal(dock.nearestEdge(700, 5, 1600, 900, "top"), "left")
  assert.equal(dock.nearestEdge(800, 5, 1600, 900, ""), "top")
})

test("a dragged app lands within the dock", () => {
  assert.equal(dock.dropIndex(1, 120, 50, 5), 3)
  assert.equal(dock.dropIndex(1, -400, 50, 5), 0)
  assert.equal(dock.dropIndex(3, 400, 50, 5), 4)
  assert.equal(dock.dropIndex(2, 100, 0, 5), 2)
  assert.equal(dock.dropIndex(2, 100, 50, 0), 2)
})

test("the shelf is lit on the side that faces the desktop", () => {
  assert.deepEqual(["top", "bottom", "left", "right"].map(dock.litSide), [
    "bottom",
    "top",
    "right",
    "left"
  ])
})

test("the space the bar keeps is read from the monitor", () => {
  assert.deepEqual(dock.reservedSpace({ lastIpcObject: { reserved: [1, 26, 3, 4] } }), {
    left: 1,
    top: 26,
    right: 3,
    bottom: 4
  })
  assert.deepEqual(dock.reservedSpace(null), { left: 0, top: 0, right: 0, bottom: 0 })
})
