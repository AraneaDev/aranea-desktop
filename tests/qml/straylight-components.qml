// Straylight component contracts: the glass slab's geometry, fill and lit
// side; no pixel or font-size assertions.
import QtQuick
import Quickshell
import qs.Commons as Commons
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

  Shared.StraylightSlab {
    id: tintedSlab
    width: 200
    height: 60
    tint: "#40ff0000"
    alert: true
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

  Shared.SurfaceCard {
    id: glassCard
    width: 200
    height: 80
  }

  Component.onCompleted: {
    t.equal(slab.points.length, 6, "a slab has two cut corners")
    t.equal(slab.fillOpacity, Shared.Straylight.glassOpacity, "a slab is glass by default")
    t.equal(slab.litSide, "top", "a horizontal slab lights its top edge")
    var outline = t.findChild(slab, "slabOutline")
    t.check(outline && outline.visible, "every slab draws the mint outline round its cut corners")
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
    t.equal(divider.webLength, Math.min(Commons.Style.space(90), 88), "a short divider keeps more thread than web")
    t.equal(divider.hubX + divider.webLength, 220, "the divider's web ends at its far edge")
    t.check(t.findChild(divider, "webThread").width > 0, "the divider draws its thread")
    t.check(!t.findChild(slab, "slabWeb").visible, "a slab spins no web unless asked")
    slab.web = true
    t.check(!t.findChild(slab, "slabWeb").visible, "a slab too small for a web draws none")
    slab.width = 400
    slab.height = 400
    var web = t.findChild(slab, "slabWeb")
    t.check(web.visible && web.x + web.width === 400 && web.y === 0, "a panel's web is spun from its top-right corner")
    t.check(web.height < 200, "the web stays in the top half")
    var cardSlab = t.findChild(glassCard, "straylightSlab")
    t.check(cardSlab !== null && cardSlab.visible, "a Straylight card draws the slab")
    t.equal(glassCard.color.a, 0, "a Straylight card draws no fill of its own")
    t.equal(glassCard.borderTop + glassCard.borderLeft, 0, "a Straylight card draws no border")
    t.check(!t.findChild(slab, "slabTint").visible, "an untinted slab paints no tint")
    var tint = t.findChild(tintedSlab, "slabTint")
    t.check(tint && tint.visible, "a tinted slab paints its tint inside the cut outline")
    t.equal(String(t.findChild(slab, "litEdge").gradient.stops[0].color), String(Shared.Straylight.edgeStart), "the lit edge starts mint")
    t.equal(String(t.findChild(tintedSlab, "litEdge").gradient.stops[0].color), String(Commons.Color.urgent), "an alert slab's lit edge runs urgent")
    t.check(!t.findChild(slab, "alertOutline").visible, "a calm slab draws no alert outline")
    var alertOutline = t.findChild(tintedSlab, "alertOutline")
    t.check(alertOutline && alertOutline.visible, "an alert slab strokes its whole cut outline")
    t.done()
  }
}
