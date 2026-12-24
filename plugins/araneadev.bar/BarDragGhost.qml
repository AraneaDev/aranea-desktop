// The widget being dragged along the bar, under the pointer, and the marker
// where it would land. One per monitor; only the drag's own shows.
import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

PanelWindow {
  id: ghostWindow

  // The bar (Bar.qml).
  required property var bar
  // The monitor this ghost covers.
  required property var ghostScreen
  // Whether the drag is on this monitor.
  readonly property bool screenMatches: ghostWindow.bar.drag.barDragScreen === ghostScreen || (ghostWindow.bar.drag.barDragScreen && ghostScreen && ghostWindow.bar.drag.barDragScreen.name && ghostScreen.name && ghostWindow.bar.drag.barDragScreen.name === ghostScreen.name)
  // Whether the ghost shows here.
  readonly property bool active: ghostWindow.bar.drag.barDragSource && ghostWindow.bar.drag.barDragScreen && screenMatches
  // The widget being dragged.
  readonly property var sourceItem: ghostWindow.bar.drag.barDragSource ? ghostWindow.bar.drag.barDragSource.activeItem : null
  // Room for the outline around it.
  readonly property int ghostPadding: Style.space(1)
  // The widget's width, in whole pixels.
  readonly property int ghostWidth: sourceItem ? Math.max(1, Math.ceil(sourceItem.width)) : 1
  // The widget's height, in whole pixels.
  readonly property int ghostHeight: sourceItem ? Math.max(1, Math.ceil(sourceItem.height)) : 1

  visible: active && sourceItem !== null
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "omarchy-bar-drag-ghost"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  // Visual-only drag feedback. Keep the input region empty so the ghost can
  // sit under the cursor without stealing the MouseArea's active pointer grab.
  mask: Region {}

  Item {
    visible: ghostWindow.visible
    x: Math.round(ghostWindow.bar.drag.barDragScreenX - ghostWindow.bar.drag.barDragOffsetX - ghostWindow.ghostPadding)
    y: Math.round(ghostWindow.bar.drag.barDragScreenY - ghostWindow.bar.drag.barDragOffsetY - ghostWindow.ghostPadding)
    width: ghostWindow.ghostWidth + ghostWindow.ghostPadding * 2
    height: ghostWindow.ghostHeight + ghostWindow.ghostPadding * 2

    BorderSurface {
      anchors.fill: parent
      color: ghostWindow.bar.transparent ? "transparent" : ghostWindow.bar.background
      borderSpec: Border.flat(ghostWindow.bar.barForeground, 1)
      radius: Math.min(Style.cornerRadius, height / 2)
      opacity: ghostWindow.bar.transparent ? 0.45 : 0.94
    }

    Image {
      anchors.fill: parent
      anchors.margins: ghostWindow.ghostPadding
      source: ghostWindow.bar.drag.barDragImageUrl
      fillMode: Image.Stretch
      smooth: true
      opacity: 0.84
    }
  }
  BarDragOverlay {
    readonly property var targetRect: ghostWindow.bar.drag.barDragTargetGeometry

    anchors.fill: parent
    active: ghostWindow.active && targetRect !== null
    barPosition: ghostWindow.bar.position
    targetX: targetRect ? Math.round(targetRect.x) : 0
    targetY: targetRect ? Math.round(targetRect.y) : 0
    targetWidth: targetRect ? targetRect.width : 0
    targetHeight: targetRect ? targetRect.height : 0
    dropAfter: ghostWindow.bar.drag.barDragAfter
    accent: Commons.Color.accent
  }
}
