import assert from "node:assert/strict"
import { test } from "node:test"

import { SITE_URL, absoluteUrl, describe, routeOfPage } from "./meta.mjs"

test("addresses are built from the site URL", () => {
  assert.equal(SITE_URL, "https://araneadev.github.io/aranea-desktop/")
  assert.equal(absoluteUrl("desktop/gallery"), `${SITE_URL}desktop/gallery`)
  assert.equal(absoluteUrl("/desktop/gallery"), `${SITE_URL}desktop/gallery`)
  assert.equal(absoluteUrl(""), SITE_URL)
  assert.equal(routeOfPage("desktop/gallery.md"), "desktop/gallery")
  assert.equal(routeOfPage("index.md"), "")
  assert.equal(routeOfPage("guides/index.md"), "guides/")
  assert.equal(routeOfPage("reindex.md"), "reindex")
})

test("a description is the first prose, without markdown", () => {
  const long = `${"word ".repeat(40)}end.`
  for (const [source, expected] of [
    [
      "# T\n\nSee **the [guide](x.md)** and `code` for _more_.\n\n## N\n\nOther.\n",
      "See the guide and code for more."
    ],
    ["# T\n\n## First\n\nSection prose here.\n", "Section prose here."],
    [
      "---\ntitle: x\n---\n# T\n\n```\ncode.\n```\n\n- item\n\n| a |\n\n> quote\n\n<div>x</div>\n\nReal prose.\n",
      "Real prose."
    ],
    ["# T\n\nThe tool scans a project. Run it with:\n", "The tool scans a project."],
    ["# T\n\nOne line sums up the turn:\n", "One line sums up the turn."],
    [
      `# T\n\nThis first sentence is long enough to stand alone here. ${"X".repeat(120)}.\n`,
      "This first sentence is long enough to stand alone here."
    ],
    ["# T\n\n- a\n- b\n", ""]
  ]) {
    assert.equal(describe(source), expected)
  }
  const cut = describe(`# T\n\nShort one. ${long}\n`)
  assert.ok(cut.startsWith("Short one. word word") && cut.endsWith("…") && cut.length <= 160)
})
