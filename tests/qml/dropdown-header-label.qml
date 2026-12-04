// A dropdown header names its surface with a Straylight label above the
// title row (Network's UPLINK // WIRELESS); no label leaves the header as it was.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.shared" as Aranea

ShellRoot {
  QmlTest {
    id: t
  }
  Aranea.DropdownHeader {
    id: labelled
    width: 320
    refined: true
    glyph: "x"
    title: "Audio"
    caption: "Output"
    surfaceLabel: "AUDIO // OUTPUT"
  }
  Aranea.DropdownHeader {
    id: plain
    width: 320
    refined: true
    glyph: "x"
    title: "Audio"
    caption: "Output"
  }
  Component.onCompleted: t.step(100, function () {
    var label = t.findChild(labelled, "surfaceLabel")
    t.check(label !== null && label.visible, "a labelled header shows its surface label")
    t.equal(label ? label.text : "", "AUDIO // OUTPUT", "the label carries the surface name")
    t.check(!t.findChild(plain, "surfaceLabel").visible, "no label, no label row")
    t.check(labelled.implicitHeight > plain.implicitHeight, "the label sits above the title row, not over it")
    var title = t.findChild(labelled, "headerTitle")
    t.check(label && title && title.mapToItem(labelled, 0, 0).y >= label.mapToItem(labelled, 0, label.height).y, "the title row starts below the label")
    t.done()
  })
}
