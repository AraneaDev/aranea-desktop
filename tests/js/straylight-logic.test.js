// Logic contract for StraylightLogic.js: the readability floor of the
// Straylight glass, the cut and slant geometry, and bar readout text. Run
// with `node --test tests/js/`.
const assert = require("node:assert/strict")
const path = require("node:path")
const { test } = require("node:test")

const logic = require(
  path.join(__dirname, "..", "..", "plugins/araneadev.shared/StraylightLogic.js")
)
const { values } = require(
  path.join(__dirname, "..", "..", "plugins/araneadev.shared/StraylightTokens.js")
)

test("glass slab keeps body text at 7:1 and accent at 3:1 over white", () => {
  const bg = logic.composite(values.glassBottom, values.glassOpacity, "#ffffff")
  assert.ok(logic.contrastRatio("#edf3f6", bg) >= 7)
  assert.ok(logic.contrastRatio("#3bff9e", bg) >= 3)
  const top = logic.composite(values.glassTop, values.glassOpacity, "#ffffff")
  assert.ok(logic.contrastRatio("#edf3f6", top) >= 7, "the lighter top of the gradient too")
})

test("the cursor row's fill keeps body text at 7:1 over white", () => {
  const v = values
  for (const stop of [v.glassTop, v.glassBottom]) {
    const bg = logic.composite(stop, v.glassOpacity, "#ffffff")
    const lit = logic.composite("#3bff9e", v.selectionAlpha, bg)
    assert.ok(logic.contrastRatio("#edf3f6", lit) >= 7, "over " + stop)
  }
})

test("the glass values the surfaces draw meet the body-text floor", () => {
  const v = values
  for (const stop of [v.glassTop, v.glassBottom]) {
    const bg = logic.composite(stop, v.glassOpacity, "#ffffff")
    assert.ok(logic.contrastRatio("#edf3f6", bg) >= 7, "over " + stop)
  }
})

test("solid slab is at least as dark as glass", () => {
  const glass = logic.contrastRatio(
    "#edf3f6",
    logic.composite(values.glassBottom, values.glassOpacity, "#ffffff")
  )
  const solid = logic.contrastRatio(
    "#edf3f6",
    logic.composite(values.glassBottom, values.solidOpacity, "#ffffff")
  )
  assert.ok(solid >= glass)
})

test("contrastRatio matches WCAG for black on white", () => {
  assert.equal(Math.round(logic.contrastRatio("#000000", "#ffffff")), 21)
})

test("cutPolygon cuts two opposite corners and clamps", () => {
  assert.deepEqual(logic.cutPolygon(100, 40, 14), [
    { x: 14, y: 0 },
    { x: 100, y: 0 },
    { x: 100, y: 26 },
    { x: 86, y: 40 },
    { x: 0, y: 40 },
    { x: 0, y: 14 }
  ])
  assert.equal(logic.cutPolygon(20, 10, 14)[0].x, 5)
})

test("slantPolygon is a parallelogram", () => {
  assert.deepEqual(logic.slantPolygon(22, 18, 5), [
    { x: 5, y: 0 },
    { x: 22, y: 0 },
    { x: 17, y: 18 },
    { x: 0, y: 18 }
  ])
})

test("readouts", () => {
  assert.equal(logic.readout("volume", 0.62, false), "62")
  assert.equal(logic.readout("volume", 0.62, true), "MUTE")
  assert.equal(logic.readout("signal", -1, false), "")
  assert.equal(logic.readout("signal", 71, false), "71")
  assert.equal(logic.readout("other", 1, false), "")
})
