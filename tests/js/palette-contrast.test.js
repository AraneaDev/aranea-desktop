// Contrast floors for the app palette (colors.toml) that terminals, Neovim,
// GTK and Qt read: selections must stand out from every surface they sit on,
// and every text colour must read on the background.
// Run with `node --test tests/js/` (tools/check runs it with coverage).
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const { test } = require("node:test")

const root = path.join(__dirname, "..", "..")
const logic = require(`${root}/plugins/araneadev.shared/StraylightLogic.js`)

/**
 * Reads the flat "name = \"#rrggbb\"" pairs of colors.toml.
 * @returns {Record<string, string>} colour by name
 */
function palette() {
  const colors = {}
  for (const line of fs.readFileSync(path.join(root, "colors.toml"), "utf8").split("\n")) {
    const match = /^([a-z_]+) = "(#[0-9a-f]{6})"$/.exec(line.trim())
    if (match) colors[match[1]] = match[2]
  }
  return colors
}

test("a selection stands out from every surface it sits on and keeps its text readable", () => {
  const c = palette()
  for (const surface of ["background", "surface", "surface_raised", "lighter_background"]) {
    const ratio = logic.contrastRatio(c.selection, c[surface])
    assert.ok(ratio >= 1.4, `selection on ${surface}: ${ratio.toFixed(2)}`)
  }
  assert.ok(logic.contrastRatio(c.selection, c.background) >= 2, "selection on the background")
  assert.ok(logic.contrastRatio(c.foreground, c.selection) >= 7, "text on a selection")
})

test("dim text (comments, autosuggestions) still reads on the background", () => {
  const c = palette()
  const ratio = logic.contrastRatio(c.muted, c.background)
  assert.ok(ratio >= 3, `muted: ${ratio.toFixed(2)}`)
})

test("every terminal text colour reads on the background", () => {
  const c = palette()
  for (const name of ["red", "green", "yellow", "blue", "magenta", "cyan"]) {
    for (const key of [name, `bright_${name}`]) {
      const ratio = logic.contrastRatio(c[key], c.background)
      assert.ok(ratio >= 4.5, `${key}: ${ratio.toFixed(2)}`)
    }
  }
})

test("every coloured ANSI slot in the generated kitty theme reads on its background", () => {
  const text = fs.readFileSync(path.join(root, "integrations/terminal/kitty.conf"), "utf8")
  const value = (key) => new RegExp(`^${key} (#[0-9a-f]{6})$`, "m").exec(text)[1]
  const background = value("background")
  for (const slot of [1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 14]) {
    const ratio = logic.contrastRatio(value(`color${slot}`), background)
    assert.ok(ratio >= 4.5, `color${slot}: ${ratio.toFixed(2)}`)
  }
})
