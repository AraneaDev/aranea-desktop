// Generated from design/tokens.toml [straylight] by tools/token-generator.mjs.
// Shared by Straylight.qml and the Node floor tests, so the tests check the
// values the surfaces draw.

/** The Straylight token values, in the names the surfaces read. */
var values = {
  cut: 14,
  smallCut: 5,
  barInset: 6,
  glassOpacity: 0.9,
  solidOpacity: 0.97,
  glassTop: "#122f25",
  glassBottom: "#081e16",
  glowRadius: 12,
  glowOpacity: 0.16,
  outlineAlpha: 0.85,
  selectionAlpha: 0.12,
  hoverAlpha: 0.05,
  chipAlpha: 0.04,
  chipActiveAlpha: 0.22,
  labelTracking: 0.32,
  webRadius: 8
}

if (typeof module !== "undefined") {
  module.exports = {
    values: values
  }
}
