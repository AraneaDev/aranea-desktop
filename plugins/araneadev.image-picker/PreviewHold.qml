// Preview retention helper for Aranea image picker. Keeps decoded carousel
// bitmaps warm during active use and for a brief grace period after closing.

import QtQuick

Item {
  id: root

  // Whether the image picker overlay is currently open.
  property bool active: false
  // Grace period in milliseconds before releasing decoded previews after close.
  property int grace: 60000
  // True while waiting out the grace timer after closing or preloading.
  property bool lingering: false
  // True whenever previews should remain allocated.
  readonly property bool held: active || lingering

  // Keeps previews warm for one grace window without opening the picker.
  function warm(): void {
    if (!active)
      linger()
  }

  // Starts or restarts the post-close retention timer.
  function linger(): void {
    lingering = true
    graceTimer.restart()
  }

  onActiveChanged: {
    if (active) {
      graceTimer.stop()
      lingering = false
    } else {
      linger()
    }
  }

  Timer {
    id: graceTimer
    interval: root.grace
    onTriggered: root.lingering = false
  }
}
