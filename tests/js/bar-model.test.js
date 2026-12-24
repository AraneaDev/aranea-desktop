// Logic contract for the BarModel module (split from plugin-state.test.js).
// Run with `node --test tests/js/` (tools/check runs it with coverage).
const path = require("node:path")
const assert = require("node:assert/strict")
const { test } = require("node:test")

const root = path.join(__dirname, "..", "..")
const bar = require(`${root}/plugins/araneadev.bar/BarModel.js`)

test("bar model resolves a semantic color for every known state and falls back for unknown ones", () => {
  for (const state of [
    "healthy",
    "focus",
    "attention",
    "warning",
    "error",
    "muted",
    "charging",
    "privacy"
  ]) {
    if (!bar.semanticColor(state)) throw new Error(`missing semantic state: ${state}`)
  }
  if (bar.semanticColor("unknown") !== "dark_foreground")
    throw new Error("unknown state must be muted")
  if (bar.normalizePosition("left") !== "left") throw new Error("bar position normalization failed")
  if (bar.normalizePosition("diagonal") !== "top")
    throw new Error("invalid bar position must fall back to top")
})

test("bar model normalizeLayout fills in missing sections", () => {
  const normalizedLayout = bar.normalizeLayout({
    left: [{ id: "omarchy.clock" }],
    center: "invalid"
  })
  if (!Array.isArray(normalizedLayout.left) || normalizedLayout.left.length !== 1)
    throw new Error("left layout normalization failed")
  if (!Array.isArray(normalizedLayout.center) || normalizedLayout.center.length !== 0)
    throw new Error("center layout fallback failed")
  if (!Array.isArray(normalizedLayout.right) || normalizedLayout.right.length !== 0)
    throw new Error("right layout fallback failed")
})

test("bar model no longer filters modules by profile (4b)", () => {
  // 4b: no profile filtering; the bar shows every configured module
  for (const gone of ["normalizeProfile", "profileAllows", "filterProfile"])
    if (bar[gone] !== undefined) throw new Error("bar profile helper still exported: " + gone)
})

test("bar model barTransparent defaults to glass unless explicitly opaque (4b)", () => {
  // 4b: glass by default; only an explicit false gives the opaque bar
  if (bar.barTransparent({}) !== true) throw new Error("missing transparent must be glass")
  if (bar.barTransparent({ transparent: true }) !== true) throw new Error("true must be glass")
  if (bar.barTransparent({ transparent: false }) !== false) throw new Error("false must be opaque")
  if (bar.barTransparent(null) !== true) throw new Error("non-object config must be glass")
  if (bar.barTransparent({ transparent: "false" }) !== true)
    throw new Error("only the boolean false is opaque")
})

test("bar model layout helpers (4b)", () => {
  const eq = (a, b, msg) => {
    if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${msg}: got ${JSON.stringify(a)}`)
  }
  const layout = ["omarchy.a", { id: "omarchy.clock", format: "HH:mm" }, { id: "omarchy.b" }]
  eq(bar.entryId("omarchy.a"), "omarchy.a", "string id")
  eq(bar.entryId({ id: 7 }), "7", "object id")
  eq(bar.entryId({}), "", "no id")
  eq(bar.entrySettings({ id: "x", format: "y" }), { format: "y" }, "settings without id")
  eq(bar.moduleString(layout[1], "format", "?"), "HH:mm", "module string")
  eq(bar.moduleString(layout[1], "missing", "?"), "?", "module string fallback")
  eq(bar.entryIndex(layout, "omarchy.clock"), 1, "index")
  eq(bar.entriesBefore(layout, "omarchy.clock"), ["omarchy.a"], "before anchor")
  eq(bar.entriesAfter(layout, "omarchy.clock"), [{ id: "omarchy.b" }], "after anchor")
  eq(bar.entriesAfter(layout, "missing"), [], "after missing anchor")
  eq(
    bar.pinTrayToInner(["omarchy.tray", "a", "b"], "left"),
    ["a", "b", "omarchy.tray"],
    "tray inner on the left"
  )
  eq(bar.pinTrayToInner(["a", "omarchy.tray"], "right"), ["omarchy.tray", "a"], "tray inner right")
  eq(
    bar.pinTrayToInner(["a", { id: "araneadev.tray" }], "right"),
    [{ id: "araneadev.tray" }, "a"],
    "the Aranea tray clone leads the right section too"
  )
  eq(bar.expandPath("~/x", "/home/u"), "/home/u/x", "tilde")
  eq(bar.expandPath("$HOME/x", "/home/u"), "/home/u/x", "$HOME")
  eq(bar.customModuleSafeName("../evil"), false, "unsafe name")
  eq(bar.customModuleType({ id: "x", exec: "date" }), "command", "command module")
  eq(bar.customModuleType({ id: "x", source: "a.qml" }), "qml", "qml module")
  eq(
    bar.customModulePath({ id: "clock2" }, "/h", "/c"),
    "/c/bar/modules/clock2.qml",
    "default path"
  )
  eq(bar.isDrawnSlot({ visible: true, width: 2, height: 2 }), true, "drawn slot")
  eq(bar.isDrawnSlot({ visible: false, width: 2, height: 2 }), false, "hidden slot")
})

test("the bar slab lights its top edge like the picked mockup, and side bars their inner side", () => {
  assert.equal(bar.slabLitSide("top"), "top")
  assert.equal(bar.slabLitSide("bottom"), "top")
  assert.equal(bar.slabLitSide("left"), "right")
  assert.equal(bar.slabLitSide("right"), "left")
})

test("a module moves within a region, across regions and into a missing one", () => {
  /**
   * A shell.json config with a layout.
   * @param {*} layout - the layout to start from
   */
  const make = (layout) => ({ bar: { layout } })
  const config = make({ left: ["a", { id: "b", x: 1 }, "c"], right: ["d"] })
  assert.equal(bar.moveModuleInConfig(config, "left", "a", "left", "c"), true)
  assert.deepEqual(config.bar.layout.left, [{ id: "b", x: 1 }, "a", "c"])
  assert.equal(bar.moveModuleInConfig(config, "left", "c", "left", "b"), true)
  assert.deepEqual(config.bar.layout.left, ["c", { id: "b", x: 1 }, "a"])
  assert.equal(bar.moveModuleInConfig(config, "left", "b", "right", "d"), true)
  assert.deepEqual(config.bar.layout.right, [{ id: "b", x: 1 }, "d"], "with its settings")
  assert.equal(bar.moveModuleInConfig(config, "right", "d", "center", ""), true)
  assert.deepEqual(config.bar.layout.center, ["d"])
  assert.equal(bar.moveModuleInConfig(config, "left", "c", "right", "gone"), true)
  assert.deepEqual(config.bar.layout.right.at(-1), "c", "an unknown neighbour means the end")
})

test("a move that changes nothing reports so and leaves the config alone", () => {
  const config = { bar: { layout: { left: ["a", "b"] } } }
  assert.equal(bar.moveModuleInConfig(config, "left", "a", "left", "b"), false)
  assert.equal(bar.moveModuleInConfig(config, "left", "b", "left", ""), false)
  assert.equal(bar.moveModuleInConfig(config, "left", "gone", "left", ""), false)
  assert.deepEqual(config.bar.layout.left, ["a", "b"])
  assert.equal(bar.moveModuleInConfig({}, "left", "a", "right", ""), false)
})

test("the nearest screen edge ignores the screen's shape", () => {
  const screen = { width: 2000, height: 1000 }
  /**
   * The edge nearest a point on that screen.
   * @param {number} x - in screen coordinates
   * @param {number} y - in screen coordinates
   */
  const edge = (x, y) => bar.nearestScreenEdge({ x, y }, screen)
  assert.deepEqual(
    [edge(1000, 10), edge(1000, 990), edge(10, 500), edge(1990, 500), edge(300, 200)],
    ["top", "bottom", "left", "right", "left"]
  )
  assert.equal(bar.nearestScreenEdge({ x: 5, y: 5 }, { width: 0, height: 0 }), "top")
})
