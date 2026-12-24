// Aranea lock screen view: blurred wallpaper, spider logo, password field,
// clock and hint line. Purely presentational; all state comes in through
// properties and user actions go out through signals. Instantiated by
// Service.qml twice: inside the WlSessionLockSurface (the real lock) and in
// the preview PanelWindow (input disabled).
import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea
import "LockLogic.js" as LockLogic

Item {
  id: root

  // Absolute path of the wallpaper to show behind the lock (empty for none).
  property string backgroundPath: ""
  // Bumped by the service when the wallpaper changes; appended to image URLs to force a reload.
  property int backgroundVersion: 0
  // True when a fingerprint is enrolled: shows the fingerprint icon and changes the hint text.
  property bool fingerprintConfigured: false
  // True while PAM checks a password: shows "Checking..." and makes the field read-only.
  property bool authenticatingPassword: false
  // Last authentication error; shown as the placeholder and switches the border to the error colour.
  property string failureMessage: ""
  // Whether the password field accepts input; focus is forced into it whenever this turns true.
  property bool inputEnabled: true
  // Whether to load and blur the wallpaper at all; false leaves the plain background colour.
  property bool loadBackground: true
  // Password text owned by the service; copied into the field whenever it changes.
  property string passwordText: ""
  // Set while syncPasswordText() writes the field, so the resulting edit is not echoed back.
  property bool syncingPasswordText: false
  // Current time as HH:mm, refreshed every second by updateClock().
  property string clockText: ""
  // Current date (weekday, day, month), refreshed with the clock so a lock
  // left up past midnight shows the right day.
  property string dateText: ""
  // Whether Caps Lock is currently active on the main keyboard.
  property bool capsLockOn: false
  // Short keyboard layout badge shown when multiple layouts are configured.
  property string keyboardLayout: ""
  // Whether ambient backdrop animation is enabled (follows desktop motion setting).
  property bool motionEnabled: Aranea.MotionState.enabled
  // Whether the subtle animated ambient backdrop layer is drawn.
  property bool ambientBackdrop: true
  // Whether corner Suspend and Power off controls are shown.
  property bool powerControlsEnabled: true
  // Currently armed two-step power action ("suspend", "poweroff", or "").
  property string armedPowerAction: ""
  // Compact Now Playing state ({visible, title, artist, playing, canPrevious, canNext}).
  property var nowPlaying: ({
      visible: false,
      title: "",
      artist: "",
      playing: false,
      canPrevious: false,
      canNext: false
    })

  // Placeholder shown in the empty field when nothing else needs saying.
  readonly property string placeholderText: "Enter Password"
  // Omarchy's fixed state path (~/.local/state; Omarchy ignores the XDG
  // state variable), the same root Service.qml uses.
  readonly property string stateHome: Quickshell.env("HOME") + "/.local/state"
  // Directory of the active Omarchy theme.
  readonly property string themeAssetRoot: stateHome + "/omarchy/current/theme"
  // Password field width in pixels: the wide, slim field of the 24-Sep design.
  // Capped to the view width minus a margin so narrow or portrait outputs never clip it.
  readonly property int fieldWidth: Math.min(528, width - Style.space(32))
  // Password field height in pixels.
  readonly property int fieldHeight: 44
  // Font size of the placeholder and messages in the field.
  readonly property int fieldFontSize: Math.round(Style.font.heading * 0.875)
  // Letter spacing of the placeholder and messages in the field.
  readonly property real fieldLetterSpacing: 1
  // Full-size font size of the password dots, before passwordDotScale shrinks them.
  readonly property int passwordDotFontSize: Math.round(Style.font.heading * 1.33)
  // Full-size letter spacing between password dots.
  readonly property int passwordDotLetterSpacing: Math.round(Style.font.heading * 0.19)
  // Space to keep clear on each side of the field for the fingerprint icon
  // (icon width plus a gap) so the centered dots never run under it.
  readonly property real fingerprintReserve: inputField.fingerprintReserve
  // Shrink the dots to fit once the password outgrows the field, so every
  // keystroke stays visible; otherwise long passwords clip with no feedback.
  readonly property real passwordDotScale: inputField.passwordDotScale
  // Whether the text cursor may show: input enabled, no check running and no error shown.
  readonly property bool showPasswordCursor: inputEnabled && !authenticatingPassword && failureMessage.length === 0
  // True while a failure message is shown.
  readonly property bool errorState: failureMessage.length > 0

  // Emitted on Enter with the typed password (only when it is non-empty).
  signal submitPassword(string password)
  // Emitted when the user edits the field, or with "" to clear it (Enter, Escape, Ctrl+U).
  signal passwordTextEdited(string password)
  // Emitted when the user starts typing while a failure message is shown.
  signal clearFailureRequested
  // Emitted on pointer movement, clicks, key presses and typing so the service can wake the display.
  signal wakeRequested
  // Emitted when Caps Lock is pressed inside the password field.
  signal capsLockToggled
  // Emitted when the lock screen's Now Playing Previous button is clicked.
  signal mediaPreviousRequested
  // Emitted when the lock screen's Now Playing Play/Pause button is clicked.
  signal mediaPlayPauseRequested
  // Emitted when the lock screen's Now Playing Next button is clicked.
  signal mediaNextRequested
  // Emitted after the two-step Suspend action is confirmed.
  signal suspendRequested
  // Emitted after the two-step Power off action is confirmed.
  signal powerOffRequested

  // Advances two-step arm-to-confirm for Suspend and Power off without stealing password focus.
  function triggerPowerAction(action: string): void {
    wakeRequested()
    var next = LockLogic.armPowerAction(armedPowerAction, action)
    armedPowerAction = next.armed
    if (next.armed)
      powerArmTimer.restart()
    else
      powerArmTimer.stop()
    if (next.execute === "suspend")
      suspendRequested()
    else if (next.execute === "poweroff")
      powerOffRequested()
    forcePasswordFocus()
  }

  // Disarms any pending two-step power confirmation.
  function disarmPowerAction(): void {
    armedPowerAction = ""
    powerArmTimer.stop()
  }

  // Cache-busts the lock background by appending `?v=`. Adding a query
  // string keeps Image's loader happy while forcing it to reload when the
  // user picks a new background mid-session.
  function fileUrl(path: string): string {
    if (!path)
      return ""
    var encoded = String(path).split("/").map(encodeURIComponent).join("/")
    return "file://" + encoded + "?v=" + backgroundVersion
  }

  // Gives keyboard focus to the password field.
  function forcePasswordFocus() {
    inputField.forcePasswordFocus()
  }

  // Restores focus after a VT/window focus change only when PAM permits input.
  function restorePasswordFocus() {
    if (inputEnabled && inputField.passwordInputEnabled && !inputField.passwordInputFocused)
      forcePasswordFocus()
  }

  Window.onActiveFocusItemChanged: Qt.callLater(restorePasswordFocus)

  // Copies passwordText into the field if they differ, flagging the write so it is not re-emitted.
  function syncPasswordText() {
    inputField.syncPasswordText()
  }

  onPasswordTextChanged: syncPasswordText()
  onInputEnabledChanged: {
    if (inputEnabled)
      Qt.callLater(forcePasswordFocus)
  }
  Component.onCompleted: {
    syncPasswordText()
    updateClock()
    if (inputEnabled)
      Qt.callLater(forcePasswordFocus)
  }

  // Sets clockText (HH:mm) and dateText to now.
  function updateClock(): void {
    var now = new Date()
    clockText = Qt.formatDateTime(now, "HH:mm")
    dateText = Qt.formatDate(now, "dddd • dd MMMM")
  }

  Timer {
    id: powerArmTimer
    interval: 4000
    onTriggered: root.armedPowerAction = ""
  }

  Timer {
    interval: 1000
    repeat: true
    running: true
    onTriggered: root.updateClock()
  }

  Rectangle {
    anchors.fill: parent
    color: Commons.Color.background

    Image {
      id: wallpaper
      anchors.fill: parent
      source: root.loadBackground ? root.fileUrl(root.backgroundPath) : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: false
      sourceSize.width: width
      sourceSize.height: height
    }

    MultiEffect {
      anchors.fill: wallpaper
      source: wallpaper
      autoPaddingEnabled: false
      blurEnabled: root.loadBackground && wallpaper.status === Image.Ready
      blur: 0.45
      blurMax: 72
      blurMultiplier: 1.0
      contrast: -0.04
    }

    Rectangle {
      anchors.fill: parent
      color: Util.alpha(Aranea.DesignTokens.lockOverlay, 0.63)
    }

    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop {
          position: 0.0
          color: Util.alpha(Aranea.DesignTokens.lockOverlay, 0.27)
        }
        GradientStop {
          position: 0.48
          color: Util.alpha(Aranea.DesignTokens.lockOverlay, 0.09)
        }
        GradientStop {
          position: 1.0
          color: Util.alpha(Aranea.DesignTokens.lockOverlay, 0.44)
        }
      }
    }

    LockAmbientLayer {
      id: ambientLayer
      objectName: "lockAmbientLayer"
      anchors.fill: parent
      visible: root.ambientBackdrop
      animated: root.motionEnabled && root.loadBackground
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onClicked: {
        root.disarmPowerAction()
        root.wakeRequested()
        root.forcePasswordFocus()
      }
      onPositionChanged: root.wakeRequested()
    }

    LockAuthPanel {
      id: inputField
      width: root.fieldWidth
      height: root.fieldHeight
      anchors.centerIn: parent
      anchors.verticalCenterOffset: 2
      passwordText: root.passwordText
      syncingPasswordText: root.syncingPasswordText
      inputEnabled: root.inputEnabled
      authenticatingPassword: root.authenticatingPassword
      fingerprintConfigured: root.fingerprintConfigured
      failureMessage: root.failureMessage
      placeholderText: root.placeholderText
      fieldWidth: root.fieldWidth
      fieldHeight: root.fieldHeight
      fieldFontSize: root.fieldFontSize
      fieldLetterSpacing: root.fieldLetterSpacing
      passwordDotFontSize: root.passwordDotFontSize
      passwordDotLetterSpacing: root.passwordDotLetterSpacing
      // A failed attempt lights the field's slab urgent.
      alert: root.errorState
      fontFamily: Aranea.Typography.uiFamily
      foreground: Commons.Color.lock.text
      placeholderColor: Commons.Color.lock.placeholder
      errorColor: Commons.Color.lock.textError
      selectionColor: Commons.Color.lock.selection
      onSubmitPassword: function (password) {
        root.submitPassword(password)
      }
      onPasswordTextEdited: function (password) {
        root.disarmPowerAction()
        root.passwordTextEdited(password)
      }
      onClearFailureRequested: root.clearFailureRequested()
      onWakeRequested: root.wakeRequested()
      onCapsLockToggled: root.capsLockToggled()
    }

    // Host Style.font and Commons.Color.lock expose dynamic QObject tokens.
    // qmllint disable missing-property
    Row {
      id: lockStatusRow
      objectName: "lockStatusRow"
      anchors.horizontalCenter: parent.horizontalCenter
      y: inputField.y - height - 10
      spacing: Style.space(8)
      visible: root.capsLockOn || root.keyboardLayout.length > 0
      z: 2

      Rectangle {
        objectName: "capsLockBadge"
        visible: root.capsLockOn
        width: capsLabel.implicitWidth + Style.space(14)
        height: capsLabel.implicitHeight + Style.space(6)
        color: Util.alpha(Aranea.DesignTokens.attention, 0.16)
        border.width: 1
        border.color: Util.alpha(Aranea.DesignTokens.attention, 0.72)
        Text {
          id: capsLabel
          anchors.centerIn: parent
          text: "CAPS LOCK"
          color: Aranea.DesignTokens.attention
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          font.letterSpacing: 1
        }
      }

      Rectangle {
        objectName: "keyboardLayoutBadge"
        visible: root.keyboardLayout.length > 0
        width: layoutLabel.implicitWidth + Style.space(14)
        height: layoutLabel.implicitHeight + Style.space(6)
        color: Util.alpha(Aranea.DesignTokens.foreground, 0.08)
        border.width: 1
        border.color: Util.alpha(Aranea.DesignTokens.foreground, 0.28)
        Text {
          id: layoutLabel
          anchors.centerIn: parent
          text: root.keyboardLayout
          color: Commons.Color.lock.text
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          font.letterSpacing: 1
        }
      }
    }
    // qmllint enable missing-property

    LockBranding {
      width: parent.width
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.max(32, inputField.y - height - 49)
      z: 1
      logoSource: Aranea.RuntimePaths.brandUrl
      fontFamily: Aranea.Typography.uiFamily
      textColor: Commons.Color.lock.text
      placeholderColor: Commons.Color.lock.placeholder
    }

    LockClock {
      anchors.horizontalCenter: parent.horizontalCenter
      y: inputField.y + inputField.height + 19
      z: 1
      clockText: root.clockText
      dateText: root.dateText
      fontFamily: Aranea.Typography.uiFamily
      textColor: Commons.Color.lock.text
      placeholderColor: Commons.Color.lock.placeholder
    }

    // Host Style.font and Commons.Color.lock expose dynamic QObject tokens.
    // qmllint disable missing-property
    Item {
      id: lockNowPlaying
      objectName: "lockNowPlaying"
      readonly property var info: root.nowPlaying || ({
          visible: false
        })
      visible: !!info.visible
      width: Math.min(Style.space(360), parent.width - Style.space(32))
      height: Style.space(52)
      anchors.horizontalCenter: parent.horizontalCenter
      y: keyHintStrip.y - height - Style.space(16)
      z: 2

      Aranea.StraylightSlab {
        anchors.fill: parent
        glass: false
        glow: false
      }

      Item {
        anchors.fill: parent
        anchors.leftMargin: Style.space(16)
        anchors.rightMargin: Style.space(12)

        Column {
          anchors.left: parent.left
          anchors.right: mediaButtons.left
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Text {
            objectName: "lockMediaTitle"
            width: parent.width
            text: lockNowPlaying.info.title || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Commons.Color.lock.text
            font.family: Aranea.Typography.uiFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
          Text {
            objectName: "lockMediaArtist"
            width: parent.width
            visible: text.length > 0
            text: lockNowPlaying.info.artist || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Commons.Color.lock.placeholder
            font.family: Aranea.Typography.uiFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Row {
          id: mediaButtons
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(4)

          Item {
            objectName: "lockMediaPrev"
            width: Style.space(28)
            height: Style.space(28)
            opacity: lockNowPlaying.info.canPrevious ? 1 : 0.35
            Text {
              anchors.centerIn: parent
              text: String.fromCodePoint(0xf04ae)
              color: Commons.Color.lock.text
              font.family: Aranea.Typography.iconFamily
              font.pixelSize: Style.font.body
            }
            MouseArea {
              anchors.fill: parent
              enabled: !!lockNowPlaying.info.canPrevious
              onClicked: {
                root.wakeRequested()
                root.mediaPreviousRequested()
              }
            }
          }

          Item {
            objectName: "lockMediaPlayPause"
            width: Style.space(28)
            height: Style.space(28)
            Text {
              anchors.centerIn: parent
              text: String.fromCodePoint(lockNowPlaying.info.playing ? 0xf03e4 : 0xf040a)
              color: Aranea.DesignTokens.accent
              font.family: Aranea.Typography.iconFamily
              font.pixelSize: Style.font.body
            }
            MouseArea {
              anchors.fill: parent
              onClicked: {
                root.wakeRequested()
                root.mediaPlayPauseRequested()
              }
            }
          }

          Item {
            objectName: "lockMediaNext"
            width: Style.space(28)
            height: Style.space(28)
            opacity: lockNowPlaying.info.canNext ? 1 : 0.35
            Text {
              anchors.centerIn: parent
              text: String.fromCodePoint(0xf04ad)
              color: Commons.Color.lock.text
              font.family: Aranea.Typography.iconFamily
              font.pixelSize: Style.font.body
            }
            MouseArea {
              anchors.fill: parent
              enabled: !!lockNowPlaying.info.canNext
              onClicked: {
                root.wakeRequested()
                root.mediaNextRequested()
              }
            }
          }
        }
      }
    }
    // qmllint enable missing-property

    Aranea.KeyHintStrip {
      id: keyHintStrip
      objectName: "keyHint"
      anchors.horizontalCenter: parent.horizontalCenter
      y: parent.height - height - 54
      text: root.fingerprintConfigured ? "TOUCH SENSOR OR ENTER PASSWORD" : "ENTER PASSWORD TO CONTINUE"
      z: 1
    }

    // Host Style.font exposes dynamic QObject tokens.
    // qmllint disable missing-property
    Row {
      id: lockPowerRow
      objectName: "lockPowerRow"
      visible: root.powerControlsEnabled
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.rightMargin: Style.space(24)
      anchors.bottomMargin: Style.space(22)
      spacing: Style.space(8)
      z: 2

      Item {
        objectName: "lockSuspendButton"
        width: suspendLabel.implicitWidth + Style.space(20)
        height: Style.space(30)

        Aranea.StraylightSlab {
          anchors.fill: parent
          cut: Aranea.Straylight.smallCut
          glass: false
          glow: root.armedPowerAction === "suspend"
          alert: root.armedPowerAction === "suspend"
        }

        Text {
          id: suspendLabel
          anchors.centerIn: parent
          text: LockLogic.powerActionLabel("suspend", root.armedPowerAction)
          textFormat: Text.PlainText
          color: root.armedPowerAction === "suspend" ? Aranea.DesignTokens.attention : Commons.Color.lock.text
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: root.armedPowerAction === "suspend"
          font.letterSpacing: 1
        }

        MouseArea {
          anchors.fill: parent
          enabled: root.inputEnabled
          cursorShape: Qt.PointingHandCursor
          onClicked: root.triggerPowerAction("suspend")
        }
      }

      Item {
        objectName: "lockPowerOffButton"
        width: powerOffLabel.implicitWidth + Style.space(20)
        height: Style.space(30)

        Aranea.StraylightSlab {
          anchors.fill: parent
          cut: Aranea.Straylight.smallCut
          glass: false
          glow: root.armedPowerAction === "poweroff"
          alert: root.armedPowerAction === "poweroff"
        }

        Text {
          id: powerOffLabel
          anchors.centerIn: parent
          text: LockLogic.powerActionLabel("poweroff", root.armedPowerAction)
          textFormat: Text.PlainText
          color: root.armedPowerAction === "poweroff" ? Aranea.DesignTokens.urgent : Commons.Color.lock.text
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: root.armedPowerAction === "poweroff"
          font.letterSpacing: 1
        }

        MouseArea {
          anchors.fill: parent
          enabled: root.inputEnabled
          cursorShape: Qt.PointingHandCursor
          onClicked: root.triggerPowerAction("poweroff")
        }
      }
    }
    // qmllint enable missing-property
  }
}
