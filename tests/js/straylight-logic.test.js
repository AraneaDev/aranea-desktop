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

test("the glass reads as the picked mockup's green glass, not neutral black", () => {
  // The mockup renders its slabs #19392d at the top and #091c16 at the
  // bottom; green leads both other channels on both stops.
  for (const stop of [values.glassTop, values.glassBottom]) {
    const r = parseInt(stop.slice(1, 3), 16)
    const g = parseInt(stop.slice(3, 5), 16)
    const b = parseInt(stop.slice(5, 7), 16)
    assert.ok(g > r + 12 && g > b + 6, "green glass: " + stop)
  }
  // Over the dark wallpaper the top lands near the mockup's #19392d.
  const top = logic.composite(values.glassTop, values.glassOpacity, "#0f1217")
  // The 7:1 floor (over white) caps the brightness a touch below the mockup.
  assert.ok(logic.contrastRatio(top, "#19392d") < 1.2, "top composite " + top)
})

test("the corner web stays in its square and hangs from the slab's edges", () => {
  const size = 100
  for (let spoke = 0; spoke < 5; spoke++) {
    const end = logic.cornerPoint(size, spoke, 1)
    assert.ok(end.x >= 0 && end.x <= size && end.y >= 0 && end.y <= size)
  }
  assert.equal(logic.cornerPoint(size, 0, 1).y, 0, "the first spoke is the top edge")
  assert.ok(Math.abs(logic.cornerPoint(size, 4, 1).x - size) < 1e-9, "the last is the right edge")
  assert.equal(logic.cornerSpokes(size).split("M").length - 1, 3, "only the free spokes are drawn")
  logic.CORNER_THREADS.forEach((_, thread) => {
    const path = logic.cornerThread(size, thread)
    assert.equal(path.split("Q").length - 1, 4, "a thread sags between each pair of spokes")
    assert.ok(!path.includes("NaN"))
  })
})

test("a divider's rungs stay inside it", () => {
  const numbers = logic
    .dividerRungs(90, 10)
    .match(/-?[\d.]+/g)
    .map(Number)
  assert.equal(numbers.length, 24, "four rungs")
  numbers.forEach((n, i) => assert.ok(n >= 0 && n <= (i % 2 ? 10 : 90)))
})
