// One Straylight card centred over a scrim, for short tasks summoned by id
// (Wi-Fi sharing, the speed tests). The host owns all state: it provides
// opened, dismiss() and handleKey(event); this draws the window and routes
// keys and outside clicks to it.
// Host Style and Color expose dynamic QObject tokens; PanelWindow is
// provided at runtime.
// qmllint disable missing-property
// qmllint disable uncreatable-type
import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons

PanelWindow {
  id: overlay

  // Entry item holding the state: opened, dismiss(), handleKey(event).
  required property var host
  // Layer-shell namespace the compositor rules match on.
  required property string layerNamespace
  // Card width before it is capped to the screen.
  property int preferredWidth: Style.space(380)
  // Whether a click beside the card closes it.
  property bool closeOnOutsideClick: true
  // The card's content; its implicitHeight sizes the card.
  default property alias content: body.data

  // Gives keyboard focus to the card.
  function focusKeys(): void {
    keyCatcher.forceActiveFocus()
  }

  visible: surfaceMotion.present
  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: overlay.layerNamespace
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: surfaceMotion.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  mask: Region {
    width: surfaceMotion.opened ? overlay.width : 0
    height: surfaceMotion.opened ? overlay.height : 0
  }

  OverlayRevealGate {
    window: overlay
    active: overlay.visible
  }

  SurfaceMotion {
    id: surfaceMotion
    opened: overlay.host.opened
  }

  Rectangle {
    anchors.fill: parent
    color: Commons.Color.menu.scrim
    opacity: surfaceMotion.opacity
  }

  MouseArea {
    anchors.fill: parent
    enabled: surfaceMotion.opened
    onClicked: if (overlay.closeOnOutsideClick)
      overlay.host.dismiss()
  }

  Item {
    id: keyCatcher
    anchors.fill: parent
    focus: true
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: function (event) {
      if (overlay.host.handleKey(event))
        event.accepted = true
    }
  }

  SurfaceCard {
    id: card
    anchors.centerIn: parent
    contentPadding: Style.spacing.panelPadding
    width: Math.min(overlay.preferredWidth, overlay.width - Style.gapsOut * 2)
    height: body.childrenRect.height + card.contentTopInset + card.contentBottomInset
    // A short screen shrinks the whole card rather than cutting it off.
    scale: surfaceMotion.scale * Math.min(1, (overlay.height - Style.gapsOut * 2) / Math.max(1, card.height))
    opacity: surfaceMotion.opacity
    enabled: surfaceMotion.opened

    // Keeps clicks on the card from reaching the scrim.
    MouseArea {
      anchors.fill: parent
      onClicked: {}
    }

    Item {
      id: body
      x: card.contentLeftInset
      y: card.contentTopInset
      width: card.width - card.contentLeftInset - card.contentRightInset
      height: childrenRect.height
    }
  }
}
