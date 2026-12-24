// The plate of a dock menu: Aranea's solid cut slab around a column of
// DockMenuRow. Solid, as the blur behind the dock can be off.
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Item {
  id: card

  // The rows.
  default property alias rows: column.data
  // Room above and below the rows.
  readonly property int padding: Style.space(8)
  // Height of a row.
  readonly property int rowHeight: Style.space(30)

  height: column.implicitHeight + card.padding * 2

  Aranea.StraylightSlab {
    anchors.fill: parent
    cut: Aranea.Straylight.smallCut
    glass: false
    glow: false
  }

  // Clicks between the rows stay on the menu.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
  }

  Column {
    id: column
    y: card.padding
    width: parent.width
  }
}
