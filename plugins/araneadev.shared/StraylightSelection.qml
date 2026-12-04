// The one lit state of a Straylight row. The keyboard cursor (Enter's
// target) gets a mint fill fading right and a lit inset bar on the left;
// hover alone gets a faint neutral fill. Draws behind the row's content and
// takes no input; outlines stay with the row's own focus frame.
import QtQuick
import qs.Commons

Item {
  id: selection
  // The row is the keyboard cursor / Enter target.
  property bool cursor: false
  // The pointer is over the row.
  property bool hovered: false
  // "cursor", "hover" or "none".
  readonly property string selectionState: cursor ? "cursor" : (hovered ? "hover" : "none")

  Rectangle {
    anchors.fill: parent
    visible: selection.selectionState === "hover"
    color: Qt.alpha(DesignTokens.foreground, Straylight.hoverAlpha)
  }

  Rectangle {
    anchors.fill: parent
    visible: selection.selectionState === "cursor"
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop {
        position: 0
        color: Qt.alpha(DesignTokens.accent, Straylight.selectionAlpha)
      }
      GradientStop {
        position: 1
        color: Qt.alpha(DesignTokens.accent, 0.02)
      }
    }
  }

  Rectangle {
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: Math.max(2, Style.space(2))
    visible: selection.selectionState === "cursor"
    color: DesignTokens.accent
  }
}
