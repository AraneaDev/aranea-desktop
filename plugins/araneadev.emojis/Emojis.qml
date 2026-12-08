// Aranea emojis: Straylight clone of Omarchy's emoji picker (omarchy.emojis).
// Keeps catalog, search, and selection state offscreen; EmojisWindow.qml draws
// the SurfaceCard overlay on-screen.
// Host Style and Commons.Color.menu expose dynamic QObject tokens.
// qmllint disable missing-property

import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea
import "EmojiLogic.js" as EmojiLogic

Item {
  id: root

  // Omarchy install root ($OMARCHY_PATH) for emojis.json and insert script.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  // Shell host injected by Omarchy.
  property var shell: null
  // Plugin manifest injected by Omarchy.
  property var manifest: null
  // Whether the emoji picker overlay is currently open.
  property bool opened: false
  // Current search query text.
  property string filterText: ""
  // Selected cell index in filteredEmojis.
  property int selectedIndex: 0
  // Whether the keyboard focus outline is active on selectedIndex.
  property bool cursorActive: false
  // Full parsed emoji catalog.
  property var emojis: []
  // Whether the catalog file has finished loading.
  property bool emojisLoaded: false
  // Filtered slice currently displayed in the grid.
  property var filteredEmojis: []
  // Active column count reported by the grid window.
  property int columns: 8
  // Visible row count reported by the grid window for PageUp/PageDown.
  property int visibleRows: 8
  // Active interface font family.
  property string fontFamily: Aranea.Typography.uiFamily
  // Whether desktop animations are enabled.
  property bool motionEnabled: Aranea.MotionState.enabled
  // Whether to create the on-screen window; offscreen tests disable this.
  property bool windowEnabled: true
  // Whether to read emojis.json from disk; tests disable this and inject via loadEmojis.
  property bool loadCatalogFromDisk: true
  // Instantiated overlay window, or null when running offscreen.
  property var view: null
  // Detached process runner; tests replace this with a recorder.
  property var run: function (argv) {
    Quickshell.execDetached(argv)
  }

  // Scrim color behind the overlay card.
  property color scrim: Commons.Color.menu.scrim
  // Foreground text color.
  property color foreground: Commons.Color.menu.text
  // Accent color for active highlights and counts.
  property color selectedText: Commons.Color.menu.selectedText
  // Selected cell tint fill.
  property color selectedBackground: Commons.Color.menu.selectedBackground
  // Panel content margin.
  property int contentMargin: Style.spacing.panelPadding
  // Cell width and height in scaled pixels.
  property int cellWidth: Math.max(Style.space(44), Style.font.display + Style.spacing.md)
  // Cell height in scaled pixels.
  property int cellHeight: Math.max(Style.space(44), Style.font.display + Style.spacing.md)

  // Keyboard hint string for the footer strip.
  readonly property string hints: EmojiLogic.hintText(root.filterText.length > 0)
  // Label of the currently highlighted emoji, shown in the header subtitle.
  readonly property string activeDescription: {
    if (root.filteredEmojis.length === 0 || root.selectedIndex < 0 || root.selectedIndex >= root.filteredEmojis.length)
      return "GLYPHS // SEARCH // INSERT"
    var desc = String(root.filteredEmojis[root.selectedIndex].k || "").trim()
    return desc ? desc.toUpperCase() : "GLYPHS // SEARCH // INSERT"
  }

  // Gives keyboard focus to the window when attached.
  function focusKeys(): void {
    if (view && typeof view.focusKeys === "function")
      view.focusKeys()
  }

  // Scrolls the grid to reveal the selected index.
  function revealSelected(): void {
    if (view && typeof view.reveal === "function")
      view.reveal(root.selectedIndex)
  }

  // Disarms pointer hover until the pointer really moves.
  function disarmPointer(): void {
    if (view && typeof view.disarmPointer === "function")
      view.disarmPointer()
  }

  // Opens the emoji picker and resets query and selection.
  function open(payloadJson): void {
    root.filterText = ""
    root.selectedIndex = 0
    root.cursorActive = true
    root.opened = true
    root.rebuildDisplay()
    Qt.callLater(root.focusKeys)
  }

  // Closes the overlay state without notifying the host.
  function close(): void {
    root.opened = false
  }

  // Closes the overlay and asks the Omarchy shell host to hide it.
  function dismiss(): void {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "araneadev.emojis")
  }

  // Toggles the emoji picker open or closed.
  function toggle(): void {
    if (root.opened)
      root.dismiss()
    else
      root.open("{}")
  }

  // Parses raw JSON catalog text and refreshes the display if open.
  function loadEmojis(raw: string): void {
    root.emojis = EmojiLogic.parseEmojis(raw)
    root.emojisLoaded = true
    if (root.opened)
      root.rebuildDisplay()
  }

  // Recomputes filteredEmojis and clamps selectedIndex.
  function rebuildDisplay(): void {
    root.disarmPointer()
    var out = EmojiLogic.filterEmojis(root.emojis, root.filterText, 1000)
    root.filteredEmojis = out
    if (out.length === 0)
      root.selectedIndex = 0
    else if (root.selectedIndex >= out.length)
      root.selectedIndex = out.length - 1
    else if (root.selectedIndex < 0)
      root.selectedIndex = 0
    root.cursorActive = out.length > 0
    Qt.callLater(root.revealSelected)
  }

  // Moves selection horizontally by delta cells with wrap-around.
  function select(delta: int): void {
    var count = root.filteredEmojis.length
    if (count === 0)
      return
    root.disarmPointer()
    root.selectedIndex = EmojiLogic.stepLinear(count, root.selectedIndex, root.cursorActive, delta)
    root.cursorActive = true
    root.revealSelected()
  }

  // Moves selection vertically by delta rows.
  function selectRow(delta: int): void {
    var count = root.filteredEmojis.length
    if (count === 0)
      return
    root.disarmPointer()
    root.selectedIndex = EmojiLogic.stepRows(count, root.selectedIndex, root.cursorActive, root.columns, delta)
    root.cursorActive = true
    root.revealSelected()
  }

  // Moves selection vertically by delta pages.
  function selectPage(delta: int): void {
    var count = root.filteredEmojis.length
    if (count === 0)
      return
    root.disarmPointer()
    root.selectedIndex = EmojiLogic.stepRows(count, root.selectedIndex, root.cursorActive, root.columns, delta * Math.max(1, root.visibleRows))
    root.cursorActive = true
    root.revealSelected()
  }

  // Sets the search filter and resets selection to the top match.
  function setFilter(nextFilter: string): void {
    root.filterText = nextFilter
    root.selectedIndex = 0
    root.cursorActive = true
    root.rebuildDisplay()
  }

  // Inserts the emoji at index via Omarchy's insert helper.
  function activateIndex(index: int): void {
    if (index < 0 || index >= root.filteredEmojis.length)
      return
    root.applySelected(root.filteredEmojis[index].e)
  }

  // Dismisses the overlay and invokes omarchy-menu-emoji-insert with emoji.
  function applySelected(emoji: string): void {
    if (!emoji)
      return
    root.dismiss()
    root.run([root.omarchyPath + "/bin/omarchy-menu-emoji-insert", emoji])
  }

  // Handles key presses forwarded from the overlay window; returns true when consumed.
  function handleKey(event): bool {
    if (event.key === Qt.Key_Escape) {
      if (root.filterText)
        root.setFilter("")
      else
        root.dismiss()
      return true
    }
    if (Util.editsFilter(event, root.filterText)) {
      root.setFilter(Util.editedFilter(event, root.filterText))
      return true
    }
    if (Util.readingKey(event) === Qt.Key_Left) {
      root.select(-1)
      return true
    }
    if (Util.readingKey(event) === Qt.Key_Right) {
      root.select(1)
      return true
    }
    if (event.key === Qt.Key_Up) {
      root.selectRow(-1)
      return true
    }
    if (event.key === Qt.Key_Down) {
      root.selectRow(1)
      return true
    }
    if (event.key === Qt.Key_PageUp) {
      root.selectPage(-1)
      return true
    }
    if (event.key === Qt.Key_PageDown) {
      root.selectPage(1)
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (root.cursorActive)
        root.activateIndex(root.selectedIndex)
      else if (root.filteredEmojis.length > 0)
        root.cursorActive = true
      return true
    }
    if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
      root.setFilter(root.filterText + event.text)
      return true
    }
    return false
  }

  FileView {
    path: root.loadCatalogFromDisk && root.omarchyPath ? root.omarchyPath + "/shell/plugins/emojis/emojis.json" : ""
    onLoaded: root.loadEmojis(text())
  }

  Component.onCompleted: {
    if (!windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("EmojisWindow.qml"))
    if (component.status === Component.Ready)
      view = component.createObject(root, {
        root: root
      })
  }
}
