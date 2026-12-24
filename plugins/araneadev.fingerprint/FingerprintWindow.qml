// The fingerprint setup card on screen. Created by Fingerprint.qml; tests
// draw PrintCard directly.
import QtQuick
import "../araneadev.shared" as Aranea

Aranea.CardOverlay {
  id: window
  layerNamespace: "omarchy-fingerprint"
  // A stray click must not throw away a scan in flight.
  closeOnOutsideClick: !window.host.enrollment.busy

  PrintCard {
    width: parent ? parent.width : 0
    root: window.host
  }
}
