// The key-hint strip under a Straylight panel: secondary foreground (violet
// falls below 3:1 over a white window), mixed case without tracking so a
// long hint fits, and elided rather than wrapped when it still doesn't.
import QtQuick
import Quickshell
import qs.Commons
import "lib"
import "plugins/araneadev.shared" as Shared

ShellRoot {
  QmlTest {
    id: t
  }

  Shared.KeyHintStrip {
    id: hint
    width: 40
    text: "↑↓ move · ↔ pick · enter toggle · x forget"
  }

  Component.onCompleted: {
    t.equal(String(hint.color), String(Util.alpha(Shared.DesignTokens.foreground, Shared.DesignTokens.secondaryOpacity)), "the hint is secondary foreground")
    t.check(hint.tracked === false, "the hint keeps its case and spacing")
    t.check(hint.elide === Text.ElideRight && hint.truncated, "a hint too long for the strip elides")
    t.done()
  }
}
