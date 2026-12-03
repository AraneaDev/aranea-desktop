import assert from "node:assert/strict"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import { afterEach, beforeEach, test } from "node:test"

import { REPOSITORY, indexRoute, repositoryLink, repositoryLinks } from "./links.mjs"

let root
let docs
let page

beforeEach(() => {
  root = fs.mkdtempSync(path.join(os.tmpdir(), "aranea-links-"))
  docs = path.join(root, "docs")
  for (const directory of ["docs/guides", "docs/examples/ci", "docs/section", "fonts"]) {
    fs.mkdirSync(path.join(root, directory), { recursive: true })
  }
  for (const file of [
    "README.md",
    "fonts/my file.json",
    "docs/README.md",
    "docs/guides/a.md",
    "docs/guides/b.md",
    "docs/section/index.md",
    "docs/examples/ci/x.yml"
  ]) {
    fs.writeFileSync(path.join(root, file), "x\n")
  }
  page = path.join(docs, "guides", "a.md")
})

afterEach(() => fs.rmSync(root, { recursive: true, force: true }))

test("a file or directory outside docs/ points at the repository at the ref", () => {
  for (const [href, expected] of [
    ["../../fonts/my file.json", "blob/v1/fonts/my%20file.json"],
    ["../../fonts/my%20file.json?x=1", "blob/v1/fonts/my%20file.json?x=1"],
    ["../../README.md#install", "blob/v1/README.md#install"],
    ["../../fonts", "tree/v1/fonts"],
    ["../examples/ci", "tree/v1/docs/examples/ci"],
    ["../examples/ci/x.yml", "blob/v1/docs/examples/ci/x.yml"]
  ]) {
    assert.equal(repositoryLink(href, page, docs, "v1"), `${REPOSITORY}/${expected}`)
  }
})

test("pages, anchors, external links and missing pages are left to VitePress", () => {
  for (const href of [
    "b.md",
    "b.md#top",
    "../section",
    "#top",
    "",
    "missing.md",
    "https://example.com/x",
    "mailto:a@b.c",
    "//cdn.example.com/x"
  ]) {
    assert.equal(repositoryLink(href, page, docs, "v1"), null, href)
  }
})

test("a missing target outside docs/ throws", () => {
  assert.throws(
    () => repositoryLink("../../nope/x.json", page, docs, "v1"),
    /points outside docs\/ at a path that does not exist/
  )
})

test("a link to the index goes to /all-pages", () => {
  assert.equal(indexRoute("../README.md", page, docs), "/all-pages")
  assert.equal(indexRoute("../README.md#x", page, docs), "/all-pages#x")
  for (const href of ["b.md", "#x", "https://e.com/README.md"]) {
    assert.equal(indexRoute(href, page, docs), null)
  }
})

test("the plugin rewrites every link of a page", () => {
  const link = (href) => {
    const attributes = new Map([["href", href]])
    return {
      type: "link_open",
      attrGet: (name) => attributes.get(name) ?? null,
      attrSet: (name, value) => attributes.set(name, value)
    }
  }
  const tokens = ["../../README.md", "b.md", "../README.md"].map(link)
  let rule
  repositoryLinks({ docsDir: docs, ref: "v1" })({
    core: { ruler: { push: (_name, run) => (rule = run) } }
  })
  rule({
    env: { realPath: page },
    tokens: [{ children: [{ type: "text" }, ...tokens] }, { type: "paragraph_open" }]
  })
  assert.deepEqual(
    tokens.map((token) => token.attrGet("href")),
    [`${REPOSITORY}/blob/v1/README.md`, "b.md", "/all-pages"]
  )
})
