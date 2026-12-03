// Remaps the bar's layer surface when its monitor moves in the layout.
import QtQuick

// Aranea's copy of the ScreenMoveRemap guard that Omarchy 4.5 shipped in its
// Ui module and 4.6 removed. Hyprland can leave an already-mapped layer
// surface at its old global position when its monitor moves within the
// layout (undocking disables the internal panel and the external monitor
// shifts to x=0), so the bar would keep rendering at the old offset until it
// is unmapped and remapped. This watches the screen's origin and pulses
// `remapping` when it moves; the bar folds that into its `visible` binding.
Item {
  id: root

  // The layer-shell window to remap.
  required property var window
  // The screen the window is on, whose origin is watched.
  readonly property var screen: window ? window.screen : null

  // Fold into the window's binding: visible: <shown> && !guard.remapping
  property bool remapping: false

  visible: false

  // A layout reshuffle can move the monitor more than once before it lands.
  // Let the positions settle before the single remap pulse.
  Timer {
    id: settleTimer
    interval: 200
    onTriggered: root.remapping = true
  }

  // Hold the surface unmapped for a beat so the compositor processes the
  // unmap before the remap instead of coalescing them into a no-op.
  Timer {
    interval: 50
    running: root.remapping
    onTriggered: root.remapping = false
  }

  Connections {
    target: root.screen
    function onXChanged() {
      settleTimer.restart()
    }
    function onYChanged() {
      settleTimer.restart()
    }
  }
}
