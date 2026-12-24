// Aranea image picker: Straylight clone of Omarchy's image-selector carousel
// (omarchy.image-picker) for themes, wallpapers, and image directories.
// Preserves Omarchy's preload, background/theme refresh, pointer scrub, and
// delete-theme contracts while framing labels, hints, and confirmations in
// Straylight slabs.
// Host Style and Commons.Color expose dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../araneadev.shared" as Aranea
import "ImagePickerModel.js" as ImagePickerModel

Item {
  id: root

  // Omarchy install root ($OMARCHY_PATH) for switcher and listing helpers.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  // User state home (~/.local/state) for current theme and background symlinks.
  property string stateHome: Quickshell.env("HOME") + "/.local/state"
  // User themes directory (~/.config/omarchy/themes) scanned for removable extra themes.
  property string userThemesPath: Quickshell.env("HOME") + "/.config/omarchy/themes"
  // Directory list to scan when opened without pre-supplied rows.
  property string imageDirs: Quickshell.env("OMARCHY_IMAGE_SELECTOR_DIRS") || Quickshell.env("OMARCHY_IMAGE_SELECTOR_DIR") || Quickshell.env("OMARCHY_STOCK_BACKGROUNDS_DIR") || (stateHome + "/omarchy/current/theme/backgrounds")
  // Tab-separated image rows supplied by caller or switcher.
  property string imageRows: ""
  // Last row text materialized into imageArray.
  property string loadedImageRows: ""
  // Output file path for generic selector requests.
  property string selectionFile: Quickshell.env("OMARCHY_IMAGE_SELECTOR_SELECTION_FILE") || Quickshell.env("OMARCHY_BACKGROUND_SELECTION_FILE")
  // Initially highlighted image path.
  property string selectedImage: Quickshell.env("OMARCHY_IMAGE_SELECTOR_SELECTED")
  // The active theme's wallpaper names by theme-relative path; empty when the
  // theme ships no wallpaper manifest.
  readonly property var wallpaperNames: ImagePickerModel.parseWallpaperNames(wallpaperManifest.loaded ? wallpaperManifest.text() : "")
  // Active index inside imageArray.
  property int selectedIndex: 0
  // True once rows have been loaded into imageArray.
  property bool imagesLoaded: false
  // True while the selector overlay is open.
  property bool opened: false
  // Whether to display the selected item label in the Straylight bottom HUD.
  property bool showLabels: false
  // Whether typing filters the carousel.
  property bool filterable: false
  // True once visible previews have decoded and uploaded for reveal.
  property bool layoutSettled: false
  // True once the selected preview is ready so neighbors may decode.
  property bool neighborImagesEnabled: false
  // Presented frame counter used to gate first-frame reveal.
  property int renderedFrames: 0
  // True when an external doneFile waits for this request to finish.
  property bool requestActive: false
  // Monotonic serial distinguishing overlapping open/preload requests.
  property int requestSerial: 0
  // Request serial captured when launching applyProc.
  property int applySerial: 0
  // Completion sentinel path released on apply or cancel.
  property string doneFile: ""
  // Current filter query text.
  property string filterText: ""
  // Queue of doneFile paths waiting to be touched sequentially.
  property var doneFilesToRelease: []
  // Cached theme switcher rows.
  property string themeRows: ""
  // True when picking an Omarchy theme.
  property bool themeMode: false
  // True when openThemes waits for the first themeRows fetch.
  property bool themeOpenPending: false
  // Cached background switcher rows.
  property string backgroundRows: ""
  // True when picking a wallpaper for the active theme.
  property bool backgroundMode: false
  // True when openBackgrounds waits for the first backgroundRows fetch.
  property bool backgroundOpenPending: false
  // Generation counter invalidated when the active theme changes.
  property int backgroundRowsGeneration: 0
  // Resolved path of the current desktop wallpaper.
  property string currentBackgroundPath: ""
  // Initial background selection captured at open to track user navigation.
  property string initialBackgroundSelection: ""
  // User-installed extra theme slugs eligible for removal.
  property var extraThemeNames: []
  // Stock Omarchy theme slugs never eligible for removal.
  property var stockThemeNames: []
  // True once stockThemesProc exited cleanly.
  property bool stockThemesKnown: false
  // True while waiting for theme rows to refresh after a deletion.
  property bool awaitingDeleteRefresh: false
  // Theme slug currently pending delete confirmation.
  property string pendingDeleteTheme: ""
  // Path to select after a theme deletion finishes refreshing.
  property string deleteSelectionPath: ""
  // True while the Straylight delete-theme confirmation dialog is shown.
  property bool deleteConfirmOpen: false
  // Whether desktop animations are enabled.
  property bool motionEnabled: Aranea.MotionState.enabled
  // Interface font family for labels and confirmations.
  property string fontFamily: Aranea.Typography.uiFamily
  // Foundational dim color behind unselected slices.
  property color dimColor: Commons.Color.background
  // Primary foreground text color.
  property color foreground: Commons.Color.imagePicker.text
  // Active slice outline color.
  property color selectedBorder: Commons.Color.imagePicker.selectedBorder
  // Inactive slice outline color.
  property color unselectedBorder: Commons.Color.imagePicker.unselectedBorder
  // Scrim color for modal confirmation dialogs.
  property color scrim: Commons.Color.menu.scrim
  // Selected button fill in confirmation dialogs.
  property color selectedBackground: Commons.Color.menu.selectedBackground
  // Accent ink in confirmation dialogs and highlights.
  property color selectedText: Commons.Color.menu.selectedText
  // Width of the expanded center preview slice.
  property int expandedWidth: 768
  // Height of the expanded center preview slice.
  property int expandedHeight: 475
  // Width of each slanted neighbor slice.
  property int sliceWidth: 108
  // Height of each slanted neighbor slice.
  property int sliceHeight: 432
  // Overlap spacing between adjacent slices.
  property int sliceSpacing: -30
  // Horizontal slant offset on carousel slices.
  property int skewOffset: 28
  // Reserved height below the carousel for the Straylight HUD slab.
  property int bottomChromeHeight: showLabels ? (filterable ? 120 : 96) : (filterable ? 84 : 62)
  // Visible slice radius per side based on current screen width.
  readonly property int previewRadius: Math.max(1, Math.min(16, Math.ceil((panel.width - expandedWidth) / (2 * (sliceWidth + sliceSpacing))) + 1))
  // Horizontal pointer-scrub anchor, null until pointer moves in the band.
  property var scrubAnchor: null
  // Parsed array of loaded image objects.
  property var imageArray: []
  // Indices in imageArray matching filterText.
  readonly property var matchingImageIndices: ImagePickerModel.matchingIndices(imageArray, filterText)
  // Straylight header title for the current mode.
  readonly property string modeHeader: ImagePickerModel.headerTitle(themeMode, backgroundMode)
  // Straylight keyboard hint strip text.
  readonly property string hintText: ImagePickerModel.footerHints(filterable, filterText.length > 0, canDeleteSelectedTheme())

  onPreviewRadiusChanged: updateVisibleItems()
  onImageArrayChanged: disarmPointer()
  onMatchingImageIndicesChanged: updateVisibleItems()
  onSelectedIndexChanged: {
    updateVisibleItems()
    introPrepareTimer.restart()
  }
  onThemeModeChanged: if (themeMode)
    introPrepareTimer.restart()
  onOpenedChanged: {
    disarmPointer()
    if (!opened) {
      layoutSettled = false
      renderedFrames = 0
      deleteConfirmOpen = false
      pendingDeleteTheme = ""
      deleteSelectionPath = ""
      awaitingDeleteRefresh = false
    }
  }
  onDeleteConfirmOpenChanged: disarmPointer()

  PointerMoveGate {
    id: pointerGate
  }

  PreviewHold {
    id: previewHold
    active: root.opened
    onHeldChanged: {
      if (!held)
        root.neighborImagesEnabled = false
      root.updateVisibleItems()
      if (held)
        Qt.callLater(root.enableNeighborsWhenReady)
    }
  }

  // Resolves an Omarchy image-picker helper script path.
  function scriptPath(name: string): string {
    return omarchyPath + "/shell/plugins/image-picker/" + name
  }

  // Focuses the carousel once revealed.
  function focusPicker(): void {
    if (root.opened && root.imagesLoaded && root.layoutSettled)
      carousel.forceActiveFocus()
  }

  // Schedules a reveal check for request serial.
  function revealWhenSettled(serial: int): void {
    Qt.callLater(function () {
      if (serial === root.requestSerial)
        root.maybeReveal()
    })
  }

  // Returns true once every visible card preview has finished decoding.
  function allPreviewsSettled(): bool {
    if (!opened || !imagesLoaded || layoutSettled || imageArray.length === 0 || imageCards.count === 0)
      return false
    for (let i = 0; i < imageCards.count; i++) {
      let item = imageCards.itemAt(i)
      if (!item || !item.previewSettled)
        return false
    }
    return true
  }

  // Marks layout settled and focuses keyboard navigation.
  function settleReveal(): void {
    if (!opened || !imagesLoaded || layoutSettled || imageArray.length === 0)
      return
    layoutSettled = true
    focusPicker()
  }

  // Confirms readiness on the next tick before revealing the carousel.
  function maybeReveal(): void {
    if (!allPreviewsSettled() || renderedFrames < 2)
      return
    Qt.callLater(function () {
      if (root.allPreviewsSettled() && root.renderedFrames >= 2)
        root.settleReveal()
    })
  }

  // Returns the selected image file path, or "" when no matching item is selected.
  function currentPath(): string {
    if (imageArray.length === 0 || !itemMatches(selectedIndex))
      return ""
    return imageArray[selectedIndex].filePath
  }

  // Extracts the file stem from path.
  function nameForPath(path: string): string {
    return ImagePickerModel.nameForPath(path)
  }

  // Names path: its wallpaper name, else its title-cased file stem.
  function labelForPath(path: string): string {
    return ImagePickerModel.labelForPath(path, wallpaperNames)
  }

  // Returns the display label for the currently selected image.
  function currentLabel(): string {
    var path = currentPath()
    if (!path)
      return filterText ? Commons.I18n.t("common.noMatches") : ""
    return labelForPath(path)
  }

  // Returns true if the image at index matches the active filter.
  function itemMatches(index: int): bool {
    return ImagePickerModel.itemMatches(imageArray, index, filterText)
  }

  // Returns the first matching image index or -1.
  function firstMatchingIndex(): int {
    return ImagePickerModel.firstMatchingIndex(imageArray, filterText)
  }

  // Resets pointer gate and scrub anchor.
  function disarmPointer(): void {
    pointerGate.reset()
    scrubAnchor = null
  }

  // Selects an image index when matching.
  function select(index: int, immediate): void {
    if (imageArray.length === 0)
      return
    if (index < 0)
      index = 0
    else if (index >= imageArray.length)
      index = imageArray.length - 1
    if (!itemMatches(index))
      return
    if (index === selectedIndex && immediate !== true)
      return
    selectedIndex = index
  }

  // Steps selection via keyboard and disarms pointer scrubbing.
  function selectFromKeyboard(direction: int): void {
    disarmPointer()
    selectAdjacent(direction)
  }

  // Scrubs carousel selection horizontally with pointer motion.
  function handlePointerMove(pos): void {
    if (matchingImageIndices.length === 0 || !pointerGate.moved(scrubBand, pos))
      return
    var readingX = carousel.mirrored ? scrubBand.width - pos.x : pos.x
    var currentPos = matchingImageIndices.indexOf(selectedIndex)
    if (!scrubAnchor)
      scrubAnchor = ImagePickerModel.createScrubAnchor(matchingImageIndices.length, currentPos, readingX, scrubBand.width)
    select(matchingImageIndices[ImagePickerModel.scrubPosition(matchingImageIndices.length, currentPos, scrubAnchor, readingX)], false)
  }

  // Moves selection to the next or previous matching image.
  function selectAdjacent(direction: int): void {
    var count = imageArray.length
    if (count === 0)
      return
    var index = selectedIndex
    for (let i = 0; i < count; i++) {
      index = (index + direction + count) % count
      if (itemMatches(index)) {
        select(index, false)
        return
      }
    }
  }

  // Updates filterText and moves selection to the first match if needed.
  function updateFilter(nextFilterText: string): void {
    disarmPointer()
    filterText = nextFilterText
    if (!itemMatches(selectedIndex)) {
      let first = ImagePickerModel.nextSelectedIndexForFilter(imageArray, selectedIndex, filterText)
      if (first >= 0)
        selectedIndex = first
    }
  }

  // Releases the next queued doneFile sentinel.
  function releaseNextDoneFile(): void {
    if (releaseProc.running || doneFilesToRelease.length === 0)
      return
    var path = doneFilesToRelease.shift()
    releaseProc.command = ["bash", "-c", ": > " + Util.shellQuote(path)]
    releaseProc.running = true
  }

  // Enqueues path for sentinel release.
  function finishDoneFile(path: string): void {
    if (!path)
      return
    doneFilesToRelease.push(path)
    releaseNextDoneFile()
  }

  // Commits the currently selected theme, wallpaper, or generic image path.
  function applySelected(): void {
    if (themeMode && (deleteThemeProc.running || awaitingDeleteRefresh))
      return
    var path = currentPath()

    if (themeMode) {
      themeMode = false
      root.opened = false
      if (path)
        Util.execArgv(["omarchy-theme-set", nameForPath(path)])
      return
    }

    if (backgroundMode) {
      backgroundMode = false
      root.opened = false
      if (path) {
        root.currentBackgroundPath = path
        Util.execArgv(["omarchy-theme-bg-set", path])
      }
      return
    }

    if (!path || !selectionFile) {
      cancel()
      return
    }

    var activeSelectionFile = selectionFile
    var activeDoneFile = doneFile
    applySerial = requestSerial
    requestActive = false
    selectionFile = ""
    doneFile = ""

    applyProc.command = ["bash", "-c", "printf '%s\\n' " + Util.shellQuote(path) + " > " + Util.shellQuote(activeSelectionFile) + "; : > " + Util.shellQuote(activeDoneFile)]
    applyProc.running = true
  }

  // Dismisses the picker without applying and releases any active doneFile.
  function cancel(): void {
    themeOpenPending = false
    backgroundOpenPending = false
    if (requestActive)
      finishDoneFile(doneFile)
    requestActive = false
    selectionFile = ""
    doneFile = ""
    root.opened = false
  }

  // Resets selector state and releases both active and supplied doneFiles.
  function closeSelector(nextDoneFile: string): void {
    requestSerial += 1
    themeOpenPending = false
    backgroundOpenPending = false
    if (requestActive)
      finishDoneFile(doneFile)
    if (nextDoneFile && nextDoneFile !== doneFile)
      finishDoneFile(nextDoneFile)
    requestActive = false
    selectionFile = ""
    doneFile = ""
    filterText = ""
    root.opened = false
  }

  // Materializes tab-separated rows into imageArray and optionally reveals.
  function loadRows(rows: string, reveal): void {
    var newImages = ImagePickerModel.loadRows(rows)
    root.loadedImageRows = rows
    var nextIndex = root.indexForSelectedImage(newImages)
    root.selectedIndex = ImagePickerModel.nextSelectedIndexForFilter(newImages, nextIndex, root.filterText)
    root.neighborImagesEnabled = false
    root.imageArray = newImages
    root.imagesLoaded = true
    if (root.backgroundMode && !root.initialBackgroundSelection)
      root.initialBackgroundSelection = root.currentPath()
    Qt.callLater(root.enableNeighborsWhenReady)
    if (reveal !== false) {
      root.opened = true
      root.revealWhenSettled(root.requestSerial)
    }
  }

  // Opens the selector with explicit directories or pre-built rows.
  function openSelector(nextImageDirs, nextImageRows, nextSelectedImage, nextSelectionFile, nextDoneFile, nextShowLabels, nextFilterable): void {
    deleteConfirmOpen = false
    pendingDeleteTheme = ""
    deleteSelectionPath = ""
    awaitingDeleteRefresh = false
    if (requestActive && doneFile && doneFile !== nextDoneFile)
      finishDoneFile(doneFile)

    requestSerial += 1
    themeMode = false
    themeOpenPending = false
    backgroundMode = false
    backgroundOpenPending = false

    imageDirs = nextImageDirs
    imageRows = nextImageRows
    selectedImage = nextSelectedImage
    selectionFile = nextSelectionFile
    doneFile = nextDoneFile
    requestActive = !!doneFile
    showLabels = nextShowLabels === true || nextShowLabels === "true"
    filterable = nextFilterable === true || nextFilterable === "true"
    filterText = ""
    layoutSettled = false
    disarmPointer()

    if (imageRows && imageRows === loadedImageRows && imageArray.length > 0) {
      root.select(root.selectedImageIndex(), true)
      imagesLoaded = true
      opened = true
      root.revealWhenSettled(requestSerial)
      return
    }

    if (imageRows) {
      let rowsToLoad = imageRows
      let rowsSerial = requestSerial
      imageArray = []
      selectedIndex = 0
      imagesLoaded = true
      opened = true
      Qt.callLater(function () {
        if (rowsSerial === root.requestSerial)
          root.loadRows(rowsToLoad, true)
      })
      return
    }

    imageArray = []
    selectedIndex = 0
    imagesLoaded = false
    opened = false
    startImageScan(requestSerial, imageDirs)
  }

  // Synchronizes the visible carousel window model around selectedIndex.
  function updateVisibleItems(): void {
    var win = previewHold.held ? ImagePickerModel.visibleWindow(matchingImageIndices, selectedIndex, previewRadius) : []
    ImagePickerModel.syncWindow(visibleImages, win)
  }

  // Enables neighbor image decoding once the selected card has decoded.
  function enableNeighborsWhenReady(): void {
    for (let i = 0; i < imageCards.count; i++) {
      let item = imageCards.itemAt(i)
      if (item && item.selected && item.previewReady)
        neighborImagesEnabled = true
    }
  }

  // Finds the preview path for the currently active Omarchy theme.
  function currentThemePreview(): string {
    var name = String(themeNameFile.text() || "").trim()
    var images = ImagePickerModel.loadRows(themeRows)
    for (let i = 0; i < images.length; i++) {
      if (nameForPath(images[i].filePath) === name)
        return images[i].filePath
    }
    return ""
  }

  // Opens the theme switcher carousel and refreshes theme listings behind it.
  function openThemes(): void {
    if (themeRows) {
      openThemeRows()
    } else {
      closeSelector("")
      themeOpenPending = true
    }
    refreshThemeRows()
    refreshExtraThemes()
    refreshStockThemes()
  }

  // Opens the cached themeRows in themeMode.
  function openThemeRows(): void {
    openSelector("", themeRows, currentThemePreview(), "", "", true, true)
    themeMode = true
  }

  // Opens the wallpaper switcher carousel and refreshes background listings.
  function openBackgrounds(): void {
    if (backgroundRows) {
      openBackgroundRows()
    } else {
      closeSelector("")
      backgroundOpenPending = true
    }
    refreshCurrentBackground()
    refreshBackgroundRows()
  }

  // Opens the cached backgroundRows in backgroundMode.
  function openBackgroundRows(): void {
    openSelector("", backgroundRows, currentBackgroundPath, "", "", false, false)
    backgroundMode = true
    initialBackgroundSelection = currentPath()
  }

  // Starts or queues a background-rows refresh.
  function refreshBackgroundRows(): void {
    if (backgroundRowsProc.running) {
      backgroundRowsProc.queued = true
      return
    }
    backgroundRowsProc.activeGeneration = root.backgroundRowsGeneration
    backgroundRowsProc.running = true
  }

  // Starts or queues a current-background symlink read.
  function refreshCurrentBackground(): void {
    if (currentBackgroundProc.running) {
      currentBackgroundProc.queued = true
      return
    }
    currentBackgroundProc.activeGeneration = root.backgroundRowsGeneration
    currentBackgroundProc.running = true
  }

  // Applies refreshed background rows and updates open or pending background pickers.
  function updateBackgroundRows(rows: string): void {
    var changed = rows !== backgroundRows
    backgroundRows = rows

    if (backgroundOpenPending) {
      backgroundOpenPending = false
      if (rows)
        openBackgroundRows()
      else
        Util.execDetached("omarchy-notification-send \"$(omarchy-i18n theme.noBackground)\" -t 2000")
    } else if (changed && backgroundMode && opened) {
      if (rows) {
        selectedImage = (initialBackgroundSelection ? currentPath() : "") || currentBackgroundPath
        imageRows = rows
        loadRows(rows, false)
      } else {
        backgroundMode = false
        root.opened = false
        Util.execDetached("omarchy-notification-send \"$(omarchy-i18n theme.noBackground)\" -t 2000")
      }
    }
  }

  // Starts or queues a theme-rows refresh.
  function refreshThemeRows(): void {
    if (themeRowsProc.running) {
      themeRowsProc.queued = true
      return
    }
    themeRowsProc.running = true
  }

  // Starts or queues a user extra-themes directory scan.
  function refreshExtraThemes(): void {
    if (extraThemesProc.running) {
      extraThemesProc.queued = true
      return
    }
    extraThemesProc.running = true
  }

  // Starts a stock themes directory scan.
  function refreshStockThemes(): void {
    if (!stockThemesProc.running)
      stockThemesProc.running = true
  }

  // Returns the slug of the currently selected theme.
  function selectedThemeName(): string {
    return nameForPath(currentPath())
  }

  // Returns true when the selected theme is an extra theme eligible for removal.
  function canDeleteSelectedTheme(): bool {
    return themeMode && !deleteThemeProc.running && !awaitingDeleteRefresh && stockThemesKnown && ImagePickerModel.canDeleteTheme(selectedThemeName(), extraThemeNames, stockThemeNames)
  }

  // Opens the Straylight delete-theme confirmation dialog for the selected theme.
  function requestDeleteSelectedTheme(): void {
    if (!canDeleteSelectedTheme())
      return
    pendingDeleteTheme = selectedThemeName()
    deleteConfirm.selectedIndex = 1
    deleteConfirmOpen = true
  }

  // Dismisses the delete-theme confirmation dialog without removing anything.
  function cancelDeleteTheme(): void {
    deleteConfirmOpen = false
    pendingDeleteTheme = ""
  }

  // Invokes omarchy-theme-remove for the confirmed extra theme.
  function confirmDeleteTheme(): void {
    var name = pendingDeleteTheme
    deleteConfirmOpen = false
    pendingDeleteTheme = ""
    if (!name || deleteThemeProc.running)
      return
    if (name === selectedThemeName())
      deleteSelectionPath = ImagePickerModel.replacementSelectionPath(imageArray, selectedIndex, filterText)
    deleteThemeProc.command = ["omarchy-theme-remove", name]
    deleteThemeProc.running = true
  }

  // Applies refreshed theme rows while preserving user selection across changes.
  function updateThemeRows(rows: string): void {
    var changed = rows !== themeRows
    themeRows = rows

    if (themeOpenPending) {
      themeOpenPending = false
      if (rows)
        openThemeRows()
    } else if (changed && rows && themeMode && opened) {
      selectedImage = deleteSelectionPath || currentPath() || currentThemePreview()
      deleteSelectionPath = ""
      awaitingDeleteRefresh = false
      imageRows = rows
      loadRows(rows, false)
    }
  }

  // Scans dirs via Omarchy's image-picker list.sh helper.
  function startImageScan(serial: int, dirs: string): void {
    if (loadImagesProc.running) {
      loadImagesProc.queuedSerial = serial
      loadImagesProc.queuedDirs = dirs
      return
    }
    loadImagesProc.activeSerial = serial
    loadImagesProc.queuedSerial = 0
    loadImagesProc.queuedDirs = ""
    loadImagesProc.command = [root.scriptPath("list.sh"), dirs]
    loadImagesProc.running = true
  }

  // Locates selectedImage inside images.
  function indexForSelectedImage(images): int {
    return ImagePickerModel.indexForSelectedImage(images, selectedImage)
  }

  // Locates selectedImage inside imageArray.
  function selectedImageIndex(): int {
    return indexForSelectedImage(imageArray)
  }

  // Overlay summon entrypoint invoked by omarchy-shell.
  function open(payload): void {
    var args = ({})
    if (payload) {
      try {
        args = JSON.parse(payload) || ({})
      } catch (e) {
        args = ({})
      }
    }
    if (args.source === "themes") {
      openThemes()
      return
    }
    if (args.source === "backgrounds") {
      openBackgrounds()
      return
    }
    var dirs = String(args.imageDirs || imageDirs)
    var rows = String(args.imageRows || "")
    var sel = String(args.selectedImage || selectedImage)
    var selFile = String(args.selectionFile || "")
    var doneF = String(args.doneFile || "")
    var labels = args.showLabels === true || args.showLabels === "true"
    var filter = args.filterable === true || args.filterable === "true"
    openSelector(dirs, rows, sel, selFile, doneF, labels, filter)
  }

  // Overlay hide entrypoint invoked by omarchy-shell.
  function close(): void {
    cancel()
  }

  // Pre-warms selector rows when closed so reopening is instant.
  function preloadRows(nextImageRows, nextSelectedImage, nextShowLabels, nextFilterable): void {
    if (opened || requestActive)
      return
    requestSerial += 1
    imageRows = nextImageRows
    selectedImage = nextSelectedImage
    showLabels = nextShowLabels === true || nextShowLabels === "true"
    filterable = nextFilterable === true || nextFilterable === "true"
    filterText = ""
    layoutSettled = false
    disarmPointer()

    if (imageRows && imageRows === loadedImageRows && imageArray.length > 0) {
      selectedIndex = selectedImageIndex()
      imagesLoaded = true
      previewHold.warm()
    } else if (imageRows) {
      loadRows(imageRows, false)
      previewHold.warm()
    }
  }

  Timer {
    id: introPrepareTimer
    interval: 75
    onTriggered: {
      if (root.opened && root.themeMode && !introPrepare.running) {
        introPrepare.theme = root.nameForPath(root.currentPath())
        introPrepare.command = ["omarchy-theme-bg-boot-intro", "--prepare-theme", root.nameForPath(root.currentPath())]
        introPrepare.running = true
      }
    }
  }

  Process {
    id: introPrepare
    property string theme: ""
    onExited: if (root.opened && root.themeMode && theme !== root.nameForPath(root.currentPath()))
      introPrepareTimer.restart()
  }

  ListModel {
    id: visibleImages
  }

  FileView {
    id: wallpaperManifest
    path: root.stateHome + "/omarchy/current/theme/wallpapers/manifest.toml"
    printErrors: false
  }

  FileView {
    id: themeNameFile
    path: root.stateHome + "/omarchy/current/theme.name"
    watchChanges: true
    onFileChanged: {
      reload()
      wallpaperManifest.reload()
      root.backgroundRowsGeneration += 1
      root.backgroundRows = ""
      root.currentBackgroundPath = ""
      root.initialBackgroundSelection = ""
      if (root.backgroundOpenPending || (root.opened && root.backgroundMode)) {
        root.refreshBackgroundRows()
        root.refreshCurrentBackground()
      }
    }
  }

  Process {
    id: backgroundRowsProc
    property bool queued: false
    property int activeGeneration: 0
    command: [root.omarchyPath + "/bin/omarchy-theme-bg-switcher", "--print-rows"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (backgroundRowsProc.activeGeneration !== root.backgroundRowsGeneration)
          return
        root.updateBackgroundRows(String(text || "").trim())
      }
    }
    onExited: {
      if (queued) {
        queued = false
        activeGeneration = root.backgroundRowsGeneration
        running = true
      }
    }
  }

  Process {
    id: currentBackgroundProc
    property bool queued: false
    property int activeGeneration: 0
    command: ["readlink", "-f", root.stateHome + "/omarchy/current/background"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (currentBackgroundProc.activeGeneration !== root.backgroundRowsGeneration)
          return
        var resolved = String(text || "").trim()
        if (!resolved)
          return
        root.currentBackgroundPath = resolved
        if (root.opened && root.backgroundMode && resolved !== root.selectedImage && root.currentPath() === root.initialBackgroundSelection) {
          root.selectedImage = resolved
          root.select(root.selectedImageIndex(), true)
          root.initialBackgroundSelection = root.currentPath()
        }
      }
    }
    onExited: {
      if (queued) {
        queued = false
        activeGeneration = root.backgroundRowsGeneration
        running = true
      }
    }
  }

  Process {
    id: themeRowsProc
    property bool queued: false
    command: [root.omarchyPath + "/bin/omarchy-theme-switcher", "--print-rows"]
    stdout: StdioCollector {
      onStreamFinished: root.updateThemeRows(String(text || "").trim())
    }
    onExited: {
      if (queued) {
        queued = false
        running = true
      }
    }
  }

  Process {
    id: extraThemesProc
    property bool queued: false
    command: ["find", root.userThemesPath, "-mindepth", "1", "-maxdepth", "1", "-type", "d", "!", "-xtype", "l", "-printf", "%f\n"]
    stdout: StdioCollector {
      onStreamFinished: root.extraThemeNames = ImagePickerModel.parseThemeNames(String(text || ""))
    }
    onExited: {
      if (queued) {
        queued = false
        running = true
      }
    }
  }

  Process {
    id: stockThemesProc
    command: ["find", root.omarchyPath + "/themes", "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-printf", "%f\n"]
    stdout: StdioCollector {
      onStreamFinished: root.stockThemeNames = ImagePickerModel.parseThemeNames(String(text || ""))
    }
    onExited: function (exitCode) {
      if (exitCode === 0)
        root.stockThemesKnown = true
    }
  }

  Process {
    id: deleteThemeProc
    onExited: function (exitCode) {
      if (exitCode === 0)
        root.awaitingDeleteRefresh = true
      else
        root.deleteSelectionPath = ""
      root.refreshExtraThemes()
      root.refreshThemeRows()
    }
  }

  Process {
    id: loadImagesProc
    property int activeSerial: 0
    property int queuedSerial: 0
    property string queuedDirs: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (loadImagesProc.activeSerial === root.requestSerial)
          root.loadRows(String(text || ""), true)
      }
    }
    onExited: {
      var serial = queuedSerial
      var dirs = queuedDirs
      activeSerial = 0
      queuedSerial = 0
      queuedDirs = ""
      if (serial > 0 && serial === root.requestSerial)
        root.startImageScan(serial, dirs)
    }
  }

  Process {
    id: applyProc
    onExited: {
      if (root.applySerial === root.requestSerial)
        root.opened = false
    }
  }

  Process {
    id: releaseProc
    onExited: root.releaseNextDoneFile()
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    shownKeyboardFocus: root.imagesLoaded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-image-selector"

    Aranea.OverlayRevealGate {
      window: panel
      active: panel.visible
    }

    MouseArea {
      anchors.fill: parent
      enabled: root.opened && root.imagesLoaded
      onClicked: root.cancel()
    }

    FrameAnimation {
      running: root.opened && !root.layoutSettled && root.renderedFrames < 2
      onTriggered: {
        root.renderedFrames += 1
        root.maybeReveal()
      }
    }

    Timer {
      interval: 400
      running: root.opened && root.imagesLoaded && !root.layoutSettled && root.imageArray.length > 0
      onTriggered: root.settleReveal()
    }

    Item {
      id: card
      visible: root.opened && root.imagesLoaded && root.imageArray.length > 0
      opacity: root.layoutSettled ? 1 : 0
      width: Math.min(parent.width - 80, root.expandedWidth + 13 * (root.sliceWidth + root.sliceSpacing) + 40)
      height: root.expandedHeight + Style.space(52) + root.bottomChromeHeight
      anchors.centerIn: parent

      MouseArea {
        anchors.fill: parent
        enabled: root.layoutSettled
        onClicked: {}
      }

      // Straylight top mode badge.
      Aranea.StraylightSlab {
        id: headerBadge
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        cut: Aranea.Straylight.smallCut
        width: headerBadgeRow.implicitWidth + Style.space(28)
        height: headerBadgeRow.implicitHeight + Style.space(10)

        RowLayout {
          id: headerBadgeRow
          anchors.centerIn: parent
          spacing: Style.space(10)

          Aranea.StraylightLabel {
            text: root.modeHeader
            color: Aranea.DesignTokens.accent
          }

          Aranea.StraylightLabel {
            text: root.matchingImageIndices.length > 0 ? (ImagePickerModel.selectedFilteredPosition(root.imageArray, root.selectedIndex, root.filterText) + 1) + " / " + root.matchingImageIndices.length : "0 / 0"
          }
        }
      }

      Item {
        id: carousel
        anchors.top: headerBadge.bottom
        anchors.topMargin: Style.space(16)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bottomChromeHeight
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.expandedWidth + 13 * (root.sliceWidth + root.sliceSpacing)
        clip: false
        focus: true

        readonly property real itemStep: root.sliceWidth + root.sliceSpacing
        readonly property real previewX: (width - root.expandedWidth) / 2
        readonly property bool mirrored: LayoutMirroring.enabled

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function (event) {
          if (root.deleteConfirmOpen) {
            if (deleteConfirm.handleKey(event))
              event.accepted = true
            return
          }
          if (!root.layoutSettled) {
            if (event.key === Qt.Key_Escape) {
              root.cancel()
              event.accepted = true
            }
            return
          }
          if (event.key === Qt.Key_Escape) {
            if (root.filterText)
              root.updateFilter("")
            else
              root.cancel()
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.applySelected()
            event.accepted = true
          } else if (event.key === Qt.Key_Delete && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            root.requestDeleteSelectedTheme()
            event.accepted = true
          } else if (root.filterable && Util.editsFilter(event, root.filterText)) {
            root.updateFilter(Util.editedFilter(event, root.filterText))
            event.accepted = true
          } else if (Util.readingKey(event) === Qt.Key_Left || (event.key === Qt.Key_Tab && event.modifiers & Qt.ShiftModifier) || event.key === Qt.Key_Backtab) {
            root.selectFromKeyboard(-1)
            event.accepted = true
          } else if (Util.readingKey(event) === Qt.Key_Right || event.key === Qt.Key_Tab) {
            root.selectFromKeyboard(1)
            event.accepted = true
          } else if (root.filterable && event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
            root.updateFilter(root.filterText + event.text)
            event.accepted = true
          }
        }

        Component.onCompleted: forceActiveFocus()

        Repeater {
          id: imageCards
          model: visibleImages
          onCountChanged: root.maybeReveal()

          delegate: Item {
            id: item
            required property int imageIndex
            required property int relativeIndex

            readonly property var imageData: root.imageArray[imageIndex]
            readonly property string filePath: imageData ? imageData.filePath : ""
            readonly property string fileName: imageData ? imageData.fileName : ""
            readonly property string thumbnailPath: imageData ? imageData.thumbnailPath : ""

            readonly property bool selected: imageIndex === root.selectedIndex
            readonly property bool previewReady: image.status === Image.Ready || image.status === Image.Error
            readonly property bool previewSettled: !thumbnailPath || previewReady
            onPreviewSettledChanged: if (previewSettled)
              root.maybeReveal()
            onSelectedChanged: if (selected && previewReady)
              root.neighborImagesEnabled = true

            readonly property real readingX: selected ? carousel.previewX : (relativeIndex < 0 ? carousel.previewX + relativeIndex * carousel.itemStep : carousel.previewX + root.expandedWidth + root.sliceSpacing + (relativeIndex - 1) * carousel.itemStep)
            x: carousel.mirrored ? carousel.width - readingX - width : readingX
            width: selected ? root.expandedWidth : root.sliceWidth
            height: selected ? root.expandedHeight : root.sliceHeight
            y: selected ? 0 : (root.expandedHeight - root.sliceHeight) / 2
            z: selected ? 100 : 50 - Math.min(Math.abs(relativeIndex), 40)

            readonly property real skAbs: Math.abs(root.skewOffset)
            readonly property real topLeft: root.skewOffset >= 0 ? skAbs : 0
            readonly property real topRight: root.skewOffset >= 0 ? width : width - skAbs
            readonly property real bottomRight: root.skewOffset >= 0 ? width - skAbs : width
            readonly property real bottomLeft: root.skewOffset >= 0 ? 0 : skAbs

            Item {
              id: maskShape
              anchors.fill: parent
              visible: false
              layer.enabled: root.opened

              Shape {
                anchors.fill: parent
                antialiasing: true
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                  fillColor: "white"
                  strokeColor: "transparent"
                  startX: item.topLeft
                  startY: 0
                  PathLine {
                    x: item.topRight
                    y: 0
                  }
                  PathLine {
                    x: item.bottomRight
                    y: item.height
                  }
                  PathLine {
                    x: item.bottomLeft
                    y: item.height
                  }
                  PathLine {
                    x: item.topLeft
                    y: 0
                  }
                }
              }
            }

            Item {
              anchors.fill: parent
              layer.enabled: maskShape.layer.enabled
              layer.smooth: true
              layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: maskShape
                maskThresholdMin: 0.3
                maskSpreadAtMin: 0.3
              }

              Rectangle {
                anchors.fill: parent
                color: root.dimColor
              }

              Image {
                id: image
                anchors.fill: parent
                source: previewHold.held && (item.selected || root.neighborImagesEnabled) && item.thumbnailPath ? Util.fileUrl(item.thumbnailPath) : ""
                sourceSize.width: Math.ceil(root.expandedWidth * Screen.devicePixelRatio)
                sourceSize.height: Math.ceil(root.expandedHeight * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                opacity: status === Image.Ready ? 1 : 0
                onStatusChanged: if (item.selected && (status === Image.Ready || status === Image.Error))
                  root.neighborImagesEnabled = true
              }

              Rectangle {
                anchors.fill: parent
                color: Util.alpha(root.dimColor, item.selected ? 0 : 0.42)
              }
            }

            Shape {
              anchors.fill: parent
              antialiasing: true
              preferredRendererType: Shape.CurveRenderer
              ShapePath {
                fillColor: "transparent"
                strokeColor: item.selected ? root.selectedBorder : root.unselectedBorder
                strokeWidth: item.selected ? 3 : 1
                startX: item.topLeft
                startY: 0
                PathLine {
                  x: item.topRight
                  y: 0
                }
                PathLine {
                  x: item.bottomRight
                  y: item.height
                }
                PathLine {
                  x: item.bottomLeft
                  y: item.height
                }
                PathLine {
                  x: item.topLeft
                  y: 0
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.layoutSettled
              cursorShape: Qt.PointingHandCursor
              onClicked: item.selected ? root.applySelected() : root.select(item.imageIndex, false)
            }
          }
        }
      }

      // Straylight bottom HUD slab with active title, filter echo, and key hints.
      Aranea.StraylightSlab {
        id: footerSlab
        anchors.top: carousel.bottom
        anchors.topMargin: Style.space(14)
        anchors.horizontalCenter: carousel.horizontalCenter
        cut: Aranea.Straylight.smallCut
        width: Math.min(root.expandedWidth, Math.max(Style.space(340), footerColumn.implicitWidth + Style.space(32)))
        height: footerColumn.implicitHeight + Style.space(16)

        ColumnLayout {
          id: footerColumn
          anchors.centerIn: parent
          width: parent.width - Style.space(28)
          spacing: Style.space(4)

          Text {
            id: selectedLabel
            textFormat: Text.PlainText
            visible: root.showLabels
            Layout.fillWidth: true
            text: root.currentLabel()
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
          }

          Text {
            textFormat: Text.PlainText
            visible: root.filterable && root.filterText.length > 0
            Layout.fillWidth: true
            text: "FILTER: " + root.filterText
            color: Aranea.DesignTokens.accent
            font.family: Aranea.Typography.technicalFamily
            font.pixelSize: Style.font.bodySmall
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
          }

          Aranea.KeyHintStrip {
            Layout.fillWidth: true
            text: root.hintText
          }
        }
      }
    }

    Item {
      id: scrubBand
      anchors.left: parent.left
      anchors.right: parent.right
      y: card.y + carousel.y
      height: carousel.height

      MouseArea {
        anchors.fill: parent
        enabled: root.scrubAnchor !== null
        cursorShape: Qt.PointingHandCursor
        onClicked: root.applySelected()
      }

      HoverHandler {
        enabled: root.opened && root.layoutSettled && !root.deleteConfirmOpen && root.imageArray.length > 0
        onPointChanged: if (hovered)
          root.handlePointerMove(point.position)
        onHoveredChanged: if (!hovered)
          root.scrubAnchor = null
      }
    }

    Aranea.SpringConfirmDialog {
      id: deleteConfirm
      anchors.fill: parent
      opened: root.deleteConfirmOpen
      motionEnabled: root.motionEnabled
      z: 10
      message: Commons.I18n.t("imagePicker.deleteTheme").arg(root.pendingDeleteTheme ? root.labelForPath(root.pendingDeleteTheme) : "")
      confirmText: Commons.I18n.t("common.delete")
      foreground: root.foreground
      scrim: root.scrim
      selectedBackground: root.selectedBackground
      selectedText: root.selectedText
      fontFamily: root.fontFamily
      onCanceled: root.cancelDeleteTheme()
      onConfirmed: root.confirmDeleteTheme()
    }
  }
}
