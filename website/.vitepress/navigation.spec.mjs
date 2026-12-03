import assert from "node:assert/strict"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import { afterEach, beforeEach, test } from "node:test"
import { fileURLToPath } from "node:url"

import {
  allPages,
  brokenIndexLinks,
  readIndex,
  routeOf,
  sidebarOf,
  unlistedPages
} from "./navigation.mjs"

const README = `# Docs

## Get started

- [Install](get-started/install.md): how.
- [Install, step two](get-started/install.md#two)
- not a link item

## Reference

\`\`\`md
## Fenced heading
- [Fenced](fenced.md)
\`\`\`

- [Examples](examples/)
- [Missing](gone.md)

## Prose only

Text.
`

let docs

beforeEach(() => {
  docs = fs.mkdtempSync(path.join(os.tmpdir(), "aranea-navigation-"))
  for (const [file, text] of [
    ["README.md", README],
    ["index.md", "# page\n"],
    ["get-started/install.md", "# page\n"],
    ["orphan.md", "# page\n"],
    ["superpowers/plans/x.md", "# plan\n"]
  ]) {
    fs.mkdirSync(path.dirname(path.join(docs, file)), { recursive: true })
    fs.writeFileSync(path.join(docs, file), text)
  }
})

afterEach(() => fs.rmSync(docs, { recursive: true, force: true }))

test("pages leave out docs/superpowers", () => {
  assert.deepEqual(allPages(docs), ["README.md", "get-started/install.md", "index.md", "orphan.md"])
})

test("the index gives the groups, without fenced text or prose headings", () => {
  const groups = readIndex(docs)
  assert.deepEqual(
    groups.map((group) => [group.title, group.items.map((item) => item.page)]),
    [
      ["Get started", ["get-started/install.md", "get-started/install.md"]],
      ["Reference", [null, "gone.md"]]
    ]
  )
  assert.deepEqual(unlistedPages(docs, groups), ["orphan.md"])
  assert.deepEqual(brokenIndexLinks(docs, groups), ["gone.md"])
})

test("routes are clean URLs", () => {
  assert.equal(routeOf("a/b.md"), "/a/b")
  assert.equal(routeOf("a/index.md"), "/a/")
  assert.equal(routeOf("index.md"), "/")
})

test("the sidebar places a page once and drops an empty group", () => {
  const groups = readIndex(docs)
  const repeated = { title: "Again", items: [groups[0].items[0]] }
  assert.deepEqual(
    sidebarOf([...groups, repeated], "https://gh/tree/v1").map(({ text, items }) => [text, items]),
    [
      ["Get started", [{ text: "Install", link: "/get-started/install" }]],
      [
        "Reference",
        [
          { text: "Examples", link: "https://gh/tree/v1/docs/examples/" },
          { text: "Missing", link: "/gone" }
        ]
      ]
    ]
  )
})

test("the real index lists every page and nothing that is missing", () => {
  const real = fileURLToPath(new URL("../../docs", import.meta.url))
  const groups = readIndex(real)
  assert.deepEqual(unlistedPages(real, groups), [])
  assert.deepEqual(brokenIndexLinks(real, groups), [])
})
