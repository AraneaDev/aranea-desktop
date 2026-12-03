import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import { afterEach, beforeEach, test } from "node:test"
import { fileURLToPath } from "node:url"

import {
  builtFile,
  htmlFilesUnder,
  idsOf,
  megabytesUnder,
  metaOf,
  pngSize,
  prose,
  unescape
} from "./check-helpers.mjs"

let root

function put(relative, value) {
  const full = path.join(root, relative)
  fs.mkdirSync(path.dirname(full), { recursive: true })
  fs.writeFileSync(full, value)
  return full
}

beforeEach(() => {
  root = fs.mkdtempSync(path.join(os.tmpdir(), "aranea-check-"))
})

afterEach(() => fs.rmSync(root, { recursive: true, force: true }))

test("a page's built file keeps its directory, and the index is all-pages", () => {
  assert.equal(builtFile("/d", "README.md"), "/d/all-pages.html")
  assert.equal(builtFile("/d", "desktop/gallery.md"), "/d/desktop/gallery.html")
})

test("prose drops fenced code, whatever the fence", () => {
  assert.equal(prose("a [x](y)\n```sh\n[z](w)\n```\nb\n"), "a [x](y)\n\nb\n")
  assert.equal(prose("````\n```\n[in](x)\n```\n````\n[out](y)\n"), "\n[out](y)\n")
  assert.equal(prose("```\na\n```\nkeep\n```\nb\n```\n"), "\nkeep\n\n")
})

test("built pages are found at any depth, outside the top assets directory", () => {
  const index = put("index.html", "")
  const nested = put("a/assets/page.html", "")
  put("assets/skip.html", "")
  put("sitemap.xml", "")
  assert.deepEqual(htmlFilesUnder(root).sort(), [nested, index].sort())
})

test("ids, meta tags and entities are read from a built page", () => {
  const html = '<h2 id="one"><i data-id="no"><meta name="description" content="A &amp; B">'
  assert.deepEqual([...idsOf(html)], ["one"])
  assert.deepEqual(metaOf(html, "name", "description"), ["A & B"])
  assert.deepEqual(metaOf(html, "name", "missing"), [])
  assert.equal(unescape("&lt;a&gt; &quot;it&#39;s&quot; &amp;lt;"), '<a> "it\'s" &lt;')
})

test("sizes are read from a PNG header and a directory", () => {
  const bytes = Buffer.alloc(24)
  Buffer.from([0x89, 0x50, 0x4e, 0x47]).copy(bytes)
  bytes.writeUInt32BE(1200, 16)
  bytes.writeUInt32BE(630, 20)
  assert.deepEqual(pngSize(put("c.png", bytes)), { width: 1200, height: 630 })
  assert.equal(pngSize(put("c.txt", "plain text, long enough for a header")), null)
  put("big/a.bin", Buffer.alloc(3_000_000))
  assert.ok(Math.abs(megabytesUnder(root) - 3) < 0.01)
})

test("the check asks for a build, and names what a build lacks", () => {
  const check = fileURLToPath(new URL("../check.mjs", import.meta.url))
  const run = (dist) =>
    spawnSync(process.execPath, [check, `--dist=${dist}`], {
      encoding: "utf8",
      env: { ...process.env, ARANEA_DOCS_REF: "" }
    })
  const missing = run(path.join(root, "nope"))
  assert.equal(missing.status, 2)
  assert.match(missing.stderr, /run npm run build first/)
  const empty = run(root)
  assert.equal(empty.status, 1)
  assert.match(empty.stderr, /README\.md: not built/)
  assert.match(empty.stderr, /no local search index/)
})
