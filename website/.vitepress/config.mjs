import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"
import { defineConfig } from "vitepress"

import { toolsTitle } from "../kit/define-docs.mjs"
import { llms, markdownOf } from "../kit/pages.mjs"
import { prepareImages, smallImages } from "./images.mjs"
import { REPOSITORY, repositoryLinks } from "./links.mjs"
import {
  OG_IMAGE,
  SITE_NAME,
  SITE_URL,
  THEME_COLOR,
  absoluteUrl,
  describe,
  routeOfPage
} from "./meta.mjs"
import {
  SCRATCH_DIRECTORIES,
  allPages,
  brokenIndexLinks,
  readIndex,
  routeOf,
  sidebarOf,
  unlistedPages
} from "./navigation.mjs"
import { githubSlug } from "./slug.mjs"

const here = path.dirname(fileURLToPath(import.meta.url))
const repositoryRoot = path.resolve(here, "../..")
const docsDir = path.join(repositoryRoot, "docs")

// The ref the site documents. A release build sets it to the tag, so the links
// that leave docs/ point at the files as released.
const ref = process.env.ARANEA_DOCS_REF || "master"
const version = /^version = "(.*)"$/m.exec(
  fs.readFileSync(path.join(repositoryRoot, "theme-manifest.toml"), "utf8")
)[1]

// The spider mark goes inline as data: URIs, read from branding/ so the site
// never carries a copy that drifts. Its light colours fade on white, so the
// light logo is deeper and the favicon brings its own dark ground.
const mark = fs.readFileSync(path.join(repositoryRoot, "branding/marks/aranea-primary.svg"), "utf8")
const dataUri = (svg) => `data:image/svg+xml,${encodeURIComponent(svg)}`
const logoOnLight = mark
  .replace("#8af79c", "#00a862")
  .replace("#2cf2b8", "#00744a")
  .replace("#00e5ff", "#006f8a")
const favicon = mark.replace(
  "</defs>",
  '</defs><rect x="40" y="84" width="240" height="240" rx="48" fill="#08090b"/>'
)

const groups = readIndex(docsDir)
const problems = [
  ...unlistedPages(docsDir, groups).map(
    (page) =>
      `docs/${page} is not linked from docs/README.md, so the site would publish it with no way to reach it`
  ),
  ...brokenIndexLinks(docsDir, groups).map(
    (link) => `docs/README.md links to ${link}, which does not exist`
  )
]
if (problems.length > 0) {
  throw new Error(problems.join("\n"))
}

// The groups the top bar offers, looked up by title so that a renamed heading
// fails the build here instead of dropping an item from the bar.
const nav = ["Get started", "Using the desktop", "Customize", "Troubleshooting"].map((title) => {
  const group = groups.find((candidate) => candidate.title === title)
  if (!group) {
    throw new Error(`docs/README.md has no "${title}" heading, which the top bar links to`)
  }
  return { text: title, link: routeOf(group.items[0].page) }
})

const images = await prepareImages({ docsDir, outDir: path.join(here, "images") })

// The pages live outside this package, so a bare import that VitePress writes
// into a compiled page (vue, vitepress) would be looked up from docs/ upwards,
// where there is no node_modules. Resolve those from this package instead.
const resolveFromSite = {
  name: "aranea-resolve-from-site",
  enforce: "pre",
  async resolveId(id, importer, options) {
    const bare =
      !id.startsWith(".") && !id.startsWith("/") && !id.startsWith("\0") && !/^[a-z]+:/i.test(id)
    if (bare && importer?.startsWith(docsDir + path.sep)) {
      return this.resolve(id, fileURLToPath(import.meta.url), { ...options, skipSelf: true })
    }
    return null
  }
}

const SITE_DESCRIPTION =
  "Documentation for Aranea Desktop, the obsidian, mint and violet desktop theme for Omarchy."

/** A page's description: its front matter's, its hero's, or its first paragraph. */
function descriptionOf({ frontmatter, filePath, title }) {
  if (frontmatter.description) {
    return frontmatter.description
  }
  if (frontmatter.layout === "home" && frontmatter.hero) {
    return `${frontmatter.hero.text}. ${frontmatter.hero.tagline}`
  }
  const source = fs.readFileSync(path.join(docsDir, filePath), "utf8")
  return describe(source) || `${title}. ${SITE_DESCRIPTION}`
}

/** The site as the doc-kit describes it: name, promise and addresses. */
const kitSite = JSON.parse(
  fs.readFileSync(path.join(repositoryRoot, "website/kit/site.json"), "utf8")
)

/** Writes each page as Markdown, which the copy button and agents read, and the index in llms.txt. */
function writeForAgents(outDir) {
  const sourceOf = (page) => fs.readFileSync(path.join(docsDir, page), "utf8")
  for (const page of allPages(docsDir)) {
    const file = path.join(outDir, page)
    fs.mkdirSync(path.dirname(file), { recursive: true })
    fs.writeFileSync(file, markdownOf(sourceOf(page), page, kitSite))
  }
  const sections = groups
    .map(({ title, items }) => ({
      title,
      items: items
        .filter(({ page }) => page !== null)
        .map(({ text, page }) => ({
          text,
          page: page.replace(/\.md$/, ""),
          description: describe(sourceOf(page))
        }))
    }))
    .filter(({ items }) => items.length > 0)
  fs.writeFileSync(path.join(outDir, "llms.txt"), llms(kitSite, sections))
}

/** The tags that tell search engines and link previews what a page is. */
function headOf({ pageData, title, description }) {
  if (pageData.isNotFound || pageData.relativePath === "404.md") {
    return [["meta", { name: "robots", content: "noindex" }]]
  }
  const url = absoluteUrl(routeOfPage(pageData.relativePath))
  return [
    // VitePress writes this tag unescaped when the head has none of its own.
    ["meta", { name: "description", content: description }],
    ["link", { rel: "canonical", href: url }],
    ["link", { rel: "alternate", type: "text/markdown", href: absoluteUrl(pageData.filePath) }],
    ["meta", { property: "og:type", content: "website" }],
    ["meta", { property: "og:site_name", content: SITE_NAME }],
    ["meta", { property: "og:title", content: title }],
    ["meta", { property: "og:description", content: description }],
    ["meta", { property: "og:url", content: url }],
    ["meta", { property: "og:image", content: absoluteUrl(OG_IMAGE.path) }],
    ["meta", { property: "og:image:width", content: String(OG_IMAGE.width) }],
    ["meta", { property: "og:image:height", content: String(OG_IMAGE.height) }],
    ["meta", { property: "og:image:alt", content: OG_IMAGE.alt }],
    ["meta", { name: "twitter:card", content: "summary_large_image" }]
  ]
}

export default defineConfig({
  title: "Aranea Desktop",
  description: SITE_DESCRIPTION,
  lang: "en-US",
  // GitHub Pages serves a project site under the repository name.
  base: "/",
  srcDir: "../docs",
  // GitHub Pages answers /page with page.html, so the addresses carry no extension.
  cleanUrls: true,
  // docs/README.md is the index people read on GitHub; the site publishes it as
  // "All pages", at /all-pages. Its front page is docs/index.md.
  rewrites: { "README.md": "all-pages.md" },
  srcExclude: SCRATCH_DIRECTORIES.map((directory) => `${directory}/**`),
  ignoreDeadLinks: false,
  // Off: a shallow checkout would give every page the date of one commit.
  lastUpdated: false,
  vite: {
    plugins: [resolveFromSite],
    resolve: { alias: [toolsTitle] },
    // The root package's lint tools bring another entities into reach of docs/,
    // without the default export that Vue's compiler imports. Bundle this one.
    ssr: { noExternal: [/^entities(\/|$)/] }
  },
  sitemap: { hostname: SITE_URL },
  transformPageData: (pageData) => ({ description: descriptionOf(pageData) }),
  transformHead: headOf,
  // The one-line installer, published from the script the bundle also carries.
  buildEnd: ({ outDir }) => {
    fs.copyFileSync(
      path.join(repositoryRoot, "scripts/get-aranea"),
      path.join(outDir, "install.sh")
    )
    writeForAgents(outDir)
  },
  // Dark first, as the desktop: a reader's own choice in the switch still wins.
  appearance: "dark",
  head: [
    ["meta", { name: "color-scheme", content: "dark light" }],
    // The theme keeps this in step with the appearance switch.
    ["meta", { name: "theme-color", content: THEME_COLOR.dark }],
    ["link", { rel: "icon", type: "image/svg+xml", href: dataUri(favicon) }]
  ],
  markdown: {
    // GitHub's anchors, not VitePress's: see slug.mjs.
    anchor: { slugify: githubSlug },
    image: { lazyLoading: true },
    config: (md) => {
      md.use(repositoryLinks({ docsDir, ref }))
      md.use(smallImages({ docsDir, images, ref }))
      // Vue reads {{ }} in a page as an expression. Fenced code is exempt
      // already; inline code is not.
      const inlineCode = md.renderer.rules.code_inline
      md.renderer.rules.code_inline = (...args) =>
        inlineCode(...args).replace(/^<code/, "<code v-pre")
    }
  },
  themeConfig: {
    logo: { light: dataUri(logoOnLight), dark: dataUri(mark), alt: "" },
    nav: [
      nav[0],
      { text: "Explore", items: nav.slice(1) },
      { text: "All pages", link: "/all-pages" },
      { text: `v${version}`, link: `${REPOSITORY}/releases/tag/v${version}` }
    ],
    sidebar: sidebarOf(groups, `${REPOSITORY}/tree/${ref}`),
    socialLinks: [{ icon: "github", link: REPOSITORY }],
    search: { provider: "local" },
    editLink: {
      pattern: `${REPOSITORY}/edit/master/docs/:path`,
      text: "Edit this page on GitHub"
    },
    outline: { level: [2, 3] },
    // VitePress shows the footer on pages without a sidebar: the front page.
    footer: {
      message:
        'Built by <a href="https://tim-schipper.nl/en">Tim Schipper</a> and released as open source under <a href="https://aranea.dev">aranea.dev</a>.',
      copyright:
        '<a href="https://aranea.dev/desktop">Aranea Desktop on aranea.dev</a> · Released under the MIT license.'
    }
  }
})
