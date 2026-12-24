// Behaviour contract for presentational bar components.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.bar" as BarComponents
import "plugins/araneadev.shared" as Aranea

ShellRoot {
  QmlTest {
    id: t
  }

  BarComponents.TooltipBubble {
    id: bubble
    text: "Workspace"
  }

  Item {
    Aranea.PanelHint {
      id: hint
      text: "Forget network"
    }
  }

  Component.onCompleted: {
    var plate = t.findChild(bubble, "tooltipPlate")
    t.check(plate && plate.cut > 0 && plate.width === bubble.width, "a bar tooltip sits on a cut plate of its own size")
    t.check(Qt.colorEqual(plate.borderColor, bubble.borderColor), "and keeps the theme's tooltip border")
    t.check(hint.background.cut !== undefined && Qt.colorEqual(hint.background.color, hint.panelBackground), "a panel hint uses the same plate")
    t.equal(hint.contentItem.text, "Forget network", "a panel hint shows its text")
    t.equal(bubble.text, "Workspace", "bar tooltips expose their text")
    t.check(bubble.implicitWidth > 0, "bar tooltips have a measurable width")
    t.done()
  }
}
