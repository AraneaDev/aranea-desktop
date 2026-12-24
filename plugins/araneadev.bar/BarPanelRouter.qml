// Finds the live widget behind a plugin id, and opens, closes and steps
// through the panels on the bar. A widget has one copy per monitor, so a key
// press has to pick the right one.
import QtQuick
import "BarModel.js" as BarModel

Item {
  id: panels
  visible: false

  // The bar (Bar.qml).
  required property var bar
  // Tab order for the panels in one bar region. Scoped to a single bar surface
  // so tabbing walks the bar the open panel belongs to instead of hopping the
  // panel to another monitor's copy of the same widget.
  function panelNavigationSlots(region, window) {
    var entries = bar.layoutEntries(region)
    var slots = []
    for (let i = 0; i < entries.length; i++) {
      let id = BarModel.entryId(entries[i])
      for (let j = 0; j < bar.moduleSlots.length; j++) {
        let slot = bar.moduleSlots[j]
        if (!slot || slot.region !== region || slot.moduleName !== id)
          continue
        if (window && !bar.sameWindow(bar.slotWindow(slot), window))
          continue
        let item = slot.activeItem
        if (!item || item.visible !== true || slot.visible !== true || slot.width <= 0 || slot.height <= 0)
          continue
        if (typeof item.open !== "function" || typeof item.close !== "function" || item.opened === undefined)
          continue
        slots.push(slot)
        break
      }
    }
    return slots
  }

  // The Nth panel in a bar region, counted the way the bar reads: layout order,
  // and only the panels actually on screen. A widget with no panel (the tray)
  // and one that is hiding itself are passed over, so the number lands on the
  // Nth panel icon the user can see rather than the Nth layout entry.
  // One-based, because it exists for hotkeys; anything else lands on no slot.
  //
  // Counting any bar surface is enough: every monitor lays its bar out from the
  // one layout, and summoning the id routes through pickPanelSlot, which opens
  // the focused monitor's copy whichever surface was counted.
  function panelWidgetIdAt(region, index) {
    var slots = panelNavigationSlots(String(region || ""), null)
    var slot = slots[Math.round(Number(index)) - 1]
    return slot ? String(slot.moduleName || "") : ""
  }

  // Open the next or previous panel in owner's region on the same bar; false when there is none.
  function switchPanelFrom(owner, direction) {
    if (!owner)
      return false

    var currentSlot = null
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (slot && slot.activeItem === owner) {
        currentSlot = slot
        break
      }
    }
    if (!currentSlot)
      return false

    var slots = panelNavigationSlots(currentSlot.region, bar.slotWindow(currentSlot))
    if (slots.length < 2)
      return false

    var currentIndex = -1
    for (let j = 0; j < slots.length; j++) {
      if (slots[j] === currentSlot) {
        currentIndex = j
        break
      }
    }
    if (currentIndex < 0)
      return false

    var step = direction < 0 ? -1 : 1
    var nextSlot = slots[(currentIndex + step + slots.length) % slots.length]
    if (!nextSlot || !nextSlot.activeItem || nextSlot.activeItem === owner)
      return false

    nextSlot.activeItem.open()
    return true
  }

  // Every live instance of a widget id. A bar surface is built per monitor, so
  // a widget that appears once in the layout is still live once per screen.
  function moduleWidgets(pluginId: string): var {
    var id = String(pluginId || "")
    var items = []
    if (!id)
      return items
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (!slot || !slot.activeItem || slot.moduleName !== id)
        continue
      items.push(slot.activeItem)
    }
    return items
  }

  // Name of the screen a slot is on, or "".
  function slotScreenName(slot): string {
    var window = bar.slotWindow(slot)
    return window && window.screen ? String(window.screen.name || "") : ""
  }

  // Resolve the live bar-widget instance for a plugin id (e.g. "omarchy.bluetooth").
  // Only widgets that expose popup open/close methods count; plain indicators
  // (clock, workspaces, tray) return null. Used by shell.summon/toggle so
  // panel hotkeys route through the bar instead of a per-target IPC handler
  // that only reaches whichever per-monitor instance claimed the target.
  function findPanelWidget(pluginId) {
    var id = String(pluginId || "")
    if (!id)
      return null
    var candidates = []
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (!slot || !slot.activeItem)
        continue
      if (slot.moduleName !== id)
        continue
      let item = slot.activeItem
      if (typeof item.open !== "function" || typeof item.close !== "function" || item.opened === undefined)
        continue
      candidates.push({
        slot: slot,
        screenName: slotScreenName(slot),
        opened: item.opened === true
      })
    }
    // One copy per monitor, plus a zero-size placeholder for anchored center
    // modules. See BarModel.pickPanelSlot for which one a hotkey acts on.
    var chosen = BarModel.pickPanelSlot(candidates, bar.focusedScreenName())
    return chosen ? chosen.activeItem : null
  }

  // Only these former standalone controls are hosted by the unified clock.
  function clockSectionForPlugin(pluginId: string): string {
    if (pluginId === "araneadev.weather" || pluginId === "omarchy.weather")
      return "weather"
    if (pluginId === "araneadev.worldclock" || pluginId === "omarchy.elsewhen")
      return "worldclock"
    return ""
  }

  // Native and cloned spellings name the same configured standalone page.
  function findStandalonePanelWidget(pluginId: string): var {
    var item = findPanelWidget(pluginId)
    if (item)
      return item
    var section = clockSectionForPlugin(pluginId)
    if (section === "weather")
      return findPanelWidget(pluginId === "omarchy.weather" ? "araneadev.weather" : "omarchy.weather")
    if (section === "worldclock")
      return findPanelWidget(pluginId === "omarchy.elsewhen" ? "araneadev.worldclock" : "omarchy.elsewhen")
    return null
  }

  // Matching open sections win for hide/toggle; other pages do not steal focus.
  function findClockSectionWidget(section: string): var {
    if (!section)
      return null
    var candidates = []
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (!slot || slot.moduleName !== "araneadev.clock" || !slot.activeItem)
        continue
      let item = slot.activeItem
      if (typeof item.openSection !== "function" || typeof item.isSectionOpen !== "function" || typeof item.close !== "function")
        continue
      candidates.push({
        slot: slot,
        screenName: slotScreenName(slot),
        opened: item.isSectionOpen(section)
      })
    }
    var chosen = BarModel.pickPanelSlot(candidates, bar.focusedScreenName())
    return chosen ? chosen.activeItem : null
  }

  // Open an exact standalone widget first, otherwise its focused Clock section.
  function summonBarWidget(pluginId) {
    var item = findStandalonePanelWidget(String(pluginId || ""))
    if (item && typeof item.open === "function") {
      item.open()
      return true
    }
    var section = clockSectionForPlugin(String(pluginId || ""))
    var clock = findClockSectionWidget(section)
    if (!clock)
      return false
    clock.openSection(section)
    return true
  }

  // Hide only the requested section, leaving a different Clock page untouched.
  function hideBarWidget(pluginId) {
    var item = findStandalonePanelWidget(String(pluginId || ""))
    if (item && typeof item.close === "function") {
      item.close()
      return true
    }
    var section = clockSectionForPlugin(String(pluginId || ""))
    var clock = findClockSectionWidget(section)
    if (!clock)
      return false
    if (clock.isSectionOpen(section))
      clock.close()
    return true
  }

  // A different open Clock page counts as closed for the requested alias.
  function isBarWidgetOpen(pluginId: string): bool {
    var item = findStandalonePanelWidget(String(pluginId || ""))
    if (item)
      return item.opened === true
    var section = clockSectionForPlugin(pluginId)
    var clock = findClockSectionWidget(section)
    return !!clock && clock.isSectionOpen(section)
  }
}
