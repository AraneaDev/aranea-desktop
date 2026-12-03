// Small copies of the images the pages show.
//
// The pages link the full captures (`../screenshots/x.png`), which GitHub shows
// and which are far too large for the site. The build makes a WebP copy of each
// one, named after its content and the settings, and puts that on the page. The full-size file
// stays in the repository; data-full names it for the viewer.
import { createHash } from "node:crypto"
import fs from "node:fs"
import path from "node:path"
import sharp from "sharp"

import { repositoryLink } from "./links.mjs"
import { allPages } from "./navigation.mjs"

const MAX_WIDTH = 1600
const QUALITY = 80
const RASTER = /\.(?:png|jpe?g|webp)$/i
const REMOTE = /^(?:[a-z][a-z0-9+.-]*:|\/\/)/i

/** The file an image source names, or null for a remote or vector image. */
function sourceOf(src, fromFile) {
  return REMOTE.test(src) || !RASTER.test(src)
    ? null
    : path.resolve(path.dirname(fromFile), decodeURIComponent(src))
}

/** The local raster images every page under `docsDir` shows, outside fenced code. */
export function imageReferences(docsDir) {
  return allPages(docsDir).flatMap((page) => {
    const file = path.join(docsDir, page)
    const text = fs
      .readFileSync(file, "utf8")
      .replace(/^(`{3,}|~{3,})[^\n]*\n[\s\S]*?^\1[ \t]*$/gm, "")
    return [...text.matchAll(/!\[[^\]]*\]\(([^)\s]+)/g)]
      .map((match) => sourceOf(match[1], file))
      .filter((source) => source !== null)
      .map((source) => ({ page, source }))
  })
}

/** Make the copies that are missing; gives each source's copy. */
export async function prepareImages({ docsDir, outDir }) {
  const references = imageReferences(docsDir)
  const missing = references.filter(({ source }) => !fs.existsSync(source))
  if (missing.length > 0) {
    throw new Error(
      missing
        .map(({ page, source }) => `docs/${page} shows ${source}, which does not exist`)
        .join("\n")
    )
  }
  fs.mkdirSync(outDir, { recursive: true })
  const images = new Map()
  for (const source of new Set(references.map((reference) => reference.source))) {
    const content = fs.readFileSync(source)
    const name = createHash("sha256")
      .update(content)
      .update(`${MAX_WIDTH} ${QUALITY}`)
      .digest("hex")
      .slice(0, 16)
    const copy = path.join(outDir, `${name}.webp`)
    if (!fs.existsSync(copy)) {
      // Written beside its name first, so a stopped build leaves no half copy.
      await sharp(content)
        .resize({ width: MAX_WIDTH, withoutEnlargement: true })
        .webp({ quality: QUALITY })
        .toFile(`${copy}.tmp`)
      fs.renameSync(`${copy}.tmp`, copy)
    }
    images.set(source, copy)
  }
  return images
}

/** A markdown-it plugin that shows the copies and names the full-size files. */
export function smallImages({ docsDir, images, ref }) {
  return (md) => {
    md.core.ruler.push("aranea-small-images", (state) => {
      const file = state.env.realPath ?? state.env.path
      for (const token of state.tokens.flatMap((block) => block.children ?? [])) {
        const src = token.type === "image" ? token.attrGet("src") : null
        const source = src === null ? null : sourceOf(src, file)
        if (source === null) {
          continue
        }
        const copy = images.get(source)
        if (copy === undefined) {
          throw new Error(`${file} shows ${src}, which has no small copy`)
        }
        token.attrSet("src", path.relative(path.dirname(file), copy).split(path.sep).join("/"))
        token.attrSet("data-full", repositoryLink(src, file, docsDir, ref))
      }
    })
  }
}
