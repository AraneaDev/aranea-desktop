// The pure helpers of website/check.mjs: what it reads out of a built site.
import fs from "node:fs"
import path from "node:path"

/** The built file of a page's Markdown source. */
export function builtFile(dist, page) {
  return path.join(dist, page === "README.md" ? "all-pages.html" : page.replace(/\.md$/, ".html"))
}

/** Markdown outside fenced code. */
export function prose(source) {
  return source.replace(/^(`{3,}|~{3,})[^\n]*\n[\s\S]*?^\1[ \t]*$/gm, "")
}

/** Every file under a directory. */
function filesUnder(directory) {
  return fs
    .readdirSync(directory, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => path.join(entry.parentPath, entry.name))
}

/** Every built page under dist, outside its assets directory. */
export function htmlFilesUnder(dist) {
  const assets = path.join(dist, "assets") + path.sep
  return filesUnder(dist).filter((file) => file.endsWith(".html") && !file.startsWith(assets))
}

/** The size of everything under a directory, in megabytes. */
export function megabytesUnder(directory) {
  return filesUnder(directory).reduce((sum, file) => sum + fs.statSync(file).size, 0) / 1e6
}

/** The element ids of a built page. */
export function idsOf(html) {
  return new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((match) => unescape(match[1])))
}

/** The text of an HTML attribute value. */
export function unescape(value) {
  return value
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&amp;/g, "&")
}

/** The content of every `<meta key="name">` of a built page. */
export function metaOf(html, key, name) {
  return [...html.matchAll(new RegExp(`<meta ${key}="${name}" content="([^"]*)">`, "g"))].map(
    (match) => unescape(match[1])
  )
}

/** The width and height a PNG's header gives, or null for anything else. */
export function pngSize(file) {
  const bytes = fs.readFileSync(file)
  return bytes.toString("latin1", 1, 4) === "PNG"
    ? { width: bytes.readUInt32BE(16), height: bytes.readUInt32BE(20) }
    : null
}
