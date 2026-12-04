// Exercises confirmation key semantics, input release and reversible card motion.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.shared" as Aranea

ShellRoot {
  QmlTest {
    id: t
  }
  FloatingWindow {
    visible: true
    width: 500
    height: 400
    Aranea.SpringConfirmDialog {
      id: dialog
      anchors.fill: parent
      property int confirmations: 0
      property int cancellations: 0
      onConfirmed: {
        confirmations++
        opened = false
      }
      onCanceled: {
        cancellations++
        opened = false
      }
    }
  }
  FloatingWindow {
    visible: true
    width: 500
    height: 400
    // A dialog over a Straylight glass card, as the menu and clipboard host it.
    Aranea.SpringConfirmDialog {
      id: glassDialog
      anchors.fill: parent
      surfaceStyle: "straylight"
      motionEnabled: false
    }
  }
  Component.onCompleted: t.step(50, function () {
    t.check(!dialog.visible && !dialog.enabled, 'closed confirmation owns no input')
    dialog.opened = true
    t.equal(dialog.selectedIndex, 1, 'confirmation preserves upstream default selection')
    dialog.handleKey({
      key: Qt.Key_Left
    })
    t.equal(dialog.selectedIndex, 0, 'left changes confirmation selection')
    dialog.handleKey({
      key: Qt.Key_Tab
    })
    t.equal(dialog.selectedIndex, 1, 'tab changes confirmation selection')
    t.step(80, function () {
      var card = t.findChild(dialog, 'springConfirmationCard')
      t.check(card.opacity > 0 && card.opacity <= 1, 'confirmation fades its entire card')
      dialog.handleKey({
        key: Qt.Key_Return
      })
      t.equal(dialog.confirmations, 1, 'return confirms selected destructive action exactly once')
      t.check(!dialog.enabled && dialog.visible, 'closing confirmation retains presentation and releases input')
      t.check(!dialog.handleKey({
        key: Qt.Key_Return
      }), 'closing frames reject stale keys')
      var opacity = card.opacity
      dialog.opened = true
      t.equal(card.opacity, opacity, 'reopen keeps current presentation')
      dialog.motionEnabled = false
      t.equal(card.opacity, 1, 'reduced motion snaps open opacity')
      t.equal(card.scale, 1, 'reduced motion snaps open scale')
      dialog.handleKey({
        key: Qt.Key_Escape
      })
      t.equal(dialog.cancellations, 1, 'escape cancels exactly once')
      t.check(!dialog.visible && !dialog.enabled, 'reduced motion close releases presentation immediately')

      t.check(t.findChild(dialog, 'straylightSlab') === null, 'a plain confirmation keeps its plain card')
      glassDialog.opened = true
      var glassCard = t.findChild(glassDialog, 'springConfirmationCard')
      t.check(t.findChild(glassCard, 'straylightSlab') !== null, 'a confirmation over glass is a Straylight slab')
      t.equal(glassCard.color.a, 0, 'and paints no card fill of its own')
      var cutScrim = t.findChild(glassDialog, 'cutScrim')
      t.check(cutScrim && cutScrim.visible && !t.findChild(glassDialog, 'squareScrim').visible, 'its scrim follows the glass card')
      t.check(cutScrim && cutScrim.points[0].x > 0, 'leaving the card\'s cut corners open')
      t.done()
    })
  })
}
