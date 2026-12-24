// Health panel composition. The plugin host owns lifecycle, expansion and keys.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../araneadev.shared" as Aranea
import "HealthLogic.js" as HealthLogic
import "HealthSummaryLogic.js" as SummaryLogic

Item {
  id: root
  // Spatial motion policy, overridable by static previews and input fixtures.
  property bool motionEnabled: Aranea.MotionState.motionEnabled
  // Whether a health service with metrics is published.
  property bool available: false
  // Host-owned page: "overview" or "issues".
  property string page: "overview"
  // Existing health severity from the service.
  property string status: "healthy"
  // All actionable problems in service order.
  property var problems: []
  // The service metrics, or null while unavailable.
  property var metrics: null
  // Whether the owning dropdown is open.
  property bool active: false
  // Host-owned key of the current keyboard target.
  property string cursorKey: ""
  // Whether the keyboard outline is currently shown.
  property bool keyboardCursor: false
  // Host-owned Resource details expansion state.
  property bool resourcesExpanded: true
  // Host-owned Processes expansion state.
  property bool processesExpanded: false
  // Attention foreground token.
  readonly property color amber: Aranea.DesignTokens.attention
  // Availability-aware identity glyph foreground.
  readonly property color statusColor: !available ? Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity) : status === "critical" ? Aranea.DesignTokens.urgent : status === "attention" ? root.amber : Aranea.DesignTokens.ceremony
  // Reports a settled, keyed problem activation.
  signal problemActivated(int index, string key)
  // Requests a host-owned page change.
  signal pageRequested(string page)
  // Requests a host-owned Resource details toggle.
  signal resourcesToggleRequested
  // Requests a host-owned Processes toggle.
  signal processesToggleRequested
  implicitHeight: content.implicitHeight
  width: Style.space(380)
  height: implicitHeight
  // Host-owned content budget excludes the popup's padding and borders.
  property real maxContentHeight: Infinity
  // Fixed identity, decision and hint budget, including section spacing.
  readonly property real fixedContentHeight: header.implicitHeight + tabs.implicitHeight + (decision.visible ? decision.implicitHeight : 0) + keyHint.implicitHeight + Style.space(12) * (decision.visible ? 4 : 3)
  // Height left for problems, compact resources and optional details.
  readonly property real maxScrollHeight: Math.max(0, root.maxContentHeight - root.fixedContentHeight)
  // The capped body viewport, used by the host to reset scroll on close.
  readonly property alias scrollViewport: bodyScroll
  // The keyed problem rows and shared pointer settling gate.
  readonly property alias problemsView: problemsSection
  // The resource disclosure and its heading target.
  readonly property alias resourcesDisclosure: resourcesDetails
  // The process disclosure and its heading target.
  readonly property alias processesDisclosure: processesDetails

  // Stamps shifted content for both problem rows and disclosure headings.
  function noteLayoutChange() {
    problemsSection.noteLayoutChange()
  }
  // Clears stale pointer samples before keyboard navigation.
  function disarmPointer() {
    problemsSection.disarmPointer()
  }
  // The height of a disclosure heading, excluding its expanded content.
  function headingHeight(section) {
    return section.headingHeight
  }
  // Keep keyed targets reachable when problem lists or details overflow.
  function ensureCursorVisible(): void {
    if (!root.keyboardCursor)
      return
    var target = root.cursorKey === "details:resources" ? resourcesDetails : root.cursorKey === "details:processes" ? processesDetails : problemsSection.rowAt(HealthLogic.indexOfKey(root.problems, root.cursorKey))
    if (!target)
      return
    var top = target.mapToItem(bodyContent, 0, 0).y
    var targetHeight = root.cursorKey.indexOf("details:") === 0 ? root.headingHeight(target) : target.height
    var maxY = Math.max(0, bodyScroll.contentHeight - bodyScroll.height)
    if (top < bodyScroll.contentY)
      bodyScroll.contentY = Math.max(0, top)
    else if (top + targetHeight > bodyScroll.contentY + bodyScroll.height)
      bodyScroll.contentY = Math.min(maxY, top + targetHeight - bodyScroll.height)
  }
  // Same-height reorders still move the keyed target outside the viewport.
  readonly property string problemLayout: HealthLogic.problemKeys(root.problems)
  onProblemLayoutChanged: Qt.callLater(root.ensureCursorVisible)
  onCursorKeyChanged: Qt.callLater(root.ensureCursorVisible)
  onKeyboardCursorChanged: Qt.callLater(root.ensureCursorVisible)

  onPageChanged: {
    bodyScroll.contentY = 0
    root.noteLayoutChange()
  }
  onResourcesExpandedChanged: {
    root.noteLayoutChange()
    Qt.callLater(root.ensureCursorVisible)
  }
  onProcessesExpandedChanged: {
    root.noteLayoutChange()
    Qt.callLater(root.ensureCursorVisible)
  }
  ColumnLayout {
    id: content
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    spacing: Style.space(12)
    onImplicitHeightChanged: problemsSection.noteLayoutChange()

    Aranea.DropdownHeader {
      id: header

      surfaceLabel: "VITALS // SYSTEM"
      refined: true
      Layout.fillWidth: true
      glyph: String.fromCodePoint(0xf05f6)
      glyphColor: root.statusColor
      title: root.metrics && root.metrics.hostname ? root.metrics.hostname : "Health"
      caption: root.metrics && root.metrics.uptime ? root.metrics.uptime : ""
    }

    HealthTabs {
      id: tabs
      Layout.fillWidth: true
      page: root.page
      issueCount: root.problems.length
      issueColor: root.statusColor
      onPageRequested: function (page) {
        root.pageRequested(page)
      }
    }

    Text {
      id: decision
      objectName: "healthDecision"
      Layout.fillWidth: true
      visible: root.page === "overview" || !root.available
      text: SummaryLogic.summaryFor(root.available, root.status, root.problems).label
      color: root.statusColor
      // Host font tokens are dynamic QObject properties.
      // qmllint disable missing-property
      font.family: Aranea.Typography.uiFamily
      font.pixelSize: Style.font.bodySmall
      // qmllint enable missing-property
      elide: Text.ElideRight
    }

    Flickable {
      id: bodyScroll
      objectName: "healthScroll"
      Layout.fillWidth: true
      Layout.preferredHeight: Math.min(bodyContent.implicitHeight, root.maxScrollHeight)
      contentWidth: width
      contentHeight: bodyContent.implicitHeight
      clip: true
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds
      onContentYChanged: problemsSection.noteLayoutChange()
      onHeightChanged: {
        problemsSection.noteLayoutChange()
        Qt.callLater(root.ensureCursorVisible)
      }

      ColumnLayout {
        id: bodyContent
        width: bodyScroll.width
        spacing: Style.space(12)
        onImplicitHeightChanged: {
          problemsSection.noteLayoutChange()
          Qt.callLater(root.ensureCursorVisible)
        }

        HealthProblemsSection {
          id: problemsSection
          visible: root.available && root.page === "issues"
          Layout.fillWidth: true
          problems: root.problems
          hostContentHeight: content.implicitHeight
          cursor: HealthLogic.outlineIndex(root.problems, root.cursorKey, root.keyboardCursor)
          amber: root.amber
          onProblemActivated: function (index, key) {
            root.problemActivated(index, key)
          }
        }

        HealthSummary {
          Layout.fillWidth: true
          visible: root.page === "overview" && !root.resourcesExpanded
          available: root.available
          metrics: root.metrics
          showHealth: false
        }

        Aranea.DisclosureSection {
          id: resourcesDetails
          visible: root.page === "overview"
          Layout.fillWidth: true
          title: "Resource details"
          motionEnabled: root.motionEnabled
          expanded: root.resourcesExpanded
          keyboardFocused: root.keyboardCursor && root.cursorKey === "details:resources"
          pointerGate: problemsSection.pointerGate
          onToggleRequested: {
            root.resourcesToggleRequested()
          }
          HealthResourceSection {
            width: parent.width
            metrics: root.metrics
            active: root.active && root.resourcesExpanded
          }
        }

        Aranea.DisclosureSection {
          id: processesDetails
          visible: root.page === "overview"
          Layout.fillWidth: true
          title: "Processes"
          motionEnabled: root.motionEnabled
          expanded: root.processesExpanded
          keyboardFocused: root.keyboardCursor && root.cursorKey === "details:processes"
          pointerGate: problemsSection.pointerGate
          onToggleRequested: {
            root.processesToggleRequested()
          }
          HealthProcessSection {
            width: parent.width
            cpuProcesses: root.metrics && root.metrics.topProcs ? root.metrics.topProcs.cpu : []
            memoryProcesses: root.metrics && root.metrics.topProcs ? root.metrics.topProcs.mem : []
          }
        }
      }
    }

    Aranea.KeyHintStrip {
      id: keyHint
      objectName: "keyHint"
      Layout.fillWidth: true
      text: HealthLogic.keyHint()
    }
  }
}
