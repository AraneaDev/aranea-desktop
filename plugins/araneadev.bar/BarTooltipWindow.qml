// One monitor's bar tooltip: a small bubble beside the widget it names, shown
// while BarTooltip.qml says so. It takes no input.
import Quickshell
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

PopupWindow {
  id: tooltipWindow

  // The bar (Bar.qml).
  required property var bar
  // The bar surface the tooltip belongs to.
  required property var surface
  // Keep the last label while the passive bubble fades out.
  property string retainedText: ""
  Component.onCompleted: tooltipWindow.retainedText = tooltipWindow.bar.tooltip.tooltipText
  Aranea.SurfaceMotion {
    id: tooltipMotion
    opened: tooltipWindow.bar.tooltip.tooltipShown && tooltipWindow.bar.tooltip.tooltipTarget !== null && tooltipWindow.bar.tooltip.tooltipText !== "" && tooltipWindow.bar.targetBelongsToWindow(tooltipWindow.bar.tooltip.tooltipTarget, tooltipWindow.surface)
    motionEnabled: tooltipWindow.bar.motionEnabled
  }
  Connections {
    target: tooltipWindow.bar.tooltip
    function onTooltipTextChanged() {
      if (tooltipWindow.bar.tooltip.tooltipText !== "")
        tooltipWindow.retainedText = tooltipWindow.bar.tooltip.tooltipText
    }
  }
  visible: tooltipMotion.present
  // Mapping starts at a whole-number scale. Reveal only after Qt receives
  // the same fractional scale as the owning bar; keep it latched until hide.
  readonly property bool scaleReady: visible && Math.round(devicePixelRatio * 120) === Math.round(tooltipWindow.surface.devicePixelRatio * 120)
  // Whether the bubble may show: its scale is right.
  property bool revealed: false
  onVisibleChanged: if (!visible)
    revealed = false
  onScaleReadyChanged: if (scaleReady)
    Qt.callLater(function () {
      if (tooltipWindow.scaleReady)
        tooltipWindow.revealed = true
    })
  mask: Region {}
  color: "transparent"
  implicitWidth: Math.ceil(tooltipBubble.implicitWidth) + Style.space(8)
  implicitHeight: Math.ceil(tooltipBubble.implicitHeight) + Style.space(8)

  // Quickshell exposes these flags as opaque C++ metatypes. Preserve
  // their runtime flag conversion at this explicit variant boundary.
  readonly property var anchorFlags: ({
      adjustment: PopupAdjustment.Slide,
      edges: Edges.Top | Edges.Left,
      gravity: Edges.Bottom | Edges.Right
    })
  // No id inside the grouped property (qmllint rejects it); the anchor is
  // reached through its window instead.
  anchor {
    window: tooltipWindow.surface
    adjustment: tooltipWindow.anchorFlags.adjustment
    edges: tooltipWindow.anchorFlags.edges
    gravity: tooltipWindow.anchorFlags.gravity
    rect.width: 1
    rect.height: 1

    onAnchoring: {
      var target = tooltipWindow.bar.tooltip.tooltipTarget
      if (!tooltipWindow.bar.targetBelongsToWindow(target, tooltipWindow.surface))
        return
      var popupWidth = tooltipWindow.implicitWidth
      var popupHeight = tooltipWindow.implicitHeight
      var localX = target.width / 2 - popupWidth / 2
      var localY = target.height + 6

      if (tooltipWindow.bar.position === "bottom") {
        localY = -popupHeight - 6
      } else if (tooltipWindow.bar.position === "left") {
        localX = target.width + 6
        localY = target.height / 2 - popupHeight / 2
      } else if (tooltipWindow.bar.position === "right") {
        localX = -popupWidth - 6
        localY = target.height / 2 - popupHeight / 2
      }

      var point = tooltipWindow.surface.contentItem.mapFromItem(target, localX, localY)
      tooltipWindow.anchor.rect.x = Math.round(point.x)
      tooltipWindow.anchor.rect.y = Math.round(point.y)
    }
  }

  TooltipBubble {
    id: tooltipBubble
    x: Style.space(4)
    y: Style.space(4)
    scale: tooltipMotion.scale
    opacity: tooltipWindow.revealed ? tooltipMotion.opacity : 0
    text: tooltipWindow.bar.tooltip.tooltipText || tooltipWindow.retainedText
    fontFamily: Aranea.Typography.uiFamily
  }
}
