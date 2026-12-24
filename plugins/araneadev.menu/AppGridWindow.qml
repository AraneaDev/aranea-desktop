// Window of the Aranea app grid: the pickers' card with every app on it.
// AppGrid.qml (state and keys) creates it and passes itself as `root`.
// Host Style exposes dynamic QObject tokens; PanelWindow is provided at runtime.
// qmllint disable missing-property
// qmllint disable uncreatable-type
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Ui
import "../araneadev.shared" as Aranea
import "AppGridLogic.js" as Logic

PanelWindow {
  id: panel

  // Owning AppGrid entry holding the apps and state.
  required property var root
  // Narrowest cell; the columns share what is left over.
  readonly property int minimumCellWidth: Style.space(112)
  // Cell height: icon, two lines of name and their margins.
  readonly property int cellHeight: Style.space(118)
  // Card width: seven columns, capped inside the screen gaps.
  readonly property int cardWidth: Math.min(minimumCellWidth * 7 + Style.spacing.panelPadding * 2, panel.width - Style.gapsOut * 2)
  // Card height, capped inside the screen gaps.
  readonly property int cardHeight: Math.min(Style.space(644), panel.height - Style.gapsOut * 2)

  // Gives keyboard focus to the key handler.
  function focusKeys(): void {
    keyCatcher.forceActiveFocus()
  }

  // Scrolls the app at index into view; hover waits for a real move.
  function reveal(index: int): void {
    pointerGateObject.layoutChanged()
    if (panel.root.apps.length > 0)
      appView.positionViewAtIndex(index, GridView.Contain)
  }

  // Preselects "cancel" in the uninstall prompt.
  function resetConfirm(): void {
    uninstallConfirm.selectedIndex = 0
  }

  // Lets the uninstall prompt handle a key; true when it did.
  function confirmHandleKey(event): bool {
    return uninstallConfirm.handleKey(event)
  }

  PointerMoveGate {
    id: pointerGateObject
    // When the cells last moved; HoverTint drops its fill on a change.
    property real layoutChangedAt: 0
    // Records a scroll or a new set of apps.
    function layoutChanged(): void {
      pointerGateObject.layoutChangedAt = Date.now()
      pointerGateObject.reset()
    }
    referenceItem: card
  }

  Aranea.OverlayRevealGate {
    id: revealGate
    window: panel
    active: panel.visible
  }

  Aranea.SurfaceMotion {
    id: surfaceMotion
    opened: panel.root.opened
    motionEnabled: panel.root.style.motionEnabled
  }

  visible: surfaceMotion.present
  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  color: "transparent"
  // Omarchy's own name for this surface, so its no-animation rule holds.
  WlrLayershell.namespace: "omarchy-dock-apps"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: surfaceMotion.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  mask: Region {
    width: surfaceMotion.opened ? panel.width : 0
    height: surfaceMotion.opened ? panel.height : 0
  }
  exclusionMode: ExclusionMode.Ignore

  Rectangle {
    anchors.fill: parent
    color: panel.root.style.scrim
    opacity: surfaceMotion.opacity
  }

  // A click beside the card closes the right-click menu first, then the grid.
  MouseArea {
    anchors.fill: parent
    enabled: surfaceMotion.opened
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: {
      if (panel.root.menuEntry)
        panel.root.menuEntry = null
      else
        panel.root.close()
    }
  }

  Aranea.SurfaceCard {
    id: card
    scale: surfaceMotion.scale
    opacity: surfaceMotion.opacity
    enabled: surfaceMotion.opened
    width: panel.cardWidth
    height: panel.cardHeight
    anchors.centerIn: parent
    contentPadding: Style.spacing.panelPadding

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: panel.root.menuEntry = null
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      z: panel.root.uninstallEntry ? 20 : 0
      focus: true

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function (event) {
        if (panel.root.handleKey(event))
          event.accepted = true
      }

      Aranea.SpringConfirmDialog {
        id: uninstallConfirm
        anchors.fill: parent
        opened: panel.root.uninstallEntry !== null
        motionEnabled: panel.root.style.motionEnabled
        message: "Do you want to uninstall " + panel.root.nameOf(panel.root.uninstallEntry) + "?"
        confirmText: "Uninstall"
        foreground: panel.root.style.foreground
        scrim: panel.root.style.scrim
        selectedBackground: panel.root.style.selectedBackground
        selectedText: panel.root.style.selectedText
        fontFamily: panel.root.style.fontFamily
        onCanceled: panel.root.cancelUninstall()
        onConfirmed: panel.root.confirmUninstall()
      }
    }

    Aranea.OverlayChrome {
      refined: true
      anchors.fill: parent
      anchors.topMargin: card.contentTopInset
      anchors.rightMargin: card.contentRightInset
      anchors.bottomMargin: card.contentBottomInset
      anchors.leftMargin: card.contentLeftInset
      title: "APPS"
      subtitle: panel.root.subtitle
      counts: panel.root.apps.length + " SHOWN"
      searchText: panel.root.filterText
      searchPlaceholder: "Search apps…"
      hints: panel.root.hints
      fontFamily: panel.root.style.fontFamily
      foreground: panel.root.style.foreground
      accent: panel.root.style.selectedText

      GridView {
        id: appView
        objectName: "appGrid"
        // Columns that fit; they share the width, so both edges line up.
        readonly property int columns: Logic.columnsFor(width, panel.minimumCellWidth, 7)
        width: parent.width
        // Whole rows only, so no icon is cut in half at rest.
        height: Math.max(1, Math.floor(parent.height / panel.cellHeight)) * panel.cellHeight
        model: panel.root.apps
        clip: true
        cellWidth: Math.floor(width / columns)
        cellHeight: panel.cellHeight
        boundsBehavior: Flickable.StopAtBounds

        onColumnsChanged: panel.root.columns = columns
        onHeightChanged: panel.root.visibleRows = Math.max(1, Math.floor(height / cellHeight))
        onContentYChanged: {
          panel.root.menuEntry = null
          pointerGateObject.layoutChanged()
        }

        WheelHandler {
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          target: null
          onWheel: function (event) {
            var delta = event.pixelDelta.y * Style.touchpadScrollFactor || event.angleDelta.y / 120 * panel.cellHeight
            var bottom = appView.originY + Math.max(0, appView.contentHeight - appView.height)
            appView.contentY = Math.max(appView.originY, Math.min(bottom, appView.contentY - delta))
            event.accepted = true
          }
        }

        delegate: AppGridCell {
          id: cell
          required property int index
          required property var modelData

          width: appView.cellWidth
          height: appView.cellHeight
          style: panel.root.style
          iconSource: panel.root.iconOf(modelData)
          label: panel.root.nameOf(modelData)
          selected: index === panel.root.selectedIndex
          hoverActive: !panel.root.menuEntry
          pointerGate: pointerGateObject
          onActivated: {
            if (panel.root.menuEntry)
              panel.root.menuEntry = null
            else
              panel.root.launch(modelData)
          }
          onMenuRequested: function (x, y) {
            var at = cell.mapToItem(appMenu.parent, x, y)
            panel.root.openMenu(cell.index)
            // Inside the card, in line with its content.
            appMenu.x = Math.min(at.x, card.x + card.width - card.contentRightInset - appMenu.width)
            appMenu.y = Math.min(at.y, card.y + card.height - card.contentBottomInset - appMenu.height)
          }
        }
      }

      Aranea.EmptyState {
        anchors.centerIn: parent
        width: parent.width
        visible: panel.root.apps.length === 0
        imageSource: Aranea.RuntimePaths.glyphUrl
        thread: true
        fontFamily: panel.root.style.fontFamily
        message: "No apps match \"" + panel.root.filterText + "\""
      }
    }
  }

  AppGridMenu {
    id: appMenu
    objectName: "appGridMenu"
    root: panel.root
  }
}
