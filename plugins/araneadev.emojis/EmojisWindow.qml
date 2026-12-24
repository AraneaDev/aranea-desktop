// Window of the Aranea emoji picker: SurfaceCard + OverlayChrome grid with
// Straylight FocusFrame selection and PointerMoveGate hover handling.
// Created by Emojis.qml when running on-screen; tests leave it out.
// Host Style.font exposes dynamic QObject tokens; PanelWindow is provided at runtime.
// qmllint disable missing-property
// qmllint disable uncreatable-type
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../araneadev.shared" as Aranea

PanelWindow {
  id: panel

  // Owning Emojis entry holding catalog and state.
  required property var root
  // Card width capped inside screen gaps.
  property int cardWidth: Math.min(Style.space(460), panel.width - Style.gapsOut * 2)
  // Card height capped inside screen gaps.
  property int cardHeight: Math.min(Style.space(520), panel.height - Style.gapsOut * 2)

  // Gives keyboard focus to the emoji key handler.
  function focusKeys(): void {
    keyCatcher.forceActiveFocus()
  }

  // Scrolls the grid so index is visible.
  function reveal(index: int): void {
    if (panel.root.filteredEmojis.length > 0)
      resultGrid.positionViewAtIndex(index, GridView.Contain)
  }

  // Disarms pointer hover until the mouse moves.
  function disarmPointer(): void {
    pointerGateObject.reset()
  }

  PointerMoveGate {
    id: pointerGateObject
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
    motionEnabled: panel.root.motionEnabled
  }

  visible: surfaceMotion.present
  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  color: "transparent"
  WlrLayershell.namespace: "omarchy-emojis"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: surfaceMotion.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  mask: Region {
    width: surfaceMotion.opened ? panel.width : 0
    height: surfaceMotion.opened ? panel.height : 0
  }
  exclusionMode: ExclusionMode.Ignore

  Rectangle {
    anchors.fill: parent
    color: panel.root.scrim
    opacity: surfaceMotion.opacity
  }

  MouseArea {
    anchors.fill: parent
    enabled: surfaceMotion.opened
    onClicked: panel.root.dismiss()
  }

  Aranea.SurfaceCard {
    id: card
    scale: surfaceMotion.scale
    opacity: surfaceMotion.opacity
    enabled: surfaceMotion.opened
    width: panel.cardWidth
    height: panel.cardHeight
    anchors.centerIn: parent
    contentPadding: panel.root.contentMargin

    MouseArea {
      anchors.fill: parent
      onClicked: {}
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function (event) {
        if (panel.root.handleKey(event))
          event.accepted = true
      }
    }

    Aranea.OverlayChrome {
      refined: true
      anchors.fill: parent
      anchors.topMargin: card.contentTopInset
      anchors.rightMargin: card.contentRightInset
      anchors.bottomMargin: card.contentBottomInset
      anchors.leftMargin: card.contentLeftInset
      title: "EMOJIS"
      subtitle: panel.root.activeDescription
      counts: panel.root.filteredEmojis.length + " SHOWN"
      searchText: panel.root.filterText
      searchPlaceholder: Commons.I18n.t("emojis.search")
      hints: panel.root.opened ? panel.root.hints : ""
      fontFamily: panel.root.fontFamily
      foreground: panel.root.foreground
      accent: panel.root.selectedText

      Item {
        anchors.fill: parent

        GridView {
          id: resultGrid
          objectName: "emojiGrid"
          anchors.fill: parent
          model: panel.root.filteredEmojis
          clip: true
          // The columns share the full width, so both edges line up with the search field.
          cellWidth: Math.max(panel.root.cellWidth, Math.floor(width / panel.root.columns))
          cellHeight: panel.root.cellHeight
          boundsBehavior: Flickable.StopAtBounds

          onWidthChanged: panel.root.columns = Math.max(1, Math.floor(width / Math.max(1, panel.root.cellWidth)))
          onHeightChanged: panel.root.visibleRows = Math.max(1, Math.floor(height / Math.max(1, cellHeight)))

          WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            target: null
            onWheel: function (event) {
              var delta = event.pixelDelta.y * Style.touchpadScrollFactor || event.angleDelta.y / 120 * panel.root.cellHeight * 3
              if (delta === 0)
                return
              pointerGateObject.reset()
              var bottom = resultGrid.originY + Math.max(0, resultGrid.contentHeight - resultGrid.height)
              resultGrid.contentY = Math.max(resultGrid.originY, Math.min(bottom, resultGrid.contentY - delta))
              event.accepted = true
            }
          }

          delegate: Item {
            id: cell
            required property int index
            required property var modelData

            readonly property bool hasCursor: panel.root.cursorActive && index === panel.root.selectedIndex

            width: resultGrid.cellWidth
            height: panel.root.cellHeight

            Rectangle {
              anchors.fill: parent
              anchors.margins: Style.space(2)
              color: cell.hasCursor ? Util.alpha(panel.root.selectedText, Aranea.Straylight.selectionAlpha) : cellMouse.containsMouse ? Util.alpha(panel.root.foreground, Aranea.Straylight.hoverAlpha) : "transparent"
            }

            Aranea.FocusFrame {
              anchors.fill: parent
              anchors.margins: Style.space(2)
              focused: cell.hasCursor
            }

            Text {
              textFormat: Text.PlainText
              text: cell.modelData.e
              font.family: panel.root.fontFamily
              font.pixelSize: Style.font.display
              anchors.centerIn: parent
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
            }

            MouseArea {
              id: cellMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onPositionChanged: function (mouse) {
                if (!pointerGateObject.moved(cellMouse, mouse))
                  return
                panel.root.cursorActive = true
                panel.root.selectedIndex = cell.index
              }
              onClicked: {
                panel.root.cursorActive = true
                panel.root.selectedIndex = cell.index
                panel.root.activateIndex(cell.index)
              }
            }
          }
        }

        Aranea.EmptyState {
          anchors.centerIn: parent
          width: parent.width - 2 * panel.root.contentMargin
          visible: panel.root.emojisLoaded && panel.root.filteredEmojis.length === 0
          imageSource: Aranea.RuntimePaths.glyphUrl
          thread: true
          message: Commons.I18n.t("emojis.noMatches").arg(panel.root.filterText)
        }
      }
    }
  }
}
