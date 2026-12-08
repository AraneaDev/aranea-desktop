// Aranea reminders: Straylight clone of Omarchy's reminder flow
// (omarchy.reminders). Holds step state, validation, and command dispatch;
// ReminderWindow.qml draws the overlay surface.
// Host Style.spacing and Commons.Color.menu expose dynamic QObject tokens.
// qmllint disable missing-property

import Quickshell
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea
import "ReminderLogic.js" as ReminderLogic

Item {
  id: root

  // Omarchy install root ($OMARCHY_PATH) for reminder and notification scripts.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  // Shell host reference injected by Omarchy for hiding this overlay.
  property var shell: null
  // Plugin manifest injected by Omarchy.
  property var manifest: null
  // Whether the overlay window is shown.
  property bool opened: false
  // Current flow stage: "minutes" or "message".
  property string step: "minutes"
  // Validated minute count captured in step 1.
  property string minutes: ""
  // Current text typed into the active step field.
  property string filterText: ""
  // Active interface font family; may be overridden by summon payload.
  property string fontFamily: Aranea.Typography.uiFamily
  // Whether desktop animations are enabled.
  property bool motionEnabled: Aranea.MotionState.enabled
  // Whether to create the on-screen window; offscreen tests disable this.
  property bool windowEnabled: true
  // Instantiated overlay window, or null when running offscreen.
  property var view: null
  // Detached process runner; tests replace this with a recorder.
  property var run: function (argv) {
    Quickshell.execDetached(argv)
  }

  // Backdrop scrim color from the active theme.
  property color scrim: Commons.Color.menu.scrim
  // Foreground ink color from the active theme.
  property color foreground: Commons.Color.menu.text
  // Accent color for active step emphasis.
  property color accent: Commons.Color.menu.selectedText
  // Standard panel inset around card content.
  property int contentMargin: Style.spacing.panelPadding

  // Prompt shown when the current input is empty.
  readonly property string promptText: root.step === "message" ? Commons.I18n.t("reminders.messagePrompt") : Commons.I18n.t("reminders.minutesPrompt")
  // Spaced uppercase subtitle describing the active stage.
  readonly property string subtitleText: ReminderLogic.stepSubtitle(root.step, root.minutes)
  // Keyboard hint text shown in the Straylight footer strip.
  readonly property string hintText: ReminderLogic.stepHint(root.step, root.filterText.length > 0)

  // Gives keyboard focus to the overlay window when attached.
  function focusKeys(): void {
    if (view && typeof view.focusKeys === "function")
      view.focusKeys()
  }

  // Opens the reminder flow at step 1, honoring optional fontFamily overrides.
  function open(payloadJson): void {
    var payload = ({})
    try {
      payload = JSON.parse(payloadJson || "{}") || ({})
    } catch (e) {
      payload = ({})
    }
    if (payload.fontFamily)
      root.fontFamily = payload.fontFamily

    root.step = "minutes"
    root.minutes = ""
    root.filterText = ""
    root.opened = true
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
      root.shell.hide((root.manifest && root.manifest.id) || "araneadev.reminders")
  }

  // Toggles the reminder overlay open or closed.
  function toggle(): void {
    if (root.opened)
      root.dismiss()
    else
      root.open("{}")
  }

  // Updates the current step input string.
  function setFilter(nextFilter: string): void {
    root.filterText = nextFilter
  }

  // Advances from minutes to message, or schedules the reminder on step 2.
  function submit(): void {
    var selection = root.filterText
    if (root.step === "minutes") {
      if (!selection.trim()) {
        root.dismiss()
        return
      }
      let nextMinutes = ReminderLogic.validMinutes(selection)
      if (!nextMinutes) {
        root.run([root.omarchyPath + "/bin/omarchy-notification-send", Commons.I18n.t("reminders.invalidTitle"), Commons.I18n.t("reminders.invalidBody")])
        return
      }
      root.minutes = nextMinutes
      root.step = "message"
      root.filterText = ""
      Qt.callLater(root.focusKeys)
      return
    }

    if (root.step === "message") {
      let args = ReminderLogic.reminderArgs(root.minutes, selection)
      root.dismiss()
      if (args.length > 0)
        root.run([root.omarchyPath + "/bin/omarchy-reminder"].concat(args))
    }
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
    if (event.key === Qt.Key_Backspace && root.step === "message" && root.filterText.length === 0) {
      root.step = "minutes"
      root.filterText = root.minutes
      root.minutes = ""
      return true
    }
    if (Util.editsFilter(event, root.filterText)) {
      root.setFilter(Util.editedFilter(event, root.filterText))
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.submit()
      return true
    }
    if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
      root.setFilter(root.filterText + event.text)
      return true
    }
    return false
  }

  Component.onCompleted: {
    if (!windowEnabled)
      return
    var component = Qt.createComponent(Qt.resolvedUrl("ReminderWindow.qml"))
    if (component.status === Component.Ready)
      view = component.createObject(root, {
        root: root
      })
  }
}
