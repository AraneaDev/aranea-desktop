// When the bar's tooltip shows: after a short rest on a widget, at once when
// the pointer comes from another tooltip, and gone when it leaves.
// BarTooltipWindow.qml draws it.
import QtQuick

Item {
  id: tooltip
  visible: false

  // Item whose tooltip is armed or shown.
  property var tooltipTarget: null
  // Item waiting for the deferred hover check in showTooltip.
  property var pendingTooltipTarget: null
  // Text of the armed or shown tooltip.
  property string tooltipText: ""
  // Text waiting for the deferred hover check in showTooltip.
  property string pendingTooltipText: ""
  // True once the tooltip delay has passed with the target still hovered.
  property bool tooltipShown: false
  // Counter that invalidates deferred tooltip requests superseded by a newer show or hide.
  property int tooltipRequest: 0
  // Whether target is visible and reports its tooltip area hovered.
  function targetTooltipHovered(target) {
    return !!target && target.visible !== false && target.opacity !== 0 && target.tooltipHovered === true
  }

  // Stop the tooltip timer and clear the pending and shown tooltip.
  function clearTooltip(): void {
    tooltipTimer.stop()
    if (tooltipShown)
      tooltipWarmTimer.restart()
    pendingTooltipTarget = null
    pendingTooltipText = ""
    tooltipTarget = null
    tooltipText = ""
    tooltipShown = false
  }

  // Arm a tooltip for target: checked after a deferred call, shown after tooltipTimer if still hovered.
  function showTooltip(target, text) {
    var warm = tooltipShown || tooltipWarmTimer.running
    clearTooltip()

    if (!targetTooltipHovered(target) || !text) {
      tooltipRequest += 1
      return
    }

    var request = tooltipRequest + 1
    tooltipRequest = request
    pendingTooltipTarget = target
    pendingTooltipText = text

    Qt.callLater(function () {
      if (request !== tooltipRequest)
        return
      if (!targetTooltipHovered(pendingTooltipTarget)) {
        clearTooltip()
        return
      }
      tooltipTarget = pendingTooltipTarget
      tooltipText = pendingTooltipText
      pendingTooltipTarget = null
      pendingTooltipText = ""
      if (warm)
        tooltipShown = true
      else
        tooltipTimer.restart()
    })
  }

  // Hide the tooltip if it belongs to target, cancelling pending requests.
  function hideTooltip(target) {
    if (tooltipTarget !== target && pendingTooltipTarget !== target)
      return
    tooltipRequest += 1
    clearTooltip()
  }

  Timer {
    id: tooltipTimer
    interval: 400
    onTriggered: {
      if (tooltip.targetTooltipHovered(tooltip.tooltipTarget))
        tooltip.tooltipShown = true
      else
        tooltip.clearTooltip()
    }
  }

  // Keep adjacent tooltip targets warm across their leave/enter event gap.
  Timer {
    id: tooltipWarmTimer
    interval: 400
  }

  Timer {
    interval: 100
    running: tooltip.tooltipShown
    repeat: true
    onTriggered: if (!tooltip.targetTooltipHovered(tooltip.tooltipTarget))
      tooltip.hideTooltip(tooltip.tooltipTarget)
  }
}
