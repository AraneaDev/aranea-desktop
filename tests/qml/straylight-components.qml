// Straylight component contracts: the glass slab's geometry, fill and lit
// side; no pixel or font-size assertions.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.shared" as Shared

ShellRoot {
  QmlTest {
    id: t
  }

  Shared.StraylightSlab {
    id: slab
    width: 200
    height: 60
  }

  Shared.StraylightSelection {
    id: sel
    width: 200
    height: 30
  }

  Shared.StraylightLabel {
    id: label
    text: "UPLINK // WIRELESS"
  }

  Shared.WebDivider {
    id: divider
  }

  Component.onCompleted: {
    t.equal(slab.points.length, 6, "a slab has two cut corners")
    t.equal(slab.fillOpacity, Shared.Straylight.glassOpacity, "a slab is glass by default")
    t.equal(slab.litSide, "top", "a horizontal slab lights its top edge")
    t.check(!slab.containsPoint(2, 2), "the top-left cut is outside the slab")
    t.check(!slab.containsPoint(198, 58), "the bottom-right cut is outside the slab")
    t.check(slab.containsPoint(100, 30), "the centre is inside the slab")
    slab.glass = false
    t.equal(slab.fillOpacity, Shared.Straylight.solidOpacity, "a slab that is not glass is solid")
    slab.vertical = true
    t.equal(slab.litSide, "right", "a vertical slab lights its inner side")
    t.equal(sel.selectionState, "none", "a selection starts unlit")
    sel.hovered = true
    t.equal(sel.selectionState, "hover", "hover gives the faint fill")
    sel.cursor = true
    t.equal(sel.selectionState, "cursor", "the keyboard cursor wins over hover")
    t.check(label.font.letterSpacing > 0, "a surface label is tracked")
    divider.width = 220
    t.equal(divider.arcCount, Math.floor(220 / (Shared.Straylight.webRadius * 2.75)), "the web divider repeats its arc across its width")
    t.done()
  }
}
