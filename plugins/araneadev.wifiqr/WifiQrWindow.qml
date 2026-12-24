// The Wi-Fi sharing card on screen. Created by WifiQr.qml; tests draw
// WifiQrCard directly.
import QtQuick
import "../araneadev.shared" as Aranea

Aranea.CardOverlay {
  id: window
  layerNamespace: "omarchy-network-qr"

  WifiQrCard {
    width: parent ? parent.width : 0
    root: window.host
    pixelRatio: window.devicePixelRatio
  }
}
