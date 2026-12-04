// Straylight is the default look of the shared dropdown rows: a NodeDeviceRow
// is lit by StraylightSelection unless it asks for the Filament look.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.shared" as Aranea

ShellRoot {
  QmlTest {
    id: t
  }
  Aranea.NodeDeviceRow {
    id: plain
    width: 300
    label: "Speakers"
  }
  Aranea.NodeDeviceRow {
    id: filament
    width: 300
    label: "Headphones"
    look: "filament"
  }
  Component.onCompleted: t.step(100, function () {
    t.equal(plain.look, "straylight", "rows are Straylight by default")
    t.check(t.findChild(plain, "straylightSelection").visible, "a default row is lit by StraylightSelection")
    t.check(!t.findChild(filament, "straylightSelection").visible, "a Filament row keeps its own fills")
    t.done()
  })
}
