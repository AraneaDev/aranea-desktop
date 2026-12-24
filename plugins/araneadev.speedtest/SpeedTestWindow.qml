// The speed test card on screen. Created by SpeedTest.qml; tests draw
// SpeedCard directly.
import QtQuick
import "../araneadev.shared" as Aranea

Aranea.CardOverlay {
  id: window
  layerNamespace: "omarchy-network-speedtest"

  SpeedCard {
    width: parent ? parent.width : 0
    root: window.host
  }
}
