const test = require("node:test")
const assert = require("node:assert/strict")
const logic = require("../../plugins/araneadev.emojis/EmojiLogic.js")

test("parseEmojis parses valid arrays and drops invalid items", () => {
  const parsed = logic.parseEmojis(
    JSON.stringify([{ e: "🕷️", k: "spider web" }, { k: "missing" }, null])
  )
  assert.deepEqual(parsed, [{ e: "🕷️", k: "spider web" }])
  assert.deepEqual(logic.parseEmojis("{bad json"), [])
  assert.deepEqual(logic.parseEmojis("{}"), [])
})

test("filterEmojis matches multi-token queries and respects limit", () => {
  const catalog = [
    { e: "🕷️", k: "spider web aranea" },
    { e: "🕸️", k: "spider web cobweb" },
    { e: "🔥", k: "fire flame" }
  ]
  assert.equal(logic.filterEmojis(catalog, "spider cobweb").length, 1)
  assert.equal(logic.filterEmojis(catalog, "spider", 1).length, 1)
  assert.equal(logic.filterEmojis(catalog, "", 0).length, 0)
  assert.equal(logic.filterEmojis(catalog, "", Number.NaN).length, 3)
  assert.equal(logic.normalizedQuery("  Fire  "), "fire")
})

test("grid navigation steps linearly and by rows safely", () => {
  assert.equal(logic.stepLinear(0, 0, true, 1), 0)
  assert.equal(logic.stepLinear(5, 2, false, 1), 0)
  assert.equal(logic.stepLinear(5, 2, false, -1), 4)
  assert.equal(logic.stepLinear(5, 0, true, -1), 4)
  assert.equal(logic.stepLinear(5, 4, true, 1), 0)

  assert.equal(logic.stepRows(0, 0, true, 4, 1), 0)
  assert.equal(logic.stepRows(10, 0, false, 4, -1), 9)
  assert.equal(logic.stepRows(10, 1, true, 4, 1), 5)
  assert.equal(logic.stepRows(10, 8, true, 4, 2), 9)
  assert.equal(logic.stepRows(10, 2, true, 4, -2), 0)
})

test("hintText switches ESC hint when a filter is active", () => {
  assert.match(logic.hintText(false), /ESC CLOSE/)
  assert.match(logic.hintText(true), /ESC CLEAR/)
})
