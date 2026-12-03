import assert from "node:assert/strict"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import { afterEach, beforeEach, test } from "node:test"
import sharp from "sharp"

import { REPOSITORY } from "./links.mjs"
import { imageReferences, prepareImages, smallImages } from "./images.mjs"

let root
let docsDir
let outDir

const png = (name, width, height) =>
  sharp({ create: { width, height, channels: 3, background: "#3bff9e" } })
    .png()
    .toFile(path.join(root, "screenshots", name))

const page = (name, text) => {
  const file = path.join(docsDir, name)
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, text)
  return file
}

beforeEach(async () => {
  root = fs.mkdtempSync(path.join(os.tmpdir(), "aranea-images-"))
  docsDir = path.join(root, "docs")
  outDir = path.join(root, "out")
  fs.mkdirSync(path.join(root, "screenshots"))
  fs.mkdirSync(docsDir)
  await png("wide.png", 3000, 1000)
  await png("tall.png", 400, 900)
})

afterEach(() => fs.rmSync(root, { recursive: true, force: true }))

test("references are the raster images pages show, not code, remote or vector ones", () => {
  page("a.md", "![W](../screenshots/wide.png)\n\n```md\n![no](../no.png)\n```\n")
  page(
    "b/c.md",
    "| [![T](../../screenshots/tall.png)](x.md) |\n\n![r](https://e.com/r.png) ![s](s.svg)\n"
  )
  page("superpowers/x.md", "![no](../no.png)\n")
  assert.deepEqual(imageReferences(docsDir), [
    { page: "a.md", source: path.join(root, "screenshots/wide.png") },
    { page: "b/c.md", source: path.join(root, "screenshots/tall.png") }
  ])
})

test("a wide image shrinks to 1600, a small one keeps its size", async () => {
  page("a.md", "![W](../screenshots/wide.png) ![T](../screenshots/tall.png)\n")
  const images = await prepareImages({ docsDir, outDir })
  const size = async (name) => {
    const { format, width, height } = await sharp(
      images.get(path.join(root, "screenshots", name))
    ).metadata()
    return [format, width, height]
  }
  assert.deepEqual(await size("wide.png"), ["webp", 1600, 533])
  assert.deepEqual(await size("tall.png"), ["webp", 400, 900])
})

test("an image on two pages is made once, and not again on the next build", async () => {
  page("a.md", "![W](../screenshots/wide.png)\n")
  page("b.md", "![W](../screenshots/wide.png)\n")
  await prepareImages({ docsDir, outDir })
  const files = fs.readdirSync(outDir)
  assert.equal(files.length, 1)
  assert.match(files[0], /^[0-9a-f]{16}\.webp$/)
  const before = fs.statSync(path.join(outDir, files[0])).mtimeMs
  await prepareImages({ docsDir, outDir })
  assert.equal(fs.statSync(path.join(outDir, files[0])).mtimeMs, before)
})

test("a missing image names its page and path", async () => {
  page("a.md", "![G](../screenshots/gone.png)\n")
  await assert.rejects(prepareImages({ docsDir, outDir }), /a\.md.*screenshots\/gone\.png/)
})

test("the plugin shows the copy and names the full-size file at the ref", () => {
  const file = page("b/c.md", "")
  const source = path.join(root, "screenshots/wide.png")
  const copy = path.join(outDir, "0123456789abcdef.webp")
  const image = (src) => {
    const attributes = new Map([["src", src]])
    return {
      type: "image",
      attributes,
      attrGet: (name) => attributes.get(name) ?? null,
      attrSet: (name, value) => attributes.set(name, value)
    }
  }
  const shown = image("../../screenshots/wide.png")
  const remote = image("https://e.com/r.png")
  let rule
  smallImages({ docsDir, images: new Map([[source, copy]]), ref: "v1" })({
    core: { ruler: { push: (_name, run) => (rule = run) } }
  })
  rule({ env: { realPath: file }, tokens: [{ children: [shown, remote] }] })
  assert.deepEqual(Object.fromEntries(shown.attributes), {
    src: "../../out/0123456789abcdef.webp",
    "data-full": `${REPOSITORY}/blob/v1/screenshots/wide.png`
  })
  assert.deepEqual(Object.fromEntries(remote.attributes), { src: "https://e.com/r.png" })
  const unknown = image("../../screenshots/other.png")
  assert.throws(
    () => rule({ env: { realPath: file }, tokens: [{ children: [unknown] }] }),
    /other\.png/
  )
})
