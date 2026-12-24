const test = require("node:test")
const assert = require("node:assert/strict")
const logic = require("../../plugins/araneadev.menu/AppGridLogic.js")

test("step stops at both ends", () => {
  assert.equal(logic.step(10, 0, -1), 0)
  assert.equal(logic.step(10, 3, 7), 9)
  assert.equal(logic.step(10, 3, 2), 5)
  assert.equal(logic.step(0, 3, 1), 0)
})

test("columnsFor fits whole cells between one and the limit", () => {
  assert.equal(logic.columnsFor(784, 112, 7), 7)
  assert.equal(logic.columnsFor(783, 112, 7), 6)
  assert.equal(logic.columnsFor(5000, 112, 7), 7)
  assert.equal(logic.columnsFor(50, 112, 7), 1)
  assert.equal(logic.columnsFor(0, 112, 7), 1)
  assert.equal(logic.columnsFor(100, 0, 7), 1)
})

test("hintText names only keys that do something", () => {
  assert.equal(
    logic.hintText(false, true),
    "ARROWS MOVE  ·  ENTER OPEN  ·  DELETE UNINSTALL  ·  ESC CLOSE"
  )
  assert.equal(logic.hintText(true, false), "ESC CLEAR")
})

test("parseDock reads visibility and pins, and treats no answer as off", () => {
  assert.deepEqual(logic.parseDock("always\nfolio\n firefox \n"), {
    enabled: true,
    pinned: ["folio", "firefox"]
  })
  assert.deepEqual(logic.parseDock("off\nfolio\n"), {
    enabled: false,
    pinned: ["folio"]
  })
  assert.deepEqual(logic.parseDock(""), { enabled: false, pinned: [] })
  assert.deepEqual(logic.parseDock(undefined), { enabled: false, pinned: [] })
})
