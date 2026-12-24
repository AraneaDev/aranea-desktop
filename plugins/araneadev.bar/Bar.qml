// Aranea bar: the araneadev.bar plugin's `bar` entry point (manifest.json),
// loaded by the omarchy-shell host in place of the stock omarchy.bar. Builds
// one bar surface per monitor from the host's barConfig (showing exactly the
// configured layout). It holds the state and the calls Omarchy relies on;
// BarTooltip, BarClicks, BarDrag, BarPanelRouter and BarPluginApis do the work
// and BarWindow, BarDragGhost and BarMoveGhost draw it.
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea
import "BarModel.js" as BarModel

Item {
  id: root

  // The omarchy-shell host injects omarchyPath from OMARCHY_PATH.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  // Injected by the host shell so bar slots can resolve enabled widgets.
  property var barWidgetRegistry: fallbackBarWidgetRegistry
  // Read-only registry view for third-party full bars; the built-in bar does
  // not otherwise need it, but declaring it keeps clone construction atomic.
  property var pluginRegistry: null
  // Injected by the host shell every time shell.json is reloaded. Holds the
  // `bar:` subtree: position, centerAnchor, layout. The host owns file IO;
  // the bar just renders whatever it's handed. The bar font follows the
  // OS-level fontconfig monospace binding; it is not stored in shell.json.
  property var barConfig: ({})

  // Injected by the host shell. Used for shell-wide actions such as opening
  // settings and persisting inline widget state.
  property var shell: null
  // Whether the session is locked, for bar widgets that pause while it is.
  readonly property bool sessionLocked: !!(root.shell && root.shell.sessionLocked)
  // Manifest for the active bar option. Present for custom bars and useful for
  // diagnostics; the built-in bar does not otherwise need it.
  property var manifest: null
  QtObject {
    id: fallbackBarWidgetRegistry
    property var widgets: ({})
    property int revision: 0
    function metadataFor(id) {
      return null
    }
  }

  // Mirrors the on-disk `bar-off` flag so the user can hide the bar without
  // killing the entire shell. Hidden panels stay mapped but park off-screen
  // without an exclusion zone; updated by the FileView watcher further down.
  property bool barHidden: false
  // User home directory, from $HOME.
  property string home: Quickshell.env("HOME")
  // Omarchy config directory (~/.config/omarchy); custom QML modules live in its bar/modules/.
  property string omarchyConfigDir: home + "/.config/omarchy"
  // Config used when barConfig is not an object: top, transparent, clock as center anchor, empty layout.
  property var fallbackBarConfig: ({
      position: "top",
      transparent: true,
      centerAnchor: "omarchy.clock",
      layout: {
        left: [],
        center: [],
        right: []
      }
    })

  // Normalized, tray-pinned layout ({left, center, right}) the module lists are built from.
  property var layoutConfig: fallbackBarConfig.layout

  // Canonical id of the center module the center section is anchored on ("" for none).
  property string centerAnchor: ""
  // Whether transparency was requested; the surface follows it, the foreground refines it.
  property alias requestedTransparent: foregroundController.requestedTransparent
  // True once the contrast probe returned a foreground color to use over the wallpaper.
  property alias useTransparentForeground: foregroundController.useTransparentForeground
  // Whether the bar surface is drawn transparent right now.
  property alias transparent: foregroundController.transparent
  // One bar surface exists per monitor and each reports into this count, so a
  // pointer crossing from one monitor's bar to another's stays counted however
  // the enter and leave interleave. A single shared bool would be left false by
  // whichever event landed last.
  property int barHoverCount: 0
  // True while the pointer is over any bar, widgets included.
  readonly property bool barHovered: barHoverCount > 0
  // Whether hidden indicators show: from the pointer reaching any bar until it leaves every bar.
  property bool centerSectionRevealHeld: false
  // Set by widgets (via their plugin API) to stop hover from revealing the center section.
  property bool centerHoverRevealSuppressed: false
  // Bumped on every structural layout change so layoutEntries re-evaluates.
  property int barConfigSerial: 0
  // Screen edge the bar sits on: top, bottom, left or right.
  property string position: "top"
  // Resolves through fontconfig at paint time (Style.font.family defaults
  // to "monospace"), so changing the system font (via `omarchy-font-set`)
  // updates the bar without a reload.
  property string fontFamily: Style.font.family
  // Bound to the central Color singleton so the bar tracks shell.toml's
  // [bar] section. Property names kept for the rest of this file's bindings.
  property color themeForeground: Commons.Color.bar.text
  // Contrast color passed to omarchy-bar-text-color as the alternative foreground.
  property color themeContrastForeground: Commons.Color.background
  // Foreground picked by the contrast probe for the transparent bar.
  property alias transparentForeground: foregroundController.transparentForeground
  // Theme foreground for widgets, independent of the transparency probe.
  property color foreground: themeForeground
  // Foreground actually used on the bar. The Straylight slab keeps the bar
  // dark enough over any wallpaper, so it is always the theme's; the probe
  // (transparentForeground) is still exposed for anything that reads it.
  property color barForeground: themeForeground
  // Turned off briefly so a foreground switch jumps instead of animating.
  property alias foregroundAnimationEnabled: foregroundController.foregroundAnimationEnabled
  // Whether Aranea motion is on (shared Aranea.MotionState preference).
  property bool motionEnabled: Aranea.MotionState.motionEnabled
  // Bar background color, from the Color singleton.
  property color background: Commons.Color.bar.background
  // Accent color for urgent or active states, from the Color singleton.
  property color urgent: Commons.Color.bar.active
  Behavior on barForeground {
    enabled: root.motionEnabled && root.foregroundAnimationEnabled
    ColorAnimation {
      duration: 420
      easing.type: Easing.InOutCubic
    }
  }

  Behavior on background {
    enabled: root.motionEnabled
    ColorAnimation {
      duration: 420
      easing.type: Easing.InOutCubic
    }
  }

  Behavior on urgent {
    enabled: root.motionEnabled
    ColorAnimation {
      duration: 420
      easing.type: Easing.InOutCubic
    }
  }

  // The widget whose popup is open; only one at a time across the bar.
  property var activePopout: null
  // Every live module slot on every monitor's bar.
  property var moduleSlots: []
  // Clickable widget parts, for Omarchy's panels.
  readonly property alias clickTargets: clickRouter.clickTargets
  // Text of the armed or shown tooltip.
  readonly property alias tooltipText: tooltipState.tooltipText
  // Whether the tooltip shows.
  readonly property alias tooltipShown: tooltipState.tooltipShown
  // The tooltip's timing and target.
  readonly property alias tooltip: tooltipState
  // Click routing.
  readonly property alias clicks: clickRouter
  // Widget and bar dragging.
  readonly property alias drag: dragState
  // Live widgets by plugin id.
  readonly property alias panels: panelRouter
  // The bar as plugins see it.
  readonly property alias pluginApis: pluginApiHost

  BarTooltip {
    id: tooltipState
  }
  BarClicks {
    id: clickRouter
  }
  BarDrag {
    id: dragState
    bar: root
  }
  BarPanelRouter {
    id: panelRouter
    bar: root
  }
  BarPluginApis {
    id: pluginApiHost
    bar: root
  }
  Component.onDestruction: pluginApiHost.releaseAll()

  // The calls below are the bar's contract with Omarchy's shell and widgets.

  // Shows a tooltip for target once the pointer rests on it.
  function showTooltip(target, text) {
    tooltipState.showTooltip(target, text)
  }

  // Hides the tooltip if it belongs to target.
  function hideTooltip(target) {
    tooltipState.hideTooltip(target)
  }

  // Adds a clickable widget part.
  // Omarchy's status icons only fade when off; here they also light up mint
  // when on. One that already picks its own colour (a warning) keeps it.
  function registerClickTarget(target) {
    if (target && "indicatorHost" in target && target.useActiveColor === false)
      target.useActiveColor = true
    clickRouter.registerClickTarget(target)
  }

  // Removes a clickable widget part.
  function unregisterClickTarget(target) {
    clickRouter.unregisterClickTarget(target)
  }

  // Opens the next or previous panel in owner's section; false without one.
  function switchPanelFrom(owner, direction) {
    return panelRouter.switchPanelFrom(owner, direction)
  }

  // Id of the Nth panel shown in a section, "" without one.
  function panelWidgetIdAt(region, index) {
    return panelRouter.panelWidgetIdAt(region, index)
  }

  // Every live copy of a widget, one per monitor.
  function moduleWidgets(pluginId: string): var {
    return panelRouter.moduleWidgets(pluginId)
  }

  // The live widget with a panel for a plugin id, or null.
  function findPanelWidget(pluginId) {
    return panelRouter.findPanelWidget(pluginId)
  }

  // Opens a plugin's panel; false when the bar has none.
  function summonBarWidget(pluginId) {
    return panelRouter.summonBarWidget(pluginId)
  }

  // Closes a plugin's panel; false when the bar has none.
  function hideBarWidget(pluginId) {
    return panelRouter.hideBarWidget(pluginId)
  }

  // Whether a plugin's panel is open.
  function isBarWidgetOpen(pluginId: string): bool {
    return panelRouter.isBarWidgetOpen(pluginId)
  }

  // The bar API for a plugin, or null for an empty id.
  function pluginBarApiFor(pluginId, moduleName, registered) {
    return pluginApiHost.pluginBarApiFor(pluginId, moduleName, registered)
  }

  // Add a module slot to moduleSlots (ignored if null or already there).
  function registerModuleSlot(slot) {
    if (!slot || moduleSlots.indexOf(slot) !== -1)
      return
    var next = moduleSlots.slice()
    next.push(slot)
    moduleSlots = next
  }

  // Remove a module slot from moduleSlots.
  function unregisterModuleSlot(slot) {
    var next = moduleSlots.filter(function (item) {
      return item !== slot
    })
    moduleSlots = next
  }

  // Scene geometry and visibility of every live slot, for the shell's debug IPC.
  function debugBarGeometry() {
    var out = []
    for (let i = 0; i < moduleSlots.length; i++) {
      let slot = moduleSlots[i]
      if (!slot || !slot.activeItem)
        continue
      let point = {
        x: slot.x,
        y: slot.y
      }
      try {
        point = slot.mapToItem(null, 0, 0)
      } catch (e) {}
      out.push({
        id: slot.moduleName,
        section: slot.region,
        x: Math.round(point.x),
        y: Math.round(point.y),
        width: Math.round(slot.width),
        height: Math.round(slot.height),
        visible: slot.visible === true && slot.width > 0 && slot.height > 0,
        itemVisible: slot.activeItem.visible === true,
        itemWidth: Math.round(slot.activeItem.implicitWidth || 0),
        itemHeight: Math.round(slot.activeItem.implicitHeight || 0)
      })
    }
    return out
  }

  // The Quickshell window an item lives in, or null.
  function targetWindow(target) {
    return target && target.QsWindow ? target.QsWindow.window : null
  }

  // Whether target lives in the given window.
  function targetBelongsToWindow(target, window) {
    return !!target && !!window && targetWindow(target) === window
  }

  // Window of a slot, via its active item first.
  function slotWindow(slot) {
    if (!slot)
      return null
    return targetWindow(slot.activeItem) || targetWindow(slot)
  }

  // Whether two windows are the same, or sit on the same named screen.
  function sameWindow(left, right) {
    if (!left || !right)
      return false
    if (left === right)
      return true
    return !!left.screen && !!right.screen && !!left.screen.name && !!right.screen.name && left.screen.name === right.screen.name
  }

  // The output Hyprland has focused, which is where a keyboard-summoned panel
  // belongs. Empty until Hyprland reports one, which leaves panel routing on
  // its per-monitor fallback rather than guessing at an output.
  function focusedScreenName(): string {
    var monitor = Hyprland.focusedMonitor
    return monitor ? String(monitor.name || "") : ""
  }

  // Make owner the active popout, closing the previous one first.
  function requestPopout(owner) {
    if (activePopout === owner)
      return
    if (activePopout) {
      if ("closeForPopoutSwitch" in activePopout)
        activePopout.closeForPopoutSwitch()
      else if ("close" in activePopout)
        activePopout.close()
    }
    activePopout = owner
  }

  // Close every open dropdown; Omarchy's shell calls this to clear overlays
  // when all windows are closed.
  function closePopouts() {
    var popouts = activePopout ? [activePopout] : []
    for (let i = 0; i < moduleSlots.length; i++) {
      let widget = moduleSlots[i] ? moduleSlots[i].activeItem : null
      if (widget && widget.opened === true && popouts.indexOf(widget) === -1)
        popouts.push(widget)
    }
    for (let j = 0; j < popouts.length; j++) {
      try {
        if (typeof popouts[j].close === "function")
          popouts[j].close()
      } catch (error) {
        console.warn("bar popout close() threw:", error)
      }
    }
  }

  // Clear the active popout if owner holds it.
  function releasePopout(owner) {
    if (activePopout === owner)
      activePopout = null
  }

  // True for a left or right bar.
  readonly property bool vertical: position === "left" || position === "right"
  // Bar thickness from Style, per orientation.
  readonly property int barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
  // Gap between the screen edge and the floating Straylight slab.
  readonly property real slabInset: Aranea.Straylight.barInset
  // Thickness of the bar's layer surface: the slab plus its inset, so the
  // exclusive zone keeps windows clear of the gap too.
  readonly property int surfaceSize: Math.round(barSize + slabInset)
  // The bar's full thickness on each screen, by screen name, for the shell's
  // plugin bar state (Omarchy's own bar reports its notch floor here).
  readonly property var screenBarSizes: {
    var sizes = ({})
    var screens = Quickshell.screens || []
    for (let i = 0; i < screens.length; i++)
      sizes[screens[i].name] = root.surfaceSize
    return sizes
  }

  // The bar's full thickness on SCREENNAME, for panels that clear the bar.
  function barSizeFor(screenName) {
    return root.surfaceSize
  }

  // Glass slab when the bar is transparent, the solid smoked slab otherwise.
  readonly property bool slabGlass: transparent
  // Apply tray-pinning on top of the shared layout normalization so the
  // bar host and scriptable config helpers can't drift on entry shape.
  function normalizeLayout(layout): var {
    var normalized = Util.normalizeLayout(Util.isPlainObject(layout) ? layout : fallbackBarConfig.layout)
    return {
      // The tray drawer reveals inward, so it sits at the section's inner
      // edge: its reserved space is then next to the bar center.
      left: BarModel.pinTrayToInner(normalized.left, "left"),
      center: BarModel.pinTrayToInner(normalized.center, "center"),
      right: BarModel.pinTrayToInner(normalized.right, "right")
    }
  }

  // Apply barConfig: position, transparency, center anchor and layout (patched in place when only settings changed).
  function applyBarConfig(): void {
    var config = Util.isPlainObject(barConfig) ? barConfig : fallbackBarConfig

    position = BarModel.normalizePosition(config.position)
    // Aranea is glass by default; `bar.transparent: false` gives the opaque bar.
    setRequestedTransparency(BarModel.barTransparent(config))
    centerAnchor = Util.canonicalWidgetId(config.centerAnchor || "")

    // layoutEntries feeds plain JS arrays to the module Repeaters, and QML
    // cannot diff those: reassigning layoutConfig rebuilds every widget on
    // every monitor. When a shell.json write only changed inline widget
    // settings, patch the live layout and running widgets in place instead.
    var next = normalizeLayout(config.layout)
    var delta = BarModel.inlineSettingsDelta(layoutConfig, next)
    if (delta) {
      applySettingsDelta(delta)
      return
    }
    layoutConfig = next
    barConfigSerial++
  }

  // Write settings-only changes into layoutConfig and push the new settings to matching live widgets.
  function applySettingsDelta(delta) {
    for (let i = 0; i < delta.length; i++) {
      let change = delta[i]
      layoutConfig[change.region][change.index] = change.entry
      let settings = entrySettings(change.entry)
      for (let s = 0; s < moduleSlots.length; s++) {
        let slot = moduleSlots[s]
        if (!slot || slot.region !== change.region || slot.moduleName !== entryId(change.entry))
          continue
        let item = slot.activeItem
        if (item && "settings" in item)
          item.settings = settings
      }
    }
  }

  onBarConfigChanged: applyBarConfig()
  // The configured entries of one region, as a copy (the bar shows exactly
  // what shell.json lists); re-evaluated whenever barConfigSerial changes.
  function layoutEntries(region) {
    var serial = barConfigSerial
    var entries = layoutConfig ? layoutConfig[region] : null
    return Array.isArray(entries) ? entries.slice() : []
  }

  // Relay native grant/expiry events only to the standalone toggle on this output.
  function refreshPasswordlessSudoForSlot(sourceSlot) {
    if (!sourceSlot || !sourceSlot.registered || !sourceSlot.firstParty || sourceSlot.moduleName !== "omarchy.indicators")
      return
    var sourceWindow = root.slotWindow(sourceSlot)
    if (!sourceWindow)
      return
    for (let i = 0; i < root.moduleSlots.length; i++) {
      let slot = root.moduleSlots[i]
      if (!slot || !slot.registered || slot.moduleName !== "araneadev.sudo" || !slot.activeItem)
        continue
      if (root.sameWindow(sourceWindow, root.slotWindow(slot)) && typeof slot.activeItem.refresh === "function")
        slot.activeItem.refresh()
    }
  }

  // Wrapper around BarModel.entrySettings.
  function entrySettings(entry) {
    return BarModel.entrySettings(entry)
  }

  // Wrapper around BarModel.entryId.
  function entryId(entry): string {
    return BarModel.entryId(entry)
  }

  // Wrapper around Util.canonicalWidgetId (maps legacy module names to plugin ids).
  function canonicalWidgetId(name): string {
    return Util.canonicalWidgetId(name)
  }

  // Wrapper around BarModel.customModuleType.
  function customModuleType(entry): string {
    return BarModel.customModuleType(entry)
  }

  // file:// URL of a custom QML module's source, or "".
  function customModuleSource(entry): string {
    var source = BarModel.customModulePath(entry, home, omarchyConfigDir)
    return source ? Util.fileUrl(source) : ""
  }

  Component.onCompleted: applyBarConfig()
  // Count a bar surface's pointer enter or leave. Hovering any part of the bar
  // reveals the hidden indicators; they collapse only once no bar is hovered,
  // so moving between widgets never resizes the center section.
  function setBarHovered(hovered) {
    barHoverCount = Math.max(0, barHoverCount + (hovered ? 1 : -1))
    if (barHovered) {
      centerSectionRevealTimer.stop()
      centerSectionRevealHeld = true
    } else {
      centerSectionRevealTimer.restart()
    }
  }

  // Set centerHoverRevealSuppressed.
  function setCenterHoverRevealSuppressed(value) {
    centerHoverRevealSuppressed = !!value
  }

  // Omarchy's Indicators reveal their hidden icons only on their own hover
  // (hoverRevealHeld). Hold them open as one more hovered item, keyed by this
  // bar: their area hover is a single flag that their own hover zone clears
  // whenever the pointer crosses from the zone to an icon or a neighbour.
  function syncIndicatorReveal() {
    var reveal = root.centerSectionRevealHeld && !root.centerHoverRevealSuppressed
    var items = panelRouter.moduleWidgets("omarchy.indicators")
    for (let i = 0; i < items.length; i++) {
      let item = items[i]
      if (item && "hoverRevealHeld" in item && typeof item.setIndicatorItemHovered === "function")
        item.setIndicatorItemHovered(reveal, root)
    }
  }

  onCenterSectionRevealHeldChanged: syncIndicatorReveal()
  onCenterHoverRevealSuppressedChanged: syncIndicatorReveal()
  Timer {
    id: centerSectionRevealTimer
    interval: 120
    // Collapse only: a pointer that dipped off the bar and came back keeps the reveal.
    onTriggered: if (!root.barHovered)
      root.centerSectionRevealHeld = false
  }

  // Run a shell command detached; anything but a non-empty string is ignored.
  function run(command): void {
    if (typeof command !== "string" || !command.trim())
      return
    Util.execDetached(command)
  }

  // Flip bar.transparent in shell.json (or locally with no shell); called by the shell's IPC.
  function toggleTransparency(): void {
    var nextTransparent = !(root.requestedTransparent === true)
    if (root.shell && typeof root.shell.mutateShellConfig === "function") {
      root.shell.mutateShellConfig(function (config) {
        if (!Util.isPlainObject(config.bar))
          config.bar = {}
        config.bar.transparent = nextTransparent
      })
    } else {
      root.setRequestedTransparency(nextTransparent)
    }
  }

  // Re-applies the Straylight blur after Hyprland reloads its config.
  GlassKeeper {
    objectName: "glassKeeper"
    runner: function (command) {
      root.run(command)
    }
  }

  // Persistent contrast ownership is independent of bar surfaces and visibility.
  BarForegroundController {
    id: foregroundController
    position: root.position
    barSize: root.barSize
    themeForeground: root.themeForeground
    themeContrastForeground: root.themeContrastForeground
  }

  // Request transparency synchronously; the controller refines foreground later.
  function setRequestedTransparency(value: bool): void {
    foregroundController.setRequestedTransparency(value)
  }

  // Presence of the `bar-off` flag = bar hidden. Watching the parent toggles
  // directory because FileView can't observe a file that doesn't exist yet,
  // and the flag is created/removed by `omarchy-toggle-bar`.
  Process {
    id: barHiddenProbe
    running: true
    command: ["bash", "-c", "[[ -f $HOME/.local/state/omarchy/toggles/bar-off ]] && echo yes || echo no"]
    stdout: SplitParser {
      onRead: function (line) {
        root.barHidden = String(line).trim() === "yes"
      }
    }
  }

  FileView {
    path: root.home + "/.local/state/omarchy/toggles"
    watchChanges: true
    printErrors: false
    onFileChanged: barHiddenProbe.running = true
  }

  // The active bar deliberately does not register the stock `omarchy.bar` IPC
  // target: the shell instantiates the built-in bar while loading config, so
  // registering the same target here creates a duplicate-handler warning.
  // FileView remains the source of truth for the toggle and avoids that race.

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarWindow {
        required property var modelData

        bar: root
        screen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarDragGhost {
        required property var modelData

        bar: root
        screen: modelData
        ghostScreen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarMoveGhost {
        required property var modelData

        bar: root
        screen: modelData
        ghostScreen: modelData
      }
    }
  }

  // Fullscreen changes do not refresh Quickshell's window records by themselves.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "fullscreen")
        Hyprland.refreshToplevels()
    }
  }
}
