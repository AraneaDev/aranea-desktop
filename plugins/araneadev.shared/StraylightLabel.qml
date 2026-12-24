// A Straylight surface label: spaced mono capitals that name a surface or a
// section ("UPLINK // WIRELESS"). Mint, or violet when secondary.
// qmllint disable missing-property
import QtQuick
import qs.Commons

Text {
  id: label
  // Violet instead of mint, for supporting labels.
  property bool secondary: false
  // Spaced capitals, for a surface's name; off for running text such as a
  // key hint, which must fit its panel.
  property bool tracked: true

  textFormat: Text.PlainText
  elide: Text.ElideRight
  color: secondary ? DesignTokens.strandEnd : DesignTokens.accent
  font.family: Typography.technicalFamily
  font.pixelSize: Style.font.bodySmall
  font.capitalization: tracked ? Font.AllUppercase : Font.MixedCase
  font.letterSpacing: tracked ? Style.font.bodySmall * Straylight.labelTracking : 0
}
