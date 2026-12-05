// Straylight values for the shared kit (slab, selection, web divider, labels).
// Generated from design/tokens.toml [straylight] by tools/token-generator.mjs.
// qmllint disable missing-property
pragma Singleton
import QtQuick
import qs.Commons
import "StraylightTokens.js" as Tokens

QtObject {
  // Length of each cut corner of a slab.
  readonly property real cut: Style.space(Tokens.values.cut)
  // Slant of small elements: workspace tabs, tags.
  readonly property real smallCut: Style.space(Tokens.values.smallCut)
  // Gap between the screen edge and the floating bar slab.
  readonly property real barInset: Style.space(Tokens.values.barInset)
  // Fill opacity of the glass slab (the readability floor).
  readonly property real glassOpacity: Tokens.values.glassOpacity
  // Fill opacity of the solid smoked slab.
  readonly property real solidOpacity: Tokens.values.solidOpacity
  // Top of the slab's vertical fill gradient.
  readonly property color glassTop: Tokens.values.glassTop
  // Bottom of the slab's vertical fill gradient.
  readonly property color glassBottom: Tokens.values.glassBottom
  // Blur radius of the slab's outer glow.
  readonly property real glowRadius: Style.space(Tokens.values.glowRadius)
  // Opacity of the slab's outer glow.
  readonly property real glowOpacity: Tokens.values.glowOpacity
  // Opacity of the mint outline round every slab.
  readonly property real outlineAlpha: Tokens.values.outlineAlpha
  // Opacity of the lit selection fill at its strong end.
  readonly property real selectionAlpha: Tokens.values.selectionAlpha
  // Opacity of the neutral hover fill.
  readonly property real hoverAlpha: Tokens.values.hoverAlpha
  // Opacity of an idle bar chip's fill.
  readonly property real chipAlpha: Tokens.values.chipAlpha
  // Opacity of the active bar chip's mint fill.
  readonly property real chipActiveAlpha: Tokens.values.chipActiveAlpha
  // Surface label tracking, in em.
  readonly property real labelTracking: Tokens.values.labelTracking
  // Radius of one web-thread arc.
  readonly property real webRadius: Style.space(Tokens.values.webRadius)
  // Start of the lit edge (mint).
  readonly property color edgeStart: DesignTokens.accent
  // End of the lit edge (violet).
  readonly property color edgeEnd: DesignTokens.strandEnd
}
