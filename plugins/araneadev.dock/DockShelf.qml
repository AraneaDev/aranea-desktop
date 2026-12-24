// The glass the icons stand on: Aranea's slab with its two cut corners, lit on
// the edge that faces the desktop, with a small web in the corner. Hyprland
// blurs behind it (`omarchy-dock sync-glass`). It wraps the icons and not their
// slots, so it stands clear of the screen edge.
// Host Style.spacing exposes dynamic QObject tokens.
// qmllint disable missing-property
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Aranea.StraylightSlab {
  id: shelf

  // The dock's surface (DockSurface.qml).
  required property var surface
  // The strip of icons (DockStrip.qml).
  required property var strip
  // How much slimmer than the slots it is, on each side.
  readonly property int inset: Style.spacing.xxs
  // How far it runs past the first and last slot.
  readonly property int past: Style.spacing.xxs
  // Thickness of the shelf.
  readonly property int thickness: shelf.surface.slotSize - shelf.inset * 2

  // Whether the dock has its shelf. The window that makes an auto dock glassy
  // can also send the dock off, and the shelf would flash onto it as it left: a
  // dock on its way out stays as it was, and has the shelf when it comes back.
  property bool on: false
  // Whether the dock is on its way out.
  readonly property bool leaving: shelf.surface.reveal.tucked && shelf.strip.tuck < shelf.strip.tuckTarget

  // Takes on the setting, unless the dock is leaving without a shelf.
  function place(): void {
    if (!(shelf.surface.glassy && shelf.leaving))
      shelf.on = shelf.surface.glassy
  }

  objectName: "dockShelf"
  onLeavingChanged: shelf.place()
  Component.onCompleted: shelf.place()

  Connections {
    target: shelf.surface
    // Asked once everything a new window changes has settled.
    function onGlassyChanged() {
      Qt.callLater(shelf.place)
    }
  }

  visible: shelf.on && shelf.surface.present && shelf.strip.tuck < shelf.surface.slotSize + shelf.surface.gap
  opacity: shelf.strip.opacity
  glow: false
  x: shelf.surface.vertical ? shelf.strip.x + shelf.surface.slotInset.x + shelf.inset : shelf.strip.x - shelf.past
  y: shelf.surface.vertical ? shelf.strip.y - shelf.past : shelf.strip.y + shelf.surface.slotInset.y + shelf.inset
  width: shelf.surface.vertical ? shelf.thickness : shelf.strip.width + shelf.past * 2
  height: shelf.surface.vertical ? shelf.strip.height + shelf.past * 2 : shelf.thickness

  // The slab's own web needs a taller surface than this.
  Aranea.WebCorner {
    anchors.top: parent.top
    anchors.right: parent.right
    width: shelf.thickness
    height: shelf.thickness
  }
}
