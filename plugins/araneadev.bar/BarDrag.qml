// Dragging on the bar: moving a widget to another place, and moving the whole
// bar to another screen edge. The slot and the center gesture area feed it,
// the two ghost windows draw it, and drops are saved in shell.json.
import QtQuick
import qs.Commons
import "BarModel.js" as BarModel

Item {
  id: drag
  visible: false

  // The bar (Bar.qml).
  required property var bar
  // Module slot being dragged to reorder, or null.
  property var barDragSource: null
  // Slot the dragged module would drop next to, or null.
  property var barDragTarget: null
  // Screen rectangle of the drop marker ({x, y, width, height}), or null.
  property var barDragTargetGeometry: null
  // True when the drop lands after barDragTarget rather than before it.
  property bool barDragAfter: false
  // Bar window the drag started in.
  property var barDragWindow: null
  // Screen of barDragWindow; the drag ghost only shows there.
  property var barDragScreen: null
  // Grabbed image of the dragged widget, drawn as the drag ghost.
  property url barDragImageUrl: ""
  // Pointer x of the drag in bar-window scene coordinates.
  property real barDragSceneX: 0
  // Pointer y of the drag in bar-window scene coordinates.
  property real barDragSceneY: 0
  // Pointer x of the drag in screen coordinates.
  property real barDragScreenX: 0
  // Pointer y of the drag in screen coordinates.
  property real barDragScreenY: 0
  // Press x inside the dragged slot, so the ghost stays under the grab point.
  property real barDragOffsetX: 0
  // Press y inside the dragged slot, so the ghost stays under the grab point.
  property real barDragOffsetY: 0
  // True while the whole bar is being dragged to another screen edge.
  property bool barMoveActive: false
  // Edge the bar would move to if the move gesture ended now.
  property string barMoveCandidate: ""
  // Bar window the move gesture started in.
  property var barMoveWindow: null
  // Screen of barMoveWindow; the edge preview only shows there.
  property var barMoveScreen: null
  // Reset all module-drag state.
  function clearBarDrag(): void {
    barDragSource = null
    barDragWindow = null
    barDragScreen = null
    barDragImageUrl = ""
    barDragTarget = null
    barDragTargetGeometry = null
    barDragAfter = false
    barDragSceneX = 0
    barDragSceneY = 0
    barDragScreenX = 0
    barDragScreenY = 0
    barDragOffsetX = 0
    barDragOffsetY = 0
  }

  // Map a scene point in a bar window to screen coordinates, offsetting bottom and right bars.
  function windowScreenPoint(scenePoint, window) {
    var x = scenePoint ? scenePoint.x : 0
    var y = scenePoint ? scenePoint.y : 0
    if (!window || !window.screen)
      return {
        x: x,
        y: y
      }

    if (bar.position === "bottom")
      y += Math.max(0, window.screen.height - window.height)
    else if (bar.position === "right")
      x += Math.max(0, window.screen.width - window.width)

    return {
      x: x,
      y: y
    }
  }

  // windowScreenPoint for the window the current drag started in.
  function barDragScreenPoint(scenePoint) {
    return windowScreenPoint(scenePoint, barDragWindow)
  }

  // Screen rectangle of the thin drop marker before or after slot; null if it cannot be mapped.
  function dropMarkerRect(slot, after) {
    if (!slot)
      return null

    try {
      let slotPoint = slot.mapToItem(null, 0, 0)
      let screenPoint = barDragScreenPoint(slotPoint)
      let thickness = Style.spacing.xs
      if (bar.vertical) {
        return {
          x: screenPoint.x,
          y: screenPoint.y + (after ? slot.height : 0) - thickness / 2,
          width: slot.width,
          height: thickness
        }
      }

      return {
        x: screenPoint.x + (after ? slot.width : 0) - thickness / 2,
        y: screenPoint.y,
        width: thickness,
        height: slot.height
      }
    } catch (e) {
      return null
    }
  }

  // Grab the dragged slot's widget to an image for the drag ghost.
  function captureBarDragGhost(slot) {
    var item = slot && slot.activeItem ? slot.activeItem : null
    barDragImageUrl = ""
    if (!item || typeof item.grabToImage !== "function")
      return
    var grabWidth = Math.max(1, Math.ceil(item.width || item.implicitWidth || slot.width || 1))
    var grabHeight = Math.max(1, Math.ceil(item.height || item.implicitHeight || slot.height || 1))
    item.grabToImage(function (result) {
      if (drag.barDragSource !== slot || !result || !result.url)
        return
      drag.barDragImageUrl = result.url
    }, Qt.size(grabWidth, grabHeight))
  }

  // Persist moving source's module before beforeName in toRegion via shell.json; true if it moved.
  function dropBarModule(source, toRegion, beforeName) {
    if (!source || !source.region || !source.moduleName || !toRegion)
      return false
    if (source.region === toRegion && source.moduleName === beforeName)
      return false
    if (!bar.shell || typeof bar.shell.mutateShellConfig !== "function")
      return false

    var changed = false
    bar.shell.mutateShellConfig(function (config) {
      changed = BarModel.moveModuleInConfig(config, source.region, source.moduleName, toRegion, beforeName)
    })
    return changed
  }

  // Nearest drop slot and side for a scene point on the drag's bar; null outside that bar.
  function moduleDropAtScene(scenePoint, sourceSlot) {
    var sourceWindow = bar.slotWindow(sourceSlot) || drag.barDragWindow
    if (sourceWindow && sourceWindow.contentItem) {
      let barPoint = sourceWindow.contentItem.mapFromItem(null, scenePoint.x, scenePoint.y)
      if (barPoint.x < 0 || barPoint.x > sourceWindow.contentItem.width || barPoint.y < 0 || barPoint.y > sourceWindow.contentItem.height)
        return null
    }

    var candidates = []
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (!slot || slot === sourceSlot || !slot.visible || slot.width <= 0 || slot.height <= 0)
        continue
      if (sourceWindow && !bar.sameWindow(bar.slotWindow(slot), sourceWindow))
        continue
      let slotPoint = {
        x: slot.x,
        y: slot.y
      }
      try {
        slotPoint = slot.mapToItem(null, 0, 0)
      } catch (e) {}

      candidates.push({
        slot: slot,
        x: slotPoint.x,
        y: slotPoint.y,
        width: slot.width,
        height: slot.height
      })
    }

    return BarModel.nearestDropTarget(candidates, scenePoint, bar.vertical)
  }

  // A visible slot of module name in region on the drag's bar, excluding sourceSlot; null if none.
  function visibleModuleSlot(region, name, sourceSlot) {
    var sourceWindow = bar.slotWindow(sourceSlot) || drag.barDragWindow
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (!slot || slot === sourceSlot || slot.region !== region || slot.moduleName !== name || !slot.visible || slot.width <= 0 || slot.height <= 0)
        continue
      if (sourceWindow && !bar.sameWindow(bar.slotWindow(slot), sourceWindow))
        continue
      return slot
    }

    return null
  }

  // Id of the first visible module after afterName in region, or "".
  function nextVisibleModuleName(region, afterName, sourceSlot) {
    var entries = bar.layoutEntries(region)
    var found = false
    for (let i = 0; i < entries.length; i++) {
      let name = BarModel.entryId(entries[i])
      if (!found) {
        found = name === afterName
        continue
      }

      if (visibleModuleSlot(region, name, sourceSlot))
        return name
    }

    return ""
  }

  // Drop the dragged slot before, or after, targetSlot; true if the layout changed.
  function dropBarModuleAtTarget(sourceSlot, targetSlot, afterTarget) {
    if (!sourceSlot || !targetSlot)
      return false

    var beforeName = afterTarget ? nextVisibleModuleName(targetSlot.region, targetSlot.moduleName, sourceSlot) : targetSlot.moduleName
    return dropBarModule(sourceSlot, targetSlot.region, beforeName)
  }

  // Start the bar-move gesture from a window, with the current edge as candidate.
  function beginBarMove(window) {
    barMoveWindow = window
    barMoveScreen = window ? window.screen : null
    barMoveCandidate = bar.position
    barMoveActive = true
  }

  // Update the move candidate to the screen edge nearest screenPoint.
  function updateBarMove(screenPoint) {
    if (!barMoveActive || !barMoveScreen)
      return
    barMoveCandidate = BarModel.nearestScreenEdge(screenPoint, barMoveScreen)
  }

  // Reset the bar-move gesture state.
  function clearBarMove(): void {
    barMoveActive = false
    barMoveCandidate = ""
    barMoveWindow = null
    barMoveScreen = null
  }

  // End the move gesture and move the bar if the candidate edge differs.
  function finishBarMove() {
    var edge = barMoveCandidate
    if (!barMoveActive || !edge || edge === bar.position) {
      clearBarMove()
      return
    }

    clearBarMove()
    setBarPosition(edge)
  }

  // Persist a new bar position to shell.json, or set it locally when there is no shell.
  function setBarPosition(value) {
    var next = BarModel.normalizePosition(value)
    if (bar.shell && typeof bar.shell.mutateShellConfig === "function") {
      bar.shell.mutateShellConfig(function (config) {
        if (!Util.isPlainObject(config.bar))
          config.bar = {}
        config.bar.position = next
      })
    } else {
      bar.position = next
    }
  }
}
