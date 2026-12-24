// Where the bar would go while it is dragged to another screen edge. One per
// monitor; only the drag's own shows.
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Ui
import "../araneadev.shared" as Aranea

PanelWindow {
  id: moveGhostWindow

  // The bar (Bar.qml).
  required property var bar
  // The monitor this preview covers.
  required property var ghostScreen
  // Whether the bar being moved is on this monitor.
  readonly property bool screenMatches: moveGhostWindow.bar.drag.barMoveScreen === ghostScreen || (moveGhostWindow.bar.drag.barMoveScreen && ghostScreen && moveGhostWindow.bar.drag.barMoveScreen.name && ghostScreen.name && moveGhostWindow.bar.drag.barMoveScreen.name === ghostScreen.name)
  visible: moveGhostWindow.bar.drag.barMoveActive && screenMatches
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "omarchy-bar-move-ghost"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  // Visual-only preview of the candidate edge. Keep the input region empty
  // so the overlay never steals the gesture area's active pointer grab.
  mask: Region {}

  // One fixed-geometry slab per edge, crossfaded on candidate changes.
  // Resizing a single slab between edges repaints mid-transition and
  // flickers; fading between static ones does not.
  Repeater {
    model: ["top", "bottom", "left", "right"]

    BorderSurface {
      id: edgeSlab

      required property string modelData
      readonly property bool edgeVertical: modelData === "left" || modelData === "right"
      readonly property int edgeSize: edgeVertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal

      x: modelData === "right" ? parent.width - edgeSize : 0
      y: modelData === "bottom" ? parent.height - edgeSize : 0
      width: edgeVertical ? edgeSize : parent.width
      height: edgeVertical ? parent.height : edgeSize
      color: moveGhostWindow.bar.transparent ? "transparent" : moveGhostWindow.bar.background
      borderSpec: Border.flat(moveGhostWindow.bar.barForeground, 1)
      visible: opacity > 0
      opacity: moveGhostWindow.bar.drag.barMoveCandidate === modelData ? (moveGhostWindow.bar.transparent ? 0.45 : 0.7) : 0

      Behavior on opacity {
        enabled: Aranea.DesignTokens.motionEnabled
        NumberAnimation {
          duration: Aranea.DesignTokens.feedbackDuration
          easing.type: Easing.OutCubic
        }
      }
    }
  }
}
