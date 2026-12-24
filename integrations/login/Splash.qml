// Aranea's login screen: Omarchy's Splash.qml (Omarchy 4.6.2) with webs in
// two corners, a cut-corner field and a mono status line. The logo, the
// colours and every key stay Omarchy's, so the boot splash hands over without
// a jump. scripts/aranea-login-screen installs it beside Omarchy's own files,
// which supply Logo, Lock, Eye, Keyboard, Password and Layouts; those are not
// in this folder, so the linter cannot resolve them. PanelWindow is provided at
// runtime.
// qmllint disable import
// qmllint disable unresolved-type
// qmllint disable unqualified
// qmllint disable uncreatable-type
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: window

  // The greeter (greeter.qml) this draws.
  required property var shell
  // The active theme's colours.
  readonly property var colors: shell.colors
  // The password field, shared by all screens.
  readonly property Password password: shell.password
  // The keyboard layouts to type it in.
  readonly property Layouts layouts: shell.layouts

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "omarchy-splash"
  color: colors.background

  // The one font the boot image carries (etc/initcpio/install/omarchy-splash),
  // at the same path in the real root for the login screen.
  FontLoader {
    id: mono
    source: "file:///usr/share/fonts/noto/NotoSansMono-Regular.ttf"
  }

  // No cursor over the splash, as over Plymouth's, until the pointer moves
  // while the field is up, for the eye. The compositor hides it again once it
  // rests or a key is typed (shell.qml, greeter.lua). A compositor entering
  // the window under a pointer that stays put doesn't count as a move, nor
  // does one from before the field last came up.
  MouseArea {
    id: pointer

    property point last: Qt.point(NaN, NaN)
    property bool moved: false

    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    hoverEnabled: true
    cursorShape: field.visible && moved ? Qt.ArrowCursor : Qt.BlankCursor
    onPositionChanged: mouse => {
      if (field.visible && !isNaN(last.x) && (mouse.x !== last.x || mouse.y !== last.y))
        moved = true
      last = Qt.point(mouse.x, mouse.y)
    }
    onMovedChanged: if (moved)
      window.shell.showPointer()
  }

  // Shows or hides the password; HELD while Alt+F8 is down.
  function reveal(shown, held) {
    password.revealHeld = !!held && shown && field.visible
    password.revealed = shown && field.visible
  }

  // One corner's web: spokes with threads sagging between them, spun from the
  // top-right corner.
  component Web: Shape {
    id: web

    // The web's spokes: angle below the top edge, and length as a share.
    readonly property var spokes: [[0, 1], [23, 0.84], [45, 0.95], [67, 0.84], [90, 1]]

    // A point SHARE along spoke INDEX.
    function at(index: int, share: real): point {
      const angle = web.spokes[index][0] * Math.PI / 180
      const reach = web.width * web.spokes[index][1] * share
      return Qt.point(web.width - reach * Math.cos(angle), reach * Math.sin(angle))
    }

    // The whole web as one SVG path.
    function thread(): string {
      let path = ""
      for (let i = 1; i < web.spokes.length - 1; i++) {
        const end = at(i, 1)
        path += "M" + web.width + " 0L" + end.x + " " + end.y
      }
      for (const share of [0.22, 0.4, 0.6, 0.82]) {
        let from = at(0, share)
        path += "M" + from.x + " " + from.y
        for (let i = 1; i < web.spokes.length; i++) {
          const to = at(i, share)
          const sagX = web.width + ((from.x + to.x) / 2 - web.width) * 0.8
          path += "Q" + sagX + " " + (from.y + to.y) * 0.4 + " " + to.x + " " + to.y
          from = to
        }
      }
      return path
    }

    width: Math.min(window.width, window.height) * 0.34
    height: width
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: 1
      strokeColor: Qt.alpha(window.colors.accent, 0.22)
      fillColor: "transparent"
      PathSvg {
        path: web.thread()
      }
    }
  }

  Web {
    anchors.top: parent.top
    anchors.right: parent.right
  }

  Web {
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    rotation: 180
  }

  Logo {
    id: logo
    anchors.centerIn: parent
    // Narrower than the logo on a portrait screen at scale 2.
    width: Math.min(810, parent.width - 80)
    height: width * 19 / 81
    color: window.colors.accent
  }

  Item {
    id: field
    visible: window.shell.phase === "password"
    onVisibleChanged: if (!visible) {
      pointer.moved = false
      window.reveal(false)
    }
    width: 340
    height: 48
    x: (parent.width - width) / 2
    y: logo.y + logo.height + 40

    readonly property color color: window.password.failed ? window.colors.error : window.colors.accent
    // Where the dots or the shown password stop, 8px before the eye.
    readonly property real contentEnd: width - eye.anchors.rightMargin - eye.width - 8

    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        id: outline
        // Length of each cut corner.
        readonly property real cut: 12
        strokeWidth: 1
        strokeColor: field.color
        fillColor: Qt.rgba(0, 0, 0, 0.2)
        startX: cut + 0.5
        startY: 0.5
        PathLine {
          x: field.width - 0.5
          y: 0.5
        }
        PathLine {
          x: field.width - 0.5
          y: field.height - outline.cut - 0.5
        }
        PathLine {
          x: field.width - outline.cut - 0.5
          y: field.height - 0.5
        }
        PathLine {
          x: 0.5
          y: field.height - 0.5
        }
        PathLine {
          x: 0.5
          y: outline.cut + 0.5
        }
        PathLine {
          x: outline.cut + 0.5
          y: 0.5
        }
      }
    }

    Lock {
      x: 18
      anchors.verticalCenter: parent.verticalCenter
      height: 20
      color: field.color
      cutout: window.colors.background
    }

    Eye {
      id: eye
      anchors.right: parent.right
      anchors.rightMargin: 18
      anchors.verticalCenter: parent.verticalCenter
      height: 14
      color: field.color
      // The shade of the field, over which it is drawn.
      cutout: Qt.tint(window.colors.background, Qt.rgba(0, 0, 0, 0.2))
      crossed: !window.password.revealed

      MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        onClicked: window.reveal(!window.password.revealed)
      }
    }

    // The shown password, each character over its dot (Noto Sans Mono at 20px
    // advances 12px, the dots' pitch), its end in view once it outgrows them.
    Item {
      x: 48
      width: field.contentEnd - x
      height: parent.height
      clip: true
      visible: window.password.revealed

      Text {
        id: shown
        x: Math.min(0, parent.width - width)
        anchors.verticalCenter: parent.verticalCenter
        text: window.password.text
        textFormat: Text.PlainText
        font.family: mono.name
        font.pixelSize: 20
        color: window.colors.foreground
      }
    }

    Repeater {
      // As many as fit, the first ending 57px in (none while the field is
      // still being laid out).
      model: window.password.revealed ? 0 : Math.max(0, Math.min(Math.floor((field.contentEnd - 57) / 12) + 1, [...window.password.text].length))

      Rectangle {
        required property int index
        x: 50 + index * 12
        y: (field.height - height) / 2
        width: 6
        height: 6
        rotation: 45
        color: window.colors.foreground
      }
    }
  }

  // The layout the password is typed in, while there is another to switch to,
  // which a click, tap or Shift+Tab does.
  Item {
    id: layoutIndicator
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.margins: 32
    width: toggle.width
    height: toggle.height
    visible: field.visible && window.layouts.count > 1

    property color tint: window.colors.foreground

    ColorAnimation {
      id: layoutFlash
      target: layoutIndicator
      property: "tint"
      from: window.colors.accent
      to: window.colors.foreground
      duration: 450
      easing.type: Easing.OutQuad
    }

    Connections {
      target: window.layouts
      function onIndexChanged() {
        if (field.visible)
          layoutFlash.restart()
      }
    }

    Row {
      id: toggle
      spacing: 10

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: window.layouts.label
        textFormat: Text.PlainText
        font.family: mono.name
        font.pixelSize: 16
        color: layoutIndicator.tint
      }

      Keyboard {
        anchors.verticalCenter: parent.verticalCenter
        height: 14
        color: layoutIndicator.tint
      }
    }

    MouseArea {
      anchors.fill: parent
      anchors.margins: -8
      onClicked: {
        window.layouts.next()
        window.password.touchReveal()
      }
    }
  }

  // Checking the password: a thread drawn across where the field was, with a
  // lit node at its end.
  Rectangle {
    visible: window.shell.phase === "progress"
    width: field.width
    height: 1
    x: field.x
    y: field.y + field.height / 2
    color: Qt.alpha(window.colors.accent, 0.3)

    Rectangle {
      id: done
      y: -1
      width: Math.round(parent.width * window.shell.progress)
      height: 3
      color: window.colors.accent
    }

    Rectangle {
      x: done.width - width / 2
      y: (parent.height - height) / 2
      width: 9
      height: 9
      rotation: 45
      color: window.colors.accent
    }
  }

  // What the screen is doing, in the voice of Aranea's panels.
  Text {
    anchors.horizontalCenter: field.horizontalCenter
    // The tracking after the last letter would pull it off centre.
    anchors.horizontalCenterOffset: font.letterSpacing / 2
    y: field.y + field.height + 20
    text: "ACCESS // " + (window.shell.phase === "progress" ? "CHECKING" : window.password.failed ? "DENIED" : "PASSWORD")
    textFormat: Text.PlainText
    font.family: mono.name
    font.pixelSize: 13
    font.letterSpacing: 4
    color: window.password.failed ? window.colors.error : Qt.alpha(window.colors.foreground, 0.72)
  }

  // Keys arrive through an invisible TextInput rather than a plain Item
  // because Qt runs dead-key compose only for an item that takes an input
  // method; composed text lands in `text`. Every key event is handled here,
  // so the TextInput never edits on its own.
  TextInput {
    width: 1
    height: 1
    opacity: 0
    focus: true
    echoMode: TextInput.Password

    onTextChanged: {
      if (text === "")
        return
      window.password.append(text)
      text = ""
    }

    // Plymouth's line editing, but for Ctrl+C and Ctrl+D, which clear rather
    // than cancel the prompt (that dropped Plymouth's boot to the emergency
    // shell). Alt+F8 is the Windows sign-in screen's shortcut; Qt's key repeat
    // releases F8 too. Tab toggles visibility and Shift+Tab cycles layouts
    // when more than one is configured. Escape (or Ctrl+[) is the shell's to
    // handle.
    Keys.onReleased: event => {
      if (event.key === Qt.Key_F8 && !event.isAutoRepeat && window.password.revealHeld) {
        window.reveal(false)
      }
    }
    Keys.onPressed: event => {
      event.accepted = true
      const action = window.password.actionForKey(event.key, event.modifiers, event.text, event.isAutoRepeat, field.visible, window.layouts.count)
      if (action === "toggleReveal") {
        window.reveal(!window.password.revealed)
      } else if (action === "nextLayout") {
        window.layouts.next()
        window.password.touchReveal()
      } else if (action === "reveal") {
        window.reveal(true, true)
      } else if (action === "dismiss") {
        window.shell.dismiss()
      } else if (action === "submit") {
        window.shell.submit()
      } else if (action === "removeLast") {
        window.password.removeLast()
      } else if (action === "clear") {
        window.password.clear()
      } else if (action === "append") {
        window.password.append(event.text)
      }
    }
  }
}
