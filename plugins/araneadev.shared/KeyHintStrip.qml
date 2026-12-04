// The key-hint strip under a Straylight panel: what the keys do where the
// keyboard cursor is. Secondary foreground (violet falls below 3:1 when the
// panel opens over a white window), mixed case without tracking so a long
// hint fits, elided rather than wrapped when it still doesn't.
import QtQuick
import qs.Commons

StraylightLabel {
  tracked: false
  color: Util.alpha(DesignTokens.foreground, DesignTokens.secondaryOpacity)
  elide: Text.ElideRight
}
