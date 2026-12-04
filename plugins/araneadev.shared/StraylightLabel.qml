// A Straylight surface label: spaced mono capitals that name a surface or a
// section ("UPLINK // WIRELESS"). Mint, or violet when secondary.
// qmllint disable missing-property
import QtQuick
import qs.Commons

Text {
  id: label
  // Violet instead of mint, for supporting labels.
  property bool secondary: false

  textFormat: Text.PlainText
  elide: Text.ElideRight
  color: secondary ? DesignTokens.strandEnd : DesignTokens.accent
  font.family: Typography.technicalFamily
  font.pixelSize: Style.font.caption
  font.capitalization: Font.AllUppercase
  font.letterSpacing: Style.font.caption * Straylight.labelTracking
}
