// The notification toasts: one PanelWindow per output (Variants on
// Quickshell.screens) holding the stacked toast cards. Service.qml creates
// it with itself as `root` unless windowEnabled is off (tests).
//
// Passive until an explicit notification shortcut requests keyboard control.
// One output then owns focus until Escape, an action, removal or teardown.

pragma ComponentBehavior: Bound

import QtQuick
import "../araneadev.shared" as Aranea
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons

import "components"
import "NotificationLogic.js" as NotificationLogic

Scope {
  id: toasts

  // The notification service (Service.qml): popup model, timing and actions.
  required property var root

  // Native output boundary. Ownership stays on the chosen output for the
  // session, even if another application changes the focused monitor.
  property var outputScreens: Quickshell.screens
  // Output currently focused by Hyprland, used only when acquiring ownership.
  property string focusedOutputName: Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name) : ""
  // Chosen output retains keyboard ownership for the complete session.
  property string keyboardOutputName: ""
  // Instantiated native surfaces are the candidates for keyboard ownership.
  readonly property var surfaces: outputVariants.instances

  // Choose one existing focused output, falling back to the first output.
  function acquireKeyboard(): void {
    keyboardOutputName = ""
    if (!root.keyboardMode)
      return
    if (!surfaces.length) {
      root.stopKeyboard()
      return
    }
    let selected = surfaces[0].screen
    for (let i = 0; i < surfaces.length; i++) {
      if (String(surfaces[i].screen.name) === focusedOutputName) {
        selected = surfaces[i].screen
        break
      }
    }
    keyboardOutputName = String(selected.name)
  }

  onOutputScreensChanged: {
    if (root.keyboardMode && keyboardOutputName) {
      let present = false
      for (let i = 0; i < outputScreens.length; i++)
        present = present || String(outputScreens[i].name) === keyboardOutputName
      if (!present)
        root.stopKeyboard()
    }
  }
  Connections {
    target: toasts.root
    function onKeyboardModeChanged() {
      toasts.acquireKeyboard()
    }
  }
  Component.onCompleted: acquireKeyboard()
  Component.onDestruction: root.stopKeyboard()

  Variants {
    id: outputVariants
    objectName: "notificationToastOutputs"
    model: toasts.outputScreens

    PanelWindow {
      id: popupWindow
      objectName: "notificationToastWindow"
      required property var modelData
      screen: modelData
      visible: toasts.root.popupModel.count > 0

      WlrLayershell.namespace: "omarchy-notifications"
      WlrLayershell.layer: WlrLayer.Overlay
      readonly property bool takesKeyboard: toasts.root.keyboardMode && toasts.keyboardOutputName === String(modelData.name)
      WlrLayershell.keyboardFocus: takesKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      readonly property var popupPlacement: NotificationLogic.popupPlacement(toasts.root.barPosition, toasts.root.barClearance, Style.gapsOut)

      // Full-screen, fixed-size surface (like the OSD overlay). Adding or
      // removing a toast changes only the content inside; the Wayland surface
      // never resizes, so the compositor can't briefly scale a stale buffer --
      // which is what stretched/squished the cards during count changes.
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      // Keep the surface click-through except over the toast column, so the
      // rest of the (invisible) full-screen overlay never eats input.
      mask: Region {
        item: popupColumn
      }

      Item {
        id: keyCatcher
        objectName: "notificationToastKeys"
        focus: popupWindow.takesKeyboard
        onFocusChanged: if (focus)
          forceActiveFocus()
        Keys.onPressed: function (event) {
          event.accepted = toasts.root.keyboardPressed(event.key, event.text)
        }
      }

      ColumnLayout {
        id: popupColumn
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: popupWindow.popupPlacement.margins.top
        anchors.rightMargin: popupWindow.popupPlacement.margins.right
        spacing: Style.space(8)

        Repeater {
          model: toasts.root.popupModel

          // The delegate is a slot Item that owns lifetime timer state. The
          // actual visuals live in NotificationCard, which the history panel
          // also reuses.
          delegate: Item {
            id: cardSlot
            objectName: "notificationToastSlot"
            required property int index
            required property string app
            required property string appIcon
            required property string summary
            required property string body
            required property string image
            required property string glyph
            required property string execActions
            required property int urgency
            required property double expireTimeout
            required property double timestamp
            required property int originalId
            // The notification service, read once so the delegate's calls stay short.
            readonly property var svc: toasts.root
            // Hint updates and sender lifetime both invalidate an old press.
            readonly property var actionView: ({
                hint: cardSlot.execActions,
                revision: cardSlot.svc.actionsRevision,
                buttons: cardSlot.svc.actionsFor(cardSlot.originalId),
                clickable: cardSlot.svc.popupHasMeaningfulClick(cardSlot.originalId)
              })

            // Each card sizes itself based on mode (text vs media); the slot
            // tracks the card so the column auto-fits to whichever is widest.
            Layout.preferredWidth: card.implicitWidth
            Layout.alignment: Qt.AlignRight
            implicitHeight: card.implicitHeight

            readonly property real lifetime: cardSlot.svc.durationFor(cardSlot.urgency, cardSlot.expireTimeout)
            property real remainingLifetime: 1.0
            // Key shared by this toast's copies on every screen.
            readonly property string holdKey: String(cardSlot.timestamp) + "-" + String(cardSlot.originalId)
            // This copy is hovered or dragged.
            readonly property bool held: card.hovered || card.dragging
            onHeldChanged: cardSlot.svc.holdPopup(cardSlot.holdKey, cardSlot.held)
            Component.onDestruction: if (cardSlot.held)
              cardSlot.svc.holdPopup(cardSlot.holdKey, false)
            readonly property bool ticking: cardSlot.lifetime > 0 && !cardSlot.svc.popupHeld(cardSlot.holdKey)

            // A client updating this notification in place rewrites the row
            // under the card (see refreshPopup). New text deserves a full look,
            // so the countdown starts over instead of running out the clock the
            // superseded text was already most of the way through. Delegates
            // keep their own row as the model changes around them, so only a
            // real content change lands here.
            onSummaryChanged: cardSlot.remainingLifetime = 1.0
            onBodyChanged: cardSlot.remainingLifetime = 1.0
            onImageChanged: cardSlot.remainingLifetime = 1.0

            Timer {
              interval: 50
              repeat: true
              running: cardSlot.ticking
              onTriggered: {
                if (cardSlot.lifetime <= 0)
                  return
                cardSlot.remainingLifetime -= 50.0 / cardSlot.lifetime
                if (cardSlot.remainingLifetime <= 0) {
                  cardSlot.remainingLifetime = 0
                  cardSlot.svc.expirePopup(cardSlot.index)
                }
              }
            }

            Aranea.SurfaceMotion {
              id: entrance
              opened: true
              motionEnabled: cardSlot.svc.motionEnabled
            }

            NotificationCard {
              id: card
              surfaceStyle: "straylight"
              scale: entrance.scale
              opacity: entrance.opacity
              anchors.right: parent.right
              app: cardSlot.app
              appIcon: cardSlot.appIcon
              summary: cardSlot.summary
              body: cardSlot.body
              image: cardSlot.image
              urgency: cardSlot.urgency
              cornerRadius: cardSlot.svc.cornerRadius
              fontFamily: Aranea.Typography.uiFamily
              glyph: cardSlot.glyph
              actions: cardSlot.actionView.buttons
              keyboardChoices: cardSlot.svc.keyboardMode && cardSlot.svc.keyboardOriginalId === cardSlot.originalId
              keyboardClick: cardSlot.actionView.clickable
              keyboardChoice: cardSlot.svc.keyboardChoice
              hasCursor: keyboardChoices

              motionEnabled: cardSlot.svc.motionEnabled

              onCloseRequested: cardSlot.svc.dismissPopup(cardSlot.index)
              onSwipeDismissed: cardSlot.svc.dismissPopup(cardSlot.index)
              onActionRequested: function (actionIndex) {
                cardSlot.svc.invokePopupAction(cardSlot.originalId, actionIndex)
              }
              onCardClicked: cardSlot.svc.invokePopupDefault(cardSlot.index)
            }
          }
        }
      }
    }
  }
}
