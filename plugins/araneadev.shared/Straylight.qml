// Provisional Straylight values for the flagship surfaces (bar, workspaces,
// Network). Stage 2 of the Straylight design moves them into
// design/tokens.toml and the generator. glassOpacity is the readability
// floor tests/js/straylight-logic.test.js checks.
// qmllint disable missing-property
pragma Singleton
import QtQuick
import qs.Commons
import "StraylightLogic.js" as Logic

QtObject {
  // Length of each cut corner of a slab.
  readonly property real cut: Style.space(14)
  // Slant of small elements: workspace tabs, tags.
  readonly property real smallCut: Style.space(5)
  // Gap between the screen edge and the floating bar slab.
  readonly property real barInset: Style.space(6)
  // Fill opacity of the glass slab (the readability floor).
  readonly property real glassOpacity: Logic.values.glassOpacity
  // Fill opacity of the solid smoked slab.
  readonly property real solidOpacity: Logic.values.solidOpacity
  // Top of the slab's vertical fill gradient.
  readonly property color glassTop: Logic.values.glassTop
  // Bottom of the slab's vertical fill gradient.
  readonly property color glassBottom: Logic.values.glassBottom
  // Start of the lit edge (mint).
  readonly property color edgeStart: DesignTokens.accent
  // End of the lit edge (violet).
  readonly property color edgeEnd: DesignTokens.strandEnd
  // Blur radius of the slab's outer glow.
  readonly property real glowRadius: Style.space(12)
  // Opacity of the slab's outer glow.
  readonly property real glowOpacity: 0.16
  // Opacity of the lit selection fill at its strong end.
  readonly property real selectionAlpha: Logic.values.selectionAlpha
  // Opacity of the neutral hover fill.
  readonly property real hoverAlpha: Logic.values.hoverAlpha
  // Surface label tracking, in em.
  readonly property real labelTracking: 0.32
  // Radius of one web-thread arc.
  readonly property real webRadius: Style.space(8)
}
