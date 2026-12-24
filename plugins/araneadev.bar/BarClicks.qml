// Clicks on the bar: the clickable parts widgets register, and which one a
// press in a module slot lands on.
import QtQuick

Item {
  id: clicks
  visible: false

  // Registered clickable widget parts, checked newest-first by moduleClickTargetAt.
  property var clickTargets: []
  // Add a clickable item to clickTargets (ignored if null or already there).
  function registerClickTarget(target) {
    if (!target || clickTargets.indexOf(target) !== -1)
      return
    var next = clickTargets.slice()
    next.push(target)
    clickTargets = next
  }

  // Remove an item from clickTargets.
  function unregisterClickTarget(target) {
    var next = clickTargets.filter(function (item) {
      return item !== target
    })
    clickTargets = next
  }

  // Whether target is visible, interactive and has a triggerPress method.
  function moduleTargetClickable(target) {
    return target && target.visible !== false && target.opacity !== 0 && target.interactive !== false && target.pressable !== false && target.concealed !== true && typeof target.triggerPress === "function"
  }

  // Match native hit testing: a target must belong to this slot, and the
  // point must be inside the target and every clipping ancestor.
  function moduleTargetContainsPoint(slot, target, localX, localY) {
    let item = target
    for (; item && item !== slot; item = item.parent) {
      if (item.visible === false || item.opacity === 0)
        return false
      if (item === target || item.clip) {
        let point = slot.mapToItem(item, localX, localY)
        if (point.x < 0 || point.x >= item.width || point.y < 0 || point.y >= item.height)
          return false
      }
    }
    return item === slot
  }

  // Topmost click target under a point in slot, else the slot's widget if clickable; null if none.
  function moduleClickTargetAt(slot, localX, localY) {
    for (let i = clickTargets.length - 1; i >= 0; i--) {
      let target = clickTargets[i]
      if (!moduleTargetClickable(target))
        continue
      try {
        if (moduleTargetContainsPoint(slot, target, localX, localY))
          return target
      } catch (e) {
        continue
      }
    }

    if (moduleTargetClickable(slot.activeItem))
      return slot.activeItem
    return null
  }

  // Trigger a press on the click target under a point in slot; false if there is none.
  function pressModuleClickTarget(slot, button, localX, localY) {
    var target = moduleClickTargetAt(slot, localX, localY)
    if (!target)
      return false

    target.triggerPress(button)
    return true
  }
}
