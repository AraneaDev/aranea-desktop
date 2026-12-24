// Checks the built site (run `npm run build` first): what the build promises
// and VitePress's own dead-link check cannot see.
//
//   node check.mjs [--dist=DIR]
//
// ARANEA_DOCS_REF must be the value the build ran with (default master).
import fs from "node:fs"
import path from "node:path"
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
} from "./.vitepress/check-helpers.mjs"
import { repositoryLink } from "./.vitepress/links.mjs"
import { OG_IMAGE, SITE_URL, absoluteUrl } from "./.vitepress/meta.mjs"
import { SCRATCH_DIRECTORIES, allPages } from "./.vitepress/navigation.mjs"

const MAX_MEGABYTES = 60
const here = path.dirname(fileURLToPath(import.meta.url))
const docsDir = path.resolve(here, "../docs")
const argument = process.argv.find((value) => value.startsWith("--dist="))
const dist = argument ? path.resolve(argument.slice(7)) : path.join(here, ".vitepress/dist")
const ref = process.env.ARANEA_DOCS_REF || "master"
const base = new URL(SITE_URL).pathname

const failures = []
const fail = (message) => failures.push(message)

if (!fs.existsSync(dist)) {
  console.error(`no build at ${dist}; run npm run build first`)
  process.exit(2)
}

const installer = path.join(dist, "install.sh")
if (!fs.existsSync(installer) || !fs.readFileSync(installer, "utf8").startsWith("#!")) {
  fail("the site does not serve install.sh, which the install guide runs")
}

const html = new Map(
  htmlFilesUnder(dist).map((file) => [
    path.relative(dist, file).split(path.sep).join("/"),
    fs.readFileSync(file, "utf8")
  ])
)

// 1. Every page is built, and its links that leave docs/ reach GitHub at the ref.
let leaving = 0
for (const page of allPages(docsDir)) {
  const built = html.get(path.relative(dist, builtFile(dist, page)).split(path.sep).join("/"))
  if (built === undefined) {
    fail(`${page}: not built`)
    continue
  }
  const file = path.join(docsDir, page)
  const links = prose(fs.readFileSync(file, "utf8")).matchAll(/(?<!!)\[[^\]]*\]\(([^)\s]+)/g)
  for (const [, href] of links) {
    const expected = repositoryLink(href, file, docsDir, ref)
    if (expected !== null) {
      leaving += 1
      if (!built.includes(`href="${expected}"`)) {
        fail(`${page}: ${href} should be ${expected} in the built page`)
      }
    }
  }
}
if (leaving === 0) {
  fail("no link leaves docs/; the rewrite or this check is not running")
}

// 2. Every internal link lands on a built page, and its anchor on an element there.
const ids = new Map([...html].map(([name, built]) => [name, idsOf(built)]))
let internal = 0
for (const [name, built] of html) {
  const from = new URL(
    base + name.replace(/(^|\/)index\.html$/, "$1").replace(/\.html$/, ""),
    SITE_URL
  )
  for (const [, escaped] of built.matchAll(/<a\s[^>]*?href="([^"]*)"/g)) {
    const href = unescape(escaped)
    if (/^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(href)) {
      continue
    }
    const target = new URL(href, from)
    if (!target.pathname.startsWith(base)) {
      fail(`${name}: ${href} leaves the site`)
      continue
    }
    const route = decodeURIComponent(target.pathname.slice(base.length))
    if (/\.[a-z0-9]+$/i.test(route) && !route.endsWith(".html")) {
      continue // an asset
    }
    internal += 1
    const page = /(^|\/)$/.test(route)
      ? `${route}index.html`
      : `${route.replace(/\.html$/, "")}.html`
    const fragment = decodeURIComponent(target.hash.slice(1))
    if (!html.has(page)) {
      fail(`${name}: ${href} has no built page`)
    } else if (fragment !== "" && !ids.get(page).has(fragment)) {
      fail(`${name}: ${href} has no #${fragment} on the target page`)
    }
  }
}
if (internal === 0) {
  fail("no internal links seen; this check is not looking")
}

// 3. The search index exists, and nothing comes from the untracked scratch.
const assets = path.join(dist, "assets")
const assetNames = fs.existsSync(assets) ? fs.readdirSync(assets, { recursive: true }) : []
if (!assetNames.some((name) => path.basename(name).startsWith("@localSearchIndex"))) {
  fail("no local search index in assets")
}
for (const name of [...html.keys(), ...assetNames]) {
  if (SCRATCH_DIRECTORIES.some((directory) => name.includes(directory))) {
    fail(`${name} comes from an excluded directory`)
  }
}

// 4. Nothing is loaded from another host. A canonical link loads nothing.
for (const [name, built] of html) {
  for (const [tag] of built.matchAll(/<(?:script|link|img|iframe)\s[^>]*>/g)) {
    const url = /\s(?:src|href)="((?:https?:)?\/\/[^"]+)"/.exec(tag)?.[1]
    if (url !== undefined && !url.startsWith(SITE_URL) && !/\srel="canonical"/.test(tag)) {
      fail(`${name} loads ${url}`)
    }
  }
}
for (const name of assetNames.filter((asset) => asset.endsWith(".css"))) {
  if (/url\(\s*["']?(?:https?:)?\/\//.test(fs.readFileSync(path.join(assets, name), "utf8"))) {
    fail(`assets/${name} loads a remote resource`)
  }
}

// 5. Every page names its own address, describes itself and is in the sitemap.
const sitemapFile = path.join(dist, "sitemap.xml")
const sitemap = fs.existsSync(sitemapFile) ? fs.readFileSync(sitemapFile, "utf8") : ""
for (const [name, built] of html) {
  if (name === "404.html") {
    continue
  }
  const address = absoluteUrl(name.replace(/(^|\/)index\.html$/, "$1").replace(/\.html$/, ""))
  const canonical = [...built.matchAll(/<link rel="canonical" href="([^"]*)">/g)]
  if (canonical.length !== 1 || unescape(canonical[0][1]) !== address) {
    fail(`${name}: wants one canonical URL, ${address}`)
  }
  if (!sitemap.includes(`<loc>${address}</loc>`)) {
    fail(`${name}: ${address} is not in sitemap.xml`)
  }
  const descriptions = metaOf(built, "name", "description")
  if (descriptions.length !== 1 || descriptions[0].trim() === "") {
    fail(`${name}: wants one description, has ${JSON.stringify(descriptions)}`)
  }
}

// 6. The social card every page names is in the build, at the size it says.
const card = path.join(dist, OG_IMAGE.path)
const size = fs.existsSync(card) ? pngSize(card) : null
if (size?.width !== OG_IMAGE.width || size?.height !== OG_IMAGE.height) {
  fail(`${OG_IMAGE.path} is not in the build at ${OG_IMAGE.width}x${OG_IMAGE.height}`)
}
for (const [name, built] of html) {
  if (
    name !== "404.html" &&
    metaOf(built, "property", "og:image")[0] !== absoluteUrl(OG_IMAGE.path)
  ) {
    fail(`${name}: does not name the social card`)
  }
}

// 7. The site stays small: the pages show copies, never the full captures.
const megabytes = megabytesUnder(dist)
if (megabytes > MAX_MEGABYTES) {
  fail(`the site is ${megabytes.toFixed(1)} MB, over ${MAX_MEGABYTES} MB`)
}

if (failures.length > 0) {
  console.error(failures.join("\n"))
  process.exit(1)
}
console.log(
  `site check: ${html.size} pages, ${leaving} links to GitHub at ${ref}, ${internal} internal links, ${megabytes.toFixed(1)} MB`
)
