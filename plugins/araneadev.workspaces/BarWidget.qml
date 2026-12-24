// Workspace bar widget with a native overview panel and direct workspace targets.
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "WorkspaceModel.js" as WorkspaceModel
import "../araneadev.shared" as Aranea
import "../araneadev.shared/StraylightLogic.js" as StraylightLogic

Item {
  id: root
  // Bar host injected by Omarchy.
  property var bar: null
  // Registry identifier for IPC and layout lookup.
  property string moduleName: "araneadev.workspaces"
  // Per-instance shell settings.
  property var settings: ({})
  // Test-only workspace rows for offscreen QML tests.
  property var testWorkspaces: null
  // Test-only focused workspace override.
  property var testFocusedWorkspace: null
  // Preview/capture disables owner reads and compositor dispatch before opening.
  property bool captureActive: testWorkspaces !== null
  // Test-only layout mode; set, it replaces reading the live layout.
  property var testLayoutMode: null
  // The focused workspace's layout: "dwindle", "scrolling" or "floating";
  // empty until its first read returns.
  property string layoutMode: ""
  // Workspace id the running layout read is for.
  property int layoutReadId: -1
  // A refresh arrived while a read was running; read again when it ends.
  property bool layoutStale: false
  // Each workspace's layout, read once: a layout only changes through the
  // layout commands (which refresh) or a config reload.
  property var layoutCache: ({})
  // Bumped by a refresh, so a read that started before it is dropped.
  property int layoutGeneration: 0
  // The generation the running read started in.
  property int layoutReadGeneration: 0
  // The command that prints a workspace's layout; tests swap in a stand-in.
  property var layoutReader: ["omarchy-hyprland-workspace-layout-current"]
  // Whether the overview panel is open.
  property bool panelOpen: false
  // Open state exposed to the panel host.
  readonly property bool opened: panelOpen
  // Read live workspace rows without indexing unstable toplevel objects.
  function liveWorkspaceRows() {
    var values = Hyprland.workspaces ? Hyprland.workspaces.values : []
    var rows = []
    for (let index = 0; index < values.length; index++) {
      let workspace = values[index]
      let toplevels = workspace.toplevels ? workspace.toplevels.values : []
      let windows = Number(toplevels.length || 0) > 0 ? Number(toplevels.length) : workspace.windows
      rows.push({
        id: workspace.id,
        name: workspace.name,
        windows: windows,
        urgent: workspace.urgent || workspace.hasUrgentWindow,
        special: workspace.special
      })
    }
    return rows
  }
  // Raw workspace rows before standard workspace synthesis.
  readonly property var rawWorkspaces: testWorkspaces !== null ? testWorkspaces : liveWorkspaceRows()
  // Workspace rows including standard empty workspaces.
  readonly property var workspaceRows: testWorkspaces !== null ? rawWorkspaces : WorkspaceModel.ensureStandardWorkspaces(rawWorkspaces)
  // Live focused workspace object.
  readonly property var focusedWorkspaceObject: testFocusedWorkspace !== null ? null : Hyprland.focusedWorkspace
  // Numeric focused workspace id.
  readonly property int activeWorkspaceId: testFocusedWorkspace !== null ? Number(testFocusedWorkspace) : (focusedWorkspaceObject ? Number(focusedWorkspaceObject.id) : 0)
  // Normalized workspace state rows.
  readonly property var workspaceStates: WorkspaceModel.normalizeWorkspaces(workspaceRows, activeWorkspaceId, "")
  // Rows shown in the overview panel.
  readonly property var visibleStates: WorkspaceModel.visibleWorkspaces(workspaceStates)
  // Standard workspace indicators shown in the bar.
  readonly property var indicatorDots: WorkspaceModel.indicatorDots(workspaceStates)
  // Decorative motion never controls workspace focus or hit target geometry.
  property bool motionEnabled: Aranea.MotionState.motionEnabled
  // Vertical bars arrange the same fixed workspace targets down their axis.
  readonly property bool vertical: !!root.bar && root.bar.vertical
  // Index of the focused workspace among the fixed bar slots, -1 when absent.
  readonly property int activeIndicatorIndex: {
    for (let i = 0; i < root.indicatorDots.length; i++)
      if (root.indicatorDots[i].active)
        return i
    return -1
  }
  // Length of each workspace tab along the bar.
  readonly property real tabSize: Style.space(20)
  // Thickness of the bar across its axis.
  readonly property real barCross: root.bar ? root.bar.barSize : Style.space(32)
  // Width used by the shell's open-panel indicator.
  readonly property real openPanelIndicatorWidth: button.implicitWidth

  QtObject {
    id: panelCoordinator
    readonly property bool opened: root.panelOpen
    function close() {
      root.close()
    }
    function closeForPopoutSwitch() {
      root.close()
    }
    function switchPanel(direction) {
      return root.switchPanel(direction)
    }
  }

  IpcHandler {
    target: root.moduleName
    function open(): void {
      root.open()
    }
    function close(): void {
      root.close()
    }
    function toggle(): void {
      root.toggle()
    }
  }

  implicitWidth: root.vertical ? Math.max(button.implicitWidth, indicators.implicitWidth) : button.implicitWidth + indicators.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight + indicators.implicitHeight : Math.max(button.implicitHeight, indicators.implicitHeight)
  // Open the overview panel.
  function open() {
    panelOpen = true
  }
  // Close the overview panel.
  function close() {
    panelOpen = false
  }
  // Toggle the overview panel.
  function toggle() {
    panelOpen = !panelOpen
  }
  // Switch to the adjacent panel in the bar.
  function switchPanel(direction) {
    return bar && typeof bar.switchPanelFrom === "function" ? bar.switchPanelFrom(root, direction) : false
  }
  // Show the focused workspace's kept layout, or read it the first time.
  function showActiveLayout() {
    if (root.testLayoutMode !== null) {
      root.layoutMode = String(root.testLayoutMode)
      return
    }
    var kept = root.layoutCache[root.activeWorkspaceId]
    root.layoutMode = kept !== undefined ? kept : ""
    if (kept === undefined)
      readLayout()
  }
  // Read the focused workspace's layout; a request while a read runs is
  // served when that read ends.
  function readLayout() {
    if (root.activeWorkspaceId <= 0)
      return
    if (layoutProc.running) {
      root.layoutStale = true
      return
    }
    root.layoutStale = false
    root.layoutReadId = root.activeWorkspaceId
    root.layoutReadGeneration = root.layoutGeneration
    layoutProc.command = root.layoutReader.concat([String(root.activeWorkspaceId)])
    layoutProc.running = true
  }
  // Forget every kept layout and read the focused one again. The layout
  // commands ask for this through the omarchy.workspaces refresh IPC.
  function refreshLayout() {
    root.layoutCache = ({})
    root.layoutGeneration++
    if (root.testLayoutMode !== null) {
      root.layoutMode = String(root.testLayoutMode)
      return
    }
    readLayout()
  }
  // Every bar's copy re-reads; only the first copy answers the IPC.
  function refreshAllLayouts() {
    var items = bar && typeof bar.moduleWidgets === "function" ? bar.moduleWidgets(root.moduleName) : [root]
    for (let i = 0; i < items.length; i++)
      if (items[i] && typeof items[i].refreshLayout === "function")
        items[i].refreshLayout()
  }
  // Omarchy's folder of per-workspace layouts. The layout commands write or
  // remove a workspace's file there on every change, so watching it keeps
  // the chip right even when Omarchy's stock workspaces widget answered the
  // shared refresh IPC. Empty (no watching) under test fixtures.
  property string layoutStateDir: root.testWorkspaces === null ? (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/workspace-layouts" : ""
  Process {
    id: layoutWatcher
    running: root.layoutStateDir !== ""
    command: ["sh", "-c", "mkdir -p \"$1\" && exec inotifywait -m -q -e close_write,create,delete,move --format %f \"$1\"", "sh", root.layoutStateDir]
    stdout: SplitParser {
      onRead: function (name) {
        layoutSettle.restart()
      }
    }
  }
  // One read after a burst of file changes.
  Timer {
    id: layoutSettle
    interval: 150
    onTriggered: root.refreshLayout()
  }
  // Cycle the focused workspace's layout, as Super + L does; the command
  // asks every bar to refresh when it has applied.
  function cycleLayout() {
    if (root.captureActive && root.testLayoutMode === null)
      return
    if (bar)
      bar.run("omarchy-hyprland-workspace-layout-toggle")
  }
  onActiveWorkspaceIdChanged: showActiveLayout()

  Process {
    id: layoutProc
    stdout: StdioCollector {
      onStreamFinished: {
        var mode = text.trim()
        // A read that started before a refresh may predate the change.
        if (!mode || root.layoutReadGeneration !== root.layoutGeneration)
          return
        root.layoutCache[root.layoutReadId] = mode
        if (root.layoutReadId === root.activeWorkspaceId)
          root.layoutMode = mode
      }
    }
    // Deferred: the process still reports running while it signals exit. A
    // switch shows the new workspace; a refresh for the same one re-reads
    // without blanking the chip meanwhile.
    onExited: {
      if (root.layoutReadId !== root.activeWorkspaceId)
        Qt.callLater(root.showActiveLayout)
      else if (root.layoutStale)
        Qt.callLater(root.readLayout)
    }
  }

  Commons.ShellIpc {
    target: "omarchy.workspaces"
    function refresh(): void {
      root.refreshAllLayouts()
    }
  }

  Connections {
    target: root.testWorkspaces === null ? Hyprland : null
    function onRawEvent(event) {
      if (event && String(event.name) === "configreloaded")
        root.refreshLayout()
    }
  }

  // Focus a workspace through Hyprland.
  function focusWorkspace(id) {
    var target = Number(id)
    if (root.captureActive || !Number.isFinite(target) || !bar)
      return
    bar.run("hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ workspace = \"" + target + "\" })"))
  }
  // Focus a workspace and close the panel.
  function focusPanelWorkspace(id) {
    focusWorkspace(id)
    close()
  }
  // Cycle through visible normal workspaces.
  function cycle(direction) {
    var target = WorkspaceModel.cycleTarget(workspaceStates, activeWorkspaceId, direction)
    if (target !== null)
      focusWorkspace(target)
  }
  // Load the production panel after the bar host is available.
  function loadLivePanel() {
    if (root.testWorkspaces === null && root.bar && panelLoader.item === null)
      panelLoader.setSource(Qt.resolvedUrl("WorkspacePanelHost.qml"), {
        anchorItem: button,
        owner: panelCoordinator,
        bar: root.bar
      })
  }
  onBarChanged: loadLivePanel()
  Component.onCompleted: {
    loadLivePanel()
    refreshLayout()
  }

  WidgetButton {
    id: button
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: root.vertical ? undefined : parent.bottom
    bar: root.bar
    text: "workspace"
    labelVisible: false
    keepSpace: true
    fixedWidth: root.vertical && root.bar ? root.bar.barSize : Style.space(30)
    fixedHeight: root.bar ? root.bar.barSize : Style.space(32)
    tooltipText: "Workspace overview"
    active: root.panelOpen
    horizontalMargin: 7
    onPressed: function (mouseButton) {
      if (mouseButton === Qt.LeftButton)
        root.toggle()
      else if (mouseButton === Qt.MiddleButton)
        root.focusWorkspace(root.activeWorkspaceId)
    }
    onWheelMoved: function (delta) {
      root.cycle(delta > 0 ? -1 : 1)
    }
    // The overview button wears the same slanted chip as the workspaces.
    Shape {
      id: overviewChip
      objectName: "overviewChip"
      readonly property real crossSize: Math.round((root.bar ? root.bar.barSize : Style.space(32)) * 0.62)
      x: root.vertical ? (parent.width - crossSize) / 2 : 0
      y: root.vertical ? 0 : (parent.height - crossSize) / 2
      width: root.vertical ? crossSize : parent.width
      height: root.vertical ? parent.height : crossSize
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: -1
        fillColor: Qt.alpha(root.panelOpen ? Aranea.Straylight.edgeStart : (root.bar ? root.bar.foreground : Commons.Color.foreground), root.panelOpen ? Aranea.Straylight.chipActiveAlpha : Aranea.Straylight.chipAlpha)
        PathPolyline {
          path: {
            var pts = root.vertical ? StraylightLogic.slantPolygon(overviewChip.height, overviewChip.width, Aranea.Straylight.smallCut).map(function (p) {
              return Qt.point(p.y, p.x)
            }) : StraylightLogic.slantPolygon(overviewChip.width, overviewChip.height, Aranea.Straylight.smallCut).map(function (p) {
              return Qt.point(p.x, p.y)
            })
            return pts.concat([pts[0]])
          }
        }
      }
    }
    Text {
      anchors.centerIn: parent
      text: String.fromCodePoint(0xf0bca)
      color: root.bar ? root.bar.foreground : Commons.Color.foreground
      font.family: Aranea.Typography.iconFamily
      font.pixelSize: Style.font.title
      enabled: false
    }
    Rectangle {
      anchors.bottom: parent.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      width: Style.space(18)
      height: Style.space(2)
      radius: height / 2
      color: root.bar ? root.bar.urgent : Commons.Color.accent
      visible: root.panelOpen
    }
  }

  Item {
    id: indicators
    anchors.left: root.vertical ? parent.left : button.right
    anchors.top: root.vertical ? button.bottom : parent.top
    anchors.bottom: root.vertical ? undefined : parent.bottom
    implicitWidth: root.vertical ? root.barCross : Math.max(Style.space(64), indicatorGrid.implicitWidth)
    implicitHeight: root.vertical ? indicatorGrid.implicitHeight : root.barCross
    width: implicitWidth
    height: implicitHeight

    ActiveIndicator {
      objectName: "workspaceActiveIndicator"
      activeIndex: root.activeIndicatorIndex
      vertical: root.vertical
      slotSize: root.tabSize
      slotSpacing: Style.space(1)
      crossSize: root.barCross
      thickness: Style.space(2)
      // The strand is the focused tab's lit edge: tab-long, on the tab's
      // inner edge (bottom, or the inner side of a vertical bar).
      length: root.tabSize - Aranea.Straylight.smallCut
      edgeShift: Aranea.Straylight.smallCut / 2
      edgeInset: Math.round((root.barCross - Math.round(root.barCross * 0.62)) / 2)
      presented: root.visible && (!root.bar || !root.bar.barHidden) && (!root.Window.window || root.Window.window.visible)
      motionEnabled: root.motionEnabled
      color: Aranea.Straylight.edgeStart
    }
    Grid {
      id: indicatorGrid
      z: 1
      anchors.left: parent.left
      anchors.verticalCenter: root.vertical ? undefined : parent.verticalCenter
      columns: root.vertical ? 1 : Math.max(1, root.indicatorDots.length)
      spacing: Style.space(1)
      Repeater {
        model: root.indicatorDots
        delegate: WorkspaceTab {
          required property var modelData
          objectName: "workspaceTab" + modelData.id
          bar: root.bar
          dot: modelData
          slotSize: root.tabSize
          layoutMode: root.layoutMode
          onPressed: function (mouseButton) {
            if (mouseButton !== Qt.LeftButton)
              return
            if (modelData.active)
              root.cycleLayout()
            else
              root.focusWorkspace(modelData.id)
          }
        }
      }
    }
  }

  component PanelContent: Item {
    // The normalized workspace rows rendered by the panel.
    property var workspaceStates: []
    // Row index of the keyboard cursor, -1 for none.
    property int cursorIndex: -1
    // Emitted to focus a workspace.
    signal focusWorkspace(int id)
    // Emitted when a real pointer move lands on row INDEX.
    signal rowHovered(int index)
    implicitWidth: contentObject.implicitWidth
    implicitHeight: contentObject.implicitHeight
    // Resets the inner panel's pointer gate; forwarded so a host's key
    // handling can disarm it without reaching into the panel directly.
    function disarmPointer() {
      contentObject.disarmPointer()
    }
    WorkspacePanel {
      id: contentObject
      anchors.fill: parent
      workspaceStates: parent.workspaceStates
      cursorIndex: parent.cursorIndex
      onFocusWorkspace: function (id) {
        parent.focusWorkspace(id)
      }
      onRowHovered: function (index) {
        parent.rowHovered(index)
      }
    }
  }

  component TestPanelHost: Item {
    id: testHost
    // The normalized workspace rows rendered by the panel.
    property var workspaceStates: []
    // Key of the cursor's workspace (WorkspaceModel.workspaceKey, "" for
    // none); only the keyboard places it, hover never does.
    property string cursorKey: ""
    // True while the keyboard drives the cursor; any pointer use clears
    // it. The mint outline shows only then, and the first key only
    // reveals it.
    property bool keyboardCursor: false
    // Row index of cursorKey, drawn with the mint outline only while the
    // keyboard shows it (WorkspaceModel.outlineIndex).
    readonly property int cursorIndex: WorkspaceModel.outlineIndex(testHost.workspaceStates, testHost.cursorKey, testHost.keyboardCursor)
    // Row index of cursorKey whether or not it is shown, -1 when none.
    readonly property int cursorRow: WorkspaceModel.indexOfKey(testHost.workspaceStates, testHost.cursorKey)
    // A workspace that went away takes the cursor with it (after the
    // change settles, so cursorRow never re-evaluates inside its own
    // change signal).
    onCursorRowChanged: if (testHost.cursorRow < 0 && testHost.cursorKey)
      Qt.callLater(testHost.dropLostCursor)

    // Clears cursorKey when it no longer names a shown workspace.
    function dropLostCursor() {
      if (testHost.cursorRow < 0)
        testHost.cursorKey = ""
    }
    // Whether the test host counts as open.
    property bool open: false
    // Emitted to focus a workspace.
    signal focusWorkspace(int id)
    implicitWidth: contentObject.implicitWidth
    implicitHeight: contentObject.implicitHeight
    // A fresh open starts with the cursor hidden; the first key reveals it.
    onOpenChanged: {
      contentObject.disarmPointer()
      testHost.cursorKey = ""
      testHost.keyboardCursor = false
    }
    Aranea.KeyboardInputFrame {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function (direction) {
        contentObject.disarmPointer()
        root.switchPanel(direction)
      }
      onMoveRequested: function (dx, dy) {
        contentObject.disarmPointer()
        if (dy !== 0) {
          let next = WorkspaceModel.cursorMove(testHost.workspaceStates, testHost.cursorKey, testHost.keyboardCursor, dy)
          testHost.cursorKey = next.key
          testHost.keyboardCursor = next.keyboard
        }
      }
      onActivateRequested: {
        contentObject.disarmPointer()
        var press = WorkspaceModel.cursorPress(testHost.workspaceStates, testHost.cursorKey, testHost.keyboardCursor)
        testHost.cursorKey = press.key
        testHost.keyboardCursor = press.keyboard
        if (press.row)
          testHost.focusWorkspace(press.row.id)
      }
      PanelContent {
        id: contentObject
        anchors.fill: parent
        workspaceStates: testHost.workspaceStates
        cursorIndex: testHost.cursorIndex
        onFocusWorkspace: function (id) {
          testHost.focusWorkspace(id)
        }
      }
    }
  }

  Component {
    id: testPanelHost
    TestPanelHost {
      objectName: "testPanelHost"
    }
  }
  Loader {
    id: panelLoader
    sourceComponent: root.testWorkspaces !== null ? testPanelHost : null
    // Both WorkspacePanelHost and the inert test host expose this interface.
    readonly property var loadedItem: item
    onLoaded: {
      loadedItem.workspaceStates = Qt.binding(function () {
        return root.visibleStates
      })
      loadedItem.open = Qt.binding(function () {
        return root.panelOpen
      })
    }
  }
  Connections {
    target: panelLoader.item
    function onFocusWorkspace(id) {
      root.focusPanelWorkspace(id)
    }
  }
}
