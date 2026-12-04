// Shared visual surface adapter. It keeps Aranea panels on the host shell's
// BorderSurface implementation while centralizing the common border contract.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BorderSurface {
  id: card

  // Host surface family used to resolve the border specification.
  property string surface: "popups"
  // Border colour when no override is supplied.
  property color borderColor: Commons.Color.popups.border
  // Border opacity multiplier.
  property real borderAlpha: 1.0
  // Border width when no override is supplied.
  property int borderWidth: DesignTokens.borderWidth
  // Card fill colour.
  property color fillColor: Commons.Color.popups.background
  // Optional complete border specification.
  property var borderSpecOverride: null
  // Padding applied around card content.
  property int contentPadding: 0
  // Card corner radius.
  property real cornerRadius: DesignTokens.cornerRadius
  // Whether card content is clipped to its bounds.
  property bool clipContent: false
  // "default" draws the themed card; "straylight" draws a Straylight glass
  // slab (cut corners, lit edge) in its place, with no fill or border.
  property string surfaceStyle: "default"
  // How much of the slab's lit edge is drawn, 0..1 (hosts tie it to their
  // opening motion).
  property real reveal: 1
  // On "straylight": glass (the 0.84 floor) or the solid smoked slab, for a
  // surface with no scrim under it whose secondary text needs the contrast.
  property bool glass: true
  // On "straylight": a tint painted inside the slab's outline.
  property color tint: "transparent"
  // On "straylight": the slab's lit edge runs urgent.
  property bool alert: false
  // Content rendered inside the card.
  default property alias content: body.data

  color: card.surfaceStyle === "straylight" ? "transparent" : card.fillColor
  radius: card.cornerRadius
  padding: card.contentPadding
  clip: card.clipContent
  borderSpec: card.surfaceStyle === "straylight" ? Border.none() : (card.borderSpecOverride !== null ? card.borderSpecOverride : PanelChrome.surfaceBorder(card.surface, "border", card.borderColor, Math.max(0, card.borderWidth), true))

  Loader {
    parent: card
    anchors.fill: parent
    active: card.surfaceStyle === "straylight"
    sourceComponent: StraylightSlab {
      objectName: "straylightSlab"
      glass: card.glass
      tint: card.tint
      alert: card.alert
      reveal: card.reveal
    }
  }

  CircuitFrame {
    parent: card
    anchors.fill: parent
    cornerRadius: card.cornerRadius
    visible: card.borderTop + card.borderRight + card.borderBottom + card.borderLeft > 0
  }

  Item {
    id: body
    anchors.fill: parent
  }
}
