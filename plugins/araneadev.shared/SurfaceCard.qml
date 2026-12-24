// Shared visual surface: a Straylight slab (cut corners, lit edge, glass or
// solid smoked fill) on the host shell's BorderSurface, with content inside
// its padding.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Ui

BorderSurface {
  id: card

  // Padding applied around card content.
  property int contentPadding: 0
  // Whether card content is clipped to its bounds.
  property bool clipContent: false
  // How much of the slab's lit edge is drawn, 0..1 (hosts tie it to their
  // opening motion).
  property real reveal: 1
  // Glass (the 0.84 floor) or the solid smoked slab, for a surface with no
  // scrim under it whose secondary text needs the contrast.
  property bool glass: true
  // A tint painted inside the slab's outline.
  property color tint: "transparent"
  // Whether the slab's lit edge and outline run urgent.
  property bool alert: false
  // Whether the slab spins its corner web.
  property bool web: true
  // Longest side of that web.
  property alias webLimit: surfaceSlab.webLimit
  // Content rendered inside the card.
  default property alias content: body.data

  color: "transparent"
  radius: 0
  padding: card.contentPadding
  clip: card.clipContent
  borderSpec: Border.none()

  StraylightSlab {
    id: surfaceSlab
    objectName: "straylightSlab"
    parent: card
    anchors.fill: parent
    glass: card.glass
    tint: card.tint
    alert: card.alert
    reveal: card.reveal
    web: card.web
  }

  Item {
    id: body
    anchors.fill: parent
  }
}
