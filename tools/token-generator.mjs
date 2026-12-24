import fs from "node:fs"
import { createRequire } from "node:module"
import path from "node:path"
import { fileURLToPath } from "node:url"
import { parse } from "smol-toml"

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
// The shell's own web geometry, so the new tab page draws the same web.
const straylight = createRequire(import.meta.url)("../plugins/araneadev.shared/StraylightLogic.js")
const sourcePath = path.join(root, "design/tokens.toml")
// Aranea has one product identity and canonical spider mark.
const identity = Object.freeze({
  name: "Aranea",
  short_name: "ARANEA",
  tagline: "Quiet systems. Connected focus.",
  palette_name: "obsidian / mint / violet",
  lock_subtitle: "SECURE SESSION",
  ceremony_title: "ARANEA THEME CHANGE",
  ceremony_detail: "CEREMONY: branding/marks/aranea-ceremony.svg / champagne accent"
})
const markSourcePath = "branding/marks/aranea-primary.svg"
function flattenTokens(value, prefix = "", output = {}) {
  for (const [key, child] of Object.entries(value)) {
    const name = prefix ? `${prefix}.${key}` : key
    if (child && typeof child === "object" && !Array.isArray(child))
      flattenTokens(child, name, output)
    else output[name] = child
  }
  return output
}

function validateTokens(tokens) {
  const required = ["mode", "colors", "dimensions", "motion", "straylight", "shell"]
  for (const name of required) {
    if (!(name in tokens)) throw new Error(`tokens missing required section: ${name}`)
  }
  if (tokens.mode !== "dark") throw new Error(`unsupported token mode: ${tokens.mode}`)
  for (const name of ["accent", "background", "foreground", "red"])
    if (typeof tokens.colors[name] !== "string") throw new Error(`colors.${name} must be a string`)
  return tokens
}

function quote(value) {
  if (typeof value === "string") return JSON.stringify(value)
  if (typeof value === "boolean") return value ? "true" : "false"
  return String(value)
}

function keyName(key) {
  return key.replaceAll(/([a-z0-9])([A-Z])/g, "$1_$2").toLowerCase()
}

function renderFlatSection(section) {
  return Object.entries(section)
    .map(([key, value]) => `${keyName(key)} = ${quote(value)}`)
    .join("\n")
}

function renderColorsToml(tokens) {
  const lines = [`mode = ${quote(tokens.mode)}`, renderFlatSection(tokens.colors)]
  lines.push(renderFlatSection(tokens.dimensions))
  lines.push(`motion_enabled = ${quote(tokens.motion.enabled)}`)
  lines.push(`reduced_motion_fallback = ${quote(tokens.motion.reduced_motion_fallback)}`)
  return `${lines.filter(Boolean).join("\n\n")}\n`
}

function renderTable(name, value, lines) {
  lines.push(`[${name}]`)
  for (const [key, child] of Object.entries(value)) {
    if (!(child && typeof child === "object" && !Array.isArray(child)))
      lines.push(`${key} = ${quote(child)}`)
  }
  lines.push("")
  for (const [key, child] of Object.entries(value)) {
    if (child && typeof child === "object" && !Array.isArray(child))
      renderTable(`${name}.${key}`, child, lines)
  }
}

function renderShellToml(tokens) {
  const lines = []
  for (const [name, section] of Object.entries(tokens.shell)) renderTable(name, section, lines)
  return `${lines.join("\n").trimEnd()}\n`
}

function renderQmlTokens(tokens) {
  return `// Canonical semantic design tokens exposed to shared QML components.
// qmllint disable missing-property
pragma Singleton
import QtQuick
import qs.Commons
import qs.Commons as Commons

QtObject {
  // Primary accent colour.
  readonly property color accent: Commons.Color.accent
  // Secondary accent used by selected menu text.
  readonly property color accentSecondary: Commons.Color.menu.selectedText
  // Aranea's violet from design/tokens.toml (Omarchy's Color has none): the
  // far end of the Filament's lit strand and the Now playing progress.
  readonly property color strandEnd: ${JSON.stringify(tokens.colors.accent_secondary)}
  // Aranea ceremony gold from design/tokens.toml; independent of countdowns.
  readonly property color ceremonyGold: ${JSON.stringify(tokens.colors.ceremony)}
  // Base background colour.
  readonly property color background: Commons.Color.background
  // Default foreground colour.
  readonly property color foreground: Commons.Color.foreground
  // Urgent and attention colour.
  readonly property color urgent: Commons.Color.urgent
  // Semantic colors used by branding glyphs and lock overlays.
  readonly property color ceremony: Commons.Color.notifications.countdown
  // Attention color used by health status surfaces.
  readonly property color attention: Commons.Color.notifications.countdown
  // Base color used by the lock scrim.
  readonly property color lockOverlay: Commons.Color.lock.background
  // Shared surface border colour.
  readonly property color surfaceBorder: Commons.Color.tooltip.border
  // Shared panel corner radius.
  readonly property int cornerRadius: Style.cornerRadius
  // Shared panel border width: the host's panel frame width (KeyboardPanel, PopupCard, OSD).
  readonly property int borderWidth: Math.max(1, Style.space(2))
  // Shared panel padding.
  readonly property int panelPadding: Style.spacing.panelPadding
  // Shared row horizontal padding.
  readonly property int rowPadding: Style.spacing.rowPaddingX
  // Readable secondary labels, distinct from primary names and decisions.
  readonly property real secondaryOpacity: ${tokens.typography?.secondary_opacity ?? 0.64}
  // Duration of existing hover and selection feedback.
  readonly property int feedbackDuration: ${tokens.motion.feedback_ms ?? 120}
  // Duration of panel opacity settling.
  readonly property int settleDuration: ${tokens.motion.settle_ms ?? 160}
  // Shared spring strength and damping for spatial transitions.
  readonly property real springStrength: ${tokens.motion.spring_strength ?? 4.0}
  // Shared damping controls the small overshoot and settling.
  readonly property real springDamping: ${tokens.motion.spring_damping ?? 0.3}
  // Small entrance/exit scale offset for readable cards.
  readonly property real surfaceClosedScale: ${tokens.motion.surface_closed_scale ?? 0.97}
  // Whether motion effects are enabled.
  readonly property bool motionEnabled: MotionState.motionEnabled
  // Fill of a clickable element under the pointer, shown only after a real
  // pointer move (the menu's and the pickers' hover fill).
  readonly property color hoverFill: Util.alpha(Commons.Color.foreground, 0.08)
  // Fill of the selected or current item (the default device, the chosen
  // option, the current workspace), apart from the keyboard outline.
  readonly property color selectedFill: Util.alpha(Commons.Color.accent, 0.12)
  // Width of the accent marker on a selected row's left edge.
  readonly property int selectedMarkerWidth: Math.max(2, Style.space(2))
}
`
}

function shellQuote(value) {
  return `'${String(value).replaceAll("'", "'\\''")}'`
}

function renderBrandShellEnv() {
  const i = identity
  return `# Generated by scripts/generate-tokens. Do not edit directly.\nBRAND_NAME=${shellQuote(i.name)}\nBRAND_SHORT_NAME=${shellQuote(i.short_name)}\nBRAND_TAGLINE=${shellQuote(i.tagline)}\nBRAND_PALETTE_NAME=${shellQuote(i.palette_name)}\nBRAND_LOCK_SUBTITLE=${shellQuote(i.lock_subtitle)}\nBRAND_CEREMONY_TITLE=${shellQuote(i.ceremony_title)}\nBRAND_CEREMONY_DETAIL=${shellQuote(i.ceremony_detail)}\n`
}

function renderBrandQml() {
  const i = identity
  const markFile = "brand.svg"
  const q = (value) => JSON.stringify(value)
  return `// Generated by scripts/generate-tokens. Do not edit directly.
pragma Singleton
import QtQuick

QtObject {
  // Full visible product name.
  readonly property string name: ${q(i.name)}
  // Compact visible product name used in shell surfaces.
  readonly property string shortName: ${q(i.short_name)}
  // Visible product tagline.
  readonly property string tagline: ${q(i.tagline)}
  // Human-readable palette label.
  readonly property string paletteName: ${q(i.palette_name)}
  // Subtitle shown on the lock screen.
  readonly property string lockSubtitle: ${q(i.lock_subtitle)}
  // Title used by the theme-change ceremony.
  readonly property string ceremonyTitle: ${q(i.ceremony_title)}
  // Detail line used by the theme-change ceremony.
  readonly property string ceremonyDetail: ${q(i.ceremony_detail)}
  // Generated runtime mark filename.
  readonly property string markFile: ${q(markFile)}
}
`
}

function renderBrandText() {
  const i = identity
  return new Map([
    [
      "branding/about.txt",
      `${i.short_name} IDENTITY\nSource mark: ${markSourcePath}\nTagline: ${i.tagline}\n`
    ],
    [
      "branding/about-card.txt",
      `${i.short_name}\n=======\n\nTheme: ${i.name}\nPalette: ${i.palette_name}\nSource mark: ${markSourcePath}\nTagline: ${i.tagline}\n`
    ],
    [
      "branding/screensaver.txt",
      `${spiderText()}\n\n${centred(i.short_name)}\n${centred(i.tagline)}\n`
    ],
    ["branding/glyphs/theme-change.txt", `${i.ceremony_title}\n${i.ceremony_detail}\n`],
    ["branding/brand.env", renderBrandShellEnv()]
  ])
}

function htmlEscape(value) {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
}

// The panels' corner web, as SVG, for the new tab page.
function newTabWeb() {
  const paths = [straylight.cornerSpokes(320)]
  straylight.CORNER_THREADS.forEach((_, thread) => paths.push(straylight.cornerThread(320, thread)))
  return paths.map((d) => `<path d="${d}"/>`).join("")
}

function renderBrowserIndex() {
  const i = identity
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${htmlEscape(i.name)}</title>
  <link rel="stylesheet" href="style.css">
</head>
<body>
  <svg class="web" viewBox="0 0 320 320" aria-hidden="true">${newTabWeb()}</svg>
  <main>
    <img class="mark" src="../../../branding/brand.svg" alt="">
    <h1>${htmlEscape(i.name)}</h1>
    <p>${htmlEscape(i.tagline)}</p>
  </main>
</body>
</html>
`
}

// The canonical mark rendered with the current tokens.
function renderBrandAssets(tokens) {
  return new Map([["branding/brand.svg", renderAssetSource(markSourcePath, tokens)]])
}

function renderIntegrationCss(tokens) {
  const c = tokens.colors
  return `/* Generated from design/tokens.toml. Do not edit directly. */
:root {
  --aranea-background: ${c.background};
  --aranea-surface: ${c.lighter_background};
  --aranea-surface-raised: ${c.surface_raised};
  --aranea-surface-glass: ${c.surface_glass};
  --aranea-foreground: ${c.foreground};
  --aranea-muted: ${c.dark_foreground};
  --aranea-accent: ${c.accent};
  --aranea-focus: ${c.accent_secondary};
  --aranea-error: ${c.red};
  --aranea-ceremony: ${c.ceremony};
  --aranea-attention: ${c.yellow};
}
`
}

function tokenValue(tokens, expression) {
  const [pathName, format] = expression.split("|")
  const value = pathName.split(".").reduce((current, key) => current?.[key], tokens)
  if (value === undefined) throw new Error(`unknown token in template: ${expression}`)
  if (format === "hex") return String(value).replace(/^#/, "")
  return String(value)
}

// The spider in Braille dots, for terminals.
function spiderText() {
  return fs.readFileSync(path.join(root, "design/templates/assets/spider.txt"), "utf8").trimEnd()
}

// A line of text centred under the spider.
function centred(text) {
  return " ".repeat(Math.max(0, Math.floor((36 - text.length) / 2))) + text
}

function renderTemplate(template, tokens) {
  const rendered = template.replaceAll(/\{\{([^}]+)\}\}/g, (_, expression) =>
    expression.trim() === "artwork.spider" ? spiderText() : tokenValue(tokens, expression.trim())
  )
  if (rendered.includes("{{")) throw new Error("template contains unresolved token placeholders")
  return rendered
}

function renderPlatformTemplates(tokens) {
  const files = [
    "cava-theme",
    "gtk.css",
    "integrations/terminal/alacritty.toml",
    "integrations/terminal/foot.ini",
    "integrations/terminal/ghostty.conf",
    "integrations/terminal/kitty.conf",
    "integrations/developer/btop.theme",
    "integrations/developer/bat.tmTheme",
    "integrations/developer/delta.gitconfig",
    "integrations/developer/fzf.sh",
    "integrations/developer/lazygit.yml",
    "integrations/developer/neovim.lua",
    "integrations/developer/starship.toml",
    "integrations/developer/tmux.conf",
    "integrations/developer/yazi-theme.toml",
    "integrations/developer/zellij.kdl",
    "integrations/media/mpv.conf",
    "integrations/media/zathurarc",
    "integrations/qt/kvantum/Aranea/Aranea.kvconfig"
  ]
  const outputs = new Map(
    files.map((relative) => {
      const template = fs.readFileSync(
        path.join(root, "design/templates", `${relative}.in`),
        "utf8"
      )
      return [relative, renderTemplate(template, tokens)]
    })
  )
  // Omarchy hands btop the theme's own btop.theme when there is one, and
  // otherwise makes one whose bars run blue.
  outputs.set("btop.theme", outputs.get("integrations/developer/btop.theme"))
  return outputs
}

function renderCursorAssets(tokens) {
  const familyNames = [
    "left_ptr",
    "hand2",
    "crosshair",
    "watch",
    "xterm",
    "sb_v_double_arrow",
    "sb_h_double_arrow",
    "bd_double_arrow",
    "fd_double_arrow",
    "fleur",
    "grab",
    "grabbing",
    "not-allowed",
    "question_arrow",
    "copy"
  ]
  const outputs = new Map()
  for (const family of familyNames) {
    const template = fs.readFileSync(
      path.join(root, "design/templates/assets", `cursor-${family}.svg.in`),
      "utf8"
    )
    const rendered = renderTemplate(template, tokens)
    const destinations = [
      `integrations/cursor/cursors/${family}.svg`,
      `integrations/cursor/hyprcursor/hyprcursors/${family}/${family}.svg`
    ]
    for (const destination of destinations) outputs.set(destination, rendered)
    if (family === "watch") {
      for (const frame of Array.from({ length: 8 }, (_, index) =>
        String(index + 1).padStart(2, "0")
      )) {
        outputs.set(`integrations/cursor/cursors/watch-${frame}.svg`, rendered)
        outputs.set(`integrations/cursor/hyprcursor/hyprcursors/watch/watch-${frame}.svg`, rendered)
      }
    }
  }
  return outputs
}

function renderPaletteProjection(relative, tokens) {
  const current = fs.readFileSync(path.join(root, relative), "utf8")
  const palette = {
    "#3bff9e": tokens.colors.accent,
    "#7a5cff": tokens.colors.accent_secondary,
    "#08090b": tokens.colors.background,
    "#15121f": tokens.colors.cursor_shadow,
    "#151c24": tokens.colors.surface_raised,
    "#10151b": tokens.colors.lighter_background,
    "#edf3f6": tokens.colors.foreground,
    "#8b96a6": tokens.colors.dark_foreground,
    "#ff5f56": tokens.colors.red,
    "#ffbd2e": tokens.colors.yellow,
    "#7dffc0": tokens.colors.bright_green,
    "#10f0d0": tokens.colors.cyan,
    "#8af79c": tokens.colors.mark_start,
    "#2cf2b8": tokens.colors.mark_mid,
    "#00e5ff": tokens.colors.mark_end
  }
  return current.replaceAll(/#[0-9a-fA-F]{6}/g, (value) => palette[value.toLowerCase()] || value)
}

function renderAssetSource(relative, tokens) {
  const current = fs.readFileSync(path.join(root, relative), "utf8")
  return current.includes("{{")
    ? renderTemplate(current, tokens)
    : renderPaletteProjection(relative, tokens)
}

function renderSvgAssets(tokens) {
  const directories = ["integrations/icons/aranea", "integrations/qt/kvantum/Aranea"]
  const outputs = new Map()
  for (const directory of directories) {
    const absolute = path.join(root, directory)
    if (!fs.existsSync(absolute)) continue
    const entries = fs.readdirSync(absolute, { recursive: true, withFileTypes: true })
    for (const entry of entries) {
      if (!entry.isFile() || !entry.name.endsWith(".svg")) continue
      const relative = path.relative(root, path.join(entry.parentPath, entry.name))
      outputs.set(relative, renderAssetSource(relative, tokens))
    }
  }
  return outputs
}

function renderBrandSvgAssets(tokens) {
  const outputs = new Map()
  const templateRoot = path.join(root, "design/templates/assets/branding")
  for (const entry of fs.readdirSync(templateRoot)) {
    if (!entry.endsWith(".svg.in")) continue
    const name = entry.slice(0, -7)
    const family = ["active", "ready", "power", "sleep", "warning", "attention", "error"].includes(
      name
    )
      ? "glyphs"
      : "motifs"
    outputs.set(
      `branding/${family}/${name}.svg`,
      renderTemplate(fs.readFileSync(path.join(templateRoot, entry), "utf8"), tokens)
    )
  }
  return outputs
}

function renderKvantumBrand(tokens) {
  const markSvg = renderAssetSource(markSourcePath, tokens)
  const markData = Buffer.from(markSvg).toString("base64")
  const c = tokens.colors
  return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256" fill="none">
  <rect width="256" height="256" fill="${c.background}"/>
  <g opacity=".28" stroke="${c.accent_secondary}" stroke-width="1">
    <path d="M0 32 64 96 128 32 192 96 256 32M0 224 64 160 128 224 192 160 256 224"/>
    <path d="M32 0 96 64 32 128 96 192 32 256M224 0 160 64 224 128 160 192 224 256"/>
  </g>
  <image href="data:image/svg+xml;base64,${markData}" x="38" y="24" width="180" height="208" preserveAspectRatio="xMidYMid meet"/>
</svg>
`
}

// Straylight token names in tokens.toml, and the names the surfaces read.
const straylightNames = [
  ["cut_px", "cut", "px", "Length of each cut corner of a slab."],
  ["small_cut_px", "smallCut", "px", "Slant of small elements: workspace tabs, tags."],
  ["bar_inset_px", "barInset", "px", "Gap between the screen edge and the floating bar slab."],
  [
    "glass_opacity",
    "glassOpacity",
    "real",
    "Fill opacity of the glass slab (the readability floor)."
  ],
  ["solid_opacity", "solidOpacity", "real", "Fill opacity of the solid smoked slab."],
  ["glass_top", "glassTop", "color", "Top of the slab's vertical fill gradient."],
  ["glass_bottom", "glassBottom", "color", "Bottom of the slab's vertical fill gradient."],
  ["glow_radius_px", "glowRadius", "px", "Blur radius of the slab's outer glow."],
  ["glow_opacity", "glowOpacity", "real", "Opacity of the slab's outer glow."],
  ["outline_alpha", "outlineAlpha", "real", "Opacity of the mint outline round every slab."],
  [
    "selection_alpha",
    "selectionAlpha",
    "real",
    "Opacity of the lit selection fill at its strong end."
  ],
  ["hover_alpha", "hoverAlpha", "real", "Opacity of the neutral hover fill."],
  ["chip_alpha", "chipAlpha", "real", "Opacity of an idle bar chip's fill."],
  ["chip_active_alpha", "chipActiveAlpha", "real", "Opacity of the active bar chip's mint fill."],
  ["label_tracking_em", "labelTracking", "real", "Surface label tracking, in em."],
  ["web_radius_px", "webRadius", "px", "Radius of one web-thread arc."]
]

function renderStraylightTokens(tokens) {
  const lines = straylightNames.map(([key, name], index) => {
    const value = tokens.straylight[key]
    if (value === undefined) throw new Error(`straylight.${key} is missing`)
    return `  ${name}: ${JSON.stringify(value)}${index < straylightNames.length - 1 ? "," : ""}`
  })
  return `// Generated from design/tokens.toml [straylight] by tools/token-generator.mjs.
// Shared by Straylight.qml and the Node floor tests, so the tests check the
// values the surfaces draw.

/** The Straylight token values, in the names the surfaces read. */
var values = {
${lines.join("\n")}
}

if (typeof module !== "undefined") {
  module.exports = {
    values: values
  }
}
`
}

function renderStraylightQml() {
  const props = straylightNames.map(([, name, kind, comment]) => {
    const type = kind === "color" ? "color" : "real"
    const value = kind === "px" ? `Style.space(Tokens.values.${name})` : `Tokens.values.${name}`
    return `  // ${comment}\n  readonly property ${type} ${name}: ${value}`
  })
  return `// Straylight values for the shared kit (slab, selection, web divider, labels).
// Generated from design/tokens.toml [straylight] by tools/token-generator.mjs.
// qmllint disable missing-property
pragma Singleton
import QtQuick
import qs.Commons
import "StraylightTokens.js" as Tokens

QtObject {
${props.join("\n")}
  // Start of the lit edge (mint).
  readonly property color edgeStart: DesignTokens.accent
  // End of the lit edge (violet).
  readonly property color edgeEnd: DesignTokens.strandEnd
}
`
}

function loadTokens() {
  return validateTokens(parse(fs.readFileSync(sourcePath, "utf8")))
}

function outputs(tokens) {
  return new Map([
    ["colors.toml", renderColorsToml(tokens)],
    ["shell.toml", renderShellToml(tokens)],
    ["plugins/araneadev.shared/DesignTokens.qml", renderQmlTokens(tokens)],
    ["plugins/araneadev.shared/BrandConfig.qml", renderBrandQml()],
    ["plugins/araneadev.shared/StraylightTokens.js", renderStraylightTokens(tokens)],
    ["plugins/araneadev.shared/Straylight.qml", renderStraylightQml(tokens)],
    ["integrations/aranea-colors.css", renderIntegrationCss(tokens)],
    ["integrations/browser/chromium/new-tab/index.html", renderBrowserIndex()],
    ...renderBrandText(),
    ...renderPlatformTemplates(tokens),
    ...renderCursorAssets(tokens),
    ...renderSvgAssets(tokens),
    ...renderBrandSvgAssets(tokens),
    ["integrations/qt/kvantum/Aranea/Aranea.svg", renderKvantumBrand(tokens)],
    ...renderBrandAssets(tokens)
  ])
}

function checkOrWrite(write) {
  const expected = outputs(loadTokens())
  let stale = false
  for (const [relative, content] of expected) {
    const target = path.join(root, relative)
    const current = fs.existsSync(target) ? fs.readFileSync(target) : Buffer.alloc(0)
    const matches = Buffer.isBuffer(content)
      ? current.equals(content)
      : current.toString("utf8") === content
    if (!matches) {
      stale = true
      if (write) {
        fs.mkdirSync(path.dirname(target), { recursive: true })
        fs.writeFileSync(target, content)
      } else console.error(`generated token output is stale: ${relative}`)
    }
  }
  if (stale && !write) process.exitCode = 1
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv.includes("--write")) checkOrWrite(true)
  else if (process.argv.includes("--check")) checkOrWrite(false)
  else {
    console.error("Usage: node tools/token-generator.mjs --write|--check")
    process.exitCode = 2
  }
}

export {
  flattenTokens,
  renderColorsToml,
  renderIntegrationCss,
  renderPlatformTemplates,
  renderCursorAssets,
  renderPaletteProjection,
  renderAssetSource,
  renderSvgAssets,
  renderBrandSvgAssets,
  renderBrandShellEnv,
  renderKvantumBrand,
  renderTemplate,
  renderQmlTokens,
  renderBrandQml,
  renderBrandText,
  renderBrandAssets,
  renderShellToml,
  renderStraylightQml,
  renderStraylightTokens,
  validateTokens
}
