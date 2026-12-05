const assert = require("node:assert/strict")
const { test } = require("node:test")

const generatorPromise = import("../../tools/token-generator.mjs")

const fixture = {
  mode: "dark",
  colors: {
    accent: "#3bff9e",
    accent_secondary: "#7a5cff",
    ceremony: "#e6c98a",
    background: "#08090b",
    lighter_background: "#10151b",
    surface_raised: "#151c24",
    foreground: "#edf3f6",
    dark_foreground: "#8b96a6",
    red: "#ff5f56",
    bright_green: "#abcdef",
    cyan: "#123456",
    mark_start: "#a1b2c3",
    mark_mid: "#d4e5f6",
    mark_end: "#0a1b2c"
  },
  dimensions: {
    surfaceBorderAlpha: 0.48
  },
  motion: {
    enabled: true,
    reduced_motion_fallback: "static"
  },
  straylight: {
    cut_px: 14,
    small_cut_px: 5,
    bar_inset_px: 6,
    glass_opacity: 0.84,
    solid_opacity: 0.97,
    glass_top: "#141c1e",
    glass_bottom: "#050709",
    glow_radius_px: 12,
    glow_opacity: 0.16,
    outline_alpha: 0.85,
    selection_alpha: 0.12,
    hover_alpha: 0.05,
    chip_alpha: 0.04,
    chip_active_alpha: 0.22,
    label_tracking_em: 0.32,
    web_radius_px: 8
  },
  shell: {
    bar: {
      background: "#06090d",
      "background-alpha": 0.82
    }
  }
}

test("flattenTokens exposes canonical dotted token paths", async () => {
  const { flattenTokens } = await generatorPromise
  assert.deepEqual(flattenTokens(fixture), {
    mode: "dark",
    "colors.accent": "#3bff9e",
    "colors.accent_secondary": "#7a5cff",
    "colors.ceremony": "#e6c98a",
    "colors.background": "#08090b",
    "colors.lighter_background": "#10151b",
    "colors.surface_raised": "#151c24",
    "colors.foreground": "#edf3f6",
    "colors.dark_foreground": "#8b96a6",
    "colors.red": "#ff5f56",
    "colors.bright_green": "#abcdef",
    "colors.cyan": "#123456",
    "colors.mark_start": "#a1b2c3",
    "colors.mark_mid": "#d4e5f6",
    "colors.mark_end": "#0a1b2c",
    "dimensions.surfaceBorderAlpha": 0.48,
    "motion.enabled": true,
    "motion.reduced_motion_fallback": "static",
    "straylight.cut_px": 14,
    "straylight.small_cut_px": 5,
    "straylight.bar_inset_px": 6,
    "straylight.glass_opacity": 0.84,
    "straylight.solid_opacity": 0.97,
    "straylight.glass_top": "#141c1e",
    "straylight.glass_bottom": "#050709",
    "straylight.glow_radius_px": 12,
    "straylight.glow_opacity": 0.16,
    "straylight.outline_alpha": 0.85,
    "straylight.selection_alpha": 0.12,
    "straylight.hover_alpha": 0.05,
    "straylight.chip_alpha": 0.04,
    "straylight.chip_active_alpha": 0.22,
    "straylight.label_tracking_em": 0.32,
    "straylight.web_radius_px": 8,
    "shell.bar.background": "#06090d",
    "shell.bar.background-alpha": 0.82
  })
})

test("token validation rejects missing required sections", async () => {
  const { validateTokens } = await generatorPromise
  assert.throws(() => validateTokens({ colors: {} }), /mode|shell|dimensions/)
})

test("dimensions need no corner radius: the radius follows Hyprland", async () => {
  const { validateTokens } = await generatorPromise
  assert.doesNotThrow(() => validateTokens({ ...fixture, dimensions: {} }))
})

test("renderColorsToml keeps host-compatible flat color keys", async () => {
  const { renderColorsToml } = await generatorPromise
  const output = renderColorsToml(fixture)
  assert.match(output, /^mode = "dark"$/m)
  assert.match(output, /^accent = "#3bff9e"$/m)
  assert.match(output, /^surface_border_alpha = 0\.48$/m)
})

test("renderShellToml renders nested shell sections", async () => {
  const { renderShellToml } = await generatorPromise
  const output = renderShellToml(fixture)
  assert.match(output, /^\[bar\]$/m)
  assert.match(output, /^background-alpha = 0\.82$/m)
})

test("renderQmlTokens exposes stable shared token aliases", async () => {
  const { renderQmlTokens } = await generatorPromise
  const output = renderQmlTokens(fixture)
  assert.match(output, /readonly property color accent: Commons\.Color\.accent/)
  assert.match(output, /readonly property int cornerRadius: Style\.cornerRadius/)
  assert.match(output, /readonly property int borderWidth: Math\.max\(1, Style\.space\(2\)\)/)
  assert.match(output, /readonly property bool motionEnabled: MotionState\.motionEnabled/)
})

test("renderQmlTokens draws the filament's far end in Aranea's violet", async () => {
  const { renderQmlTokens } = await generatorPromise
  const output = renderQmlTokens({
    ...fixture,
    colors: { ...fixture.colors, accent_secondary: "#123456" }
  })
  assert.match(output, /readonly property color strandEnd: "#123456"/)
  assert.match(
    output,
    /readonly property color accentSecondary: Commons\.Color\.menu\.selectedText/
  )
})

test("renderIntegrationCss projects semantic palette variables", async () => {
  const { renderIntegrationCss } = await generatorPromise
  const output = renderIntegrationCss(fixture)
  assert.match(output, /--aranea-accent: #3bff9e;/)
  assert.match(output, /--aranea-background: #08090b;/)
  assert.match(output, /--aranea-error: #ff5f56;/)
  assert.match(output, /--aranea-ceremony: #e6c98a;/)
})

test("renderQmlTokens exposes semantic colors used by branding consumers", async () => {
  const { renderQmlTokens } = await generatorPromise
  const output = renderQmlTokens(fixture)
  assert.match(output, /readonly property color ceremony: Commons\.Color\.notifications\.countdown/)
  assert.match(
    output,
    /readonly property color attention: Commons\.Color\.notifications\.countdown/
  )
  assert.match(output, /readonly property color lockOverlay: Commons\.Color\.lock\.background/)
})

test("identity projections always use Aranea", async () => {
  const { renderBrandShellEnv, renderBrandQml } = await generatorPromise
  const output = renderBrandShellEnv()
  assert.match(output, /^BRAND_NAME='Aranea'$/m)
  assert.match(output, /^BRAND_SHORT_NAME='ARANEA'$/m)
  assert.match(renderBrandQml(), /shortName: "ARANEA"/)
  assert.match(renderBrandQml(), /lockSubtitle: "SECURE SESSION"/)
})

test("renderTemplate supports format-specific projections", async () => {
  const { renderTemplate } = await generatorPromise
  assert.equal(
    renderTemplate("fg={{colors.accent}} raw={{colors.accent|hex}}", fixture),
    "fg=#3bff9e raw=3bff9e"
  )
})

test("the canonical spider retains tokenized mark colors", async () => {
  const { renderAssetSource } = await generatorPromise
  const mark = renderAssetSource("branding/marks/aranea-primary.svg", fixture)
  assert.match(mark, /#a1b2c3/)
  assert.match(mark, /#d4e5f6/)
  assert.match(mark, /#0a1b2c/)
  assert.doesNotMatch(mark, /#8af79c|#2cf2b8|#00e5ff/i)
})

test("renderQmlTokens projects spring tuning from canonical motion tokens", async () => {
  const { renderQmlTokens } = await generatorPromise
  const output = renderQmlTokens({
    ...fixture,
    motion: {
      ...fixture.motion,
      spring_strength: 3,
      spring_damping: 0.25,
      surface_closed_scale: 0.96
    }
  })
  assert.match(output, /readonly property real springStrength: 3/)
  assert.match(output, /readonly property real springDamping: 0.25/)
  assert.match(output, /readonly property real surfaceClosedScale: 0.96/)
})

test("validation requires the straylight section", async () => {
  const { validateTokens } = await generatorPromise
  const rest = { ...fixture }
  delete rest.straylight
  assert.throws(() => validateTokens(rest), /straylight/)
})

test("renderStraylightTokens carries every straylight token for QML and Node", async () => {
  const { renderStraylightTokens } = await generatorPromise
  const source = renderStraylightTokens(fixture)
  const module = { exports: {} }
  new Function("module", source)(module)
  assert.deepEqual(module.exports.values, {
    cut: 14,
    smallCut: 5,
    barInset: 6,
    glassOpacity: 0.84,
    solidOpacity: 0.97,
    glassTop: "#141c1e",
    glassBottom: "#050709",
    glowRadius: 12,
    glowOpacity: 0.16,
    outlineAlpha: 0.85,
    selectionAlpha: 0.12,
    hoverAlpha: 0.05,
    chipAlpha: 0.04,
    chipActiveAlpha: 0.22,
    labelTracking: 0.32,
    webRadius: 8
  })
})

test("Straylight.qml keeps every name the surfaces read, sized from the tokens", async () => {
  const { renderStraylightQml } = await generatorPromise
  const output = renderStraylightQml(fixture)
  for (const name of ["cut", "smallCut", "barInset", "glowRadius", "webRadius"])
    assert.match(
      output,
      new RegExp(`readonly property real ${name}: Style\\.space\\(Tokens\\.values\\.${name}\\)`)
    )
  for (const name of [
    "glassOpacity",
    "solidOpacity",
    "glowOpacity",
    "selectionAlpha",
    "hoverAlpha",
    "labelTracking"
  ])
    assert.match(output, new RegExp(`readonly property real ${name}: Tokens\\.values\\.${name}`))
  for (const name of ["glassTop", "glassBottom"])
    assert.match(output, new RegExp(`readonly property color ${name}: Tokens\\.values\\.${name}`))
  assert.match(output, /readonly property color edgeStart: DesignTokens\.accent/)
  assert.match(output, /readonly property color edgeEnd: DesignTokens\.strandEnd/)
})
