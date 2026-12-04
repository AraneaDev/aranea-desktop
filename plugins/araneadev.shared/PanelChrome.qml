// Surface border policy shared by refined first-party hosts.
// qmllint disable missing-property
pragma Singleton
import QtQuick
import qs.Commons

QtObject {
  // Neutral presentation keeps the requested surface edge widths intact.
  function surfaceBorder(surface: string, prefix: string, fallbackColor: color, fallbackWidth: real, refined: bool): var {
    // The host exposes popup colors dynamically.
    // qmllint disable missing-property
    var spec = Border.surfaceSpec(surface, prefix, fallbackColor, fallbackWidth, "border-alpha")
    if (refined) {
      spec.color = DesignTokens.surfaceBorder
      spec.gradient = {
        colors: [],
        angle: 0,
        enabled: false
      }
    }
    return spec
    // qmllint enable missing-property
  }
}
