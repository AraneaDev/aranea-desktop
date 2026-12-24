// The strip of icons: the apps button and a slot for each app. It slides
// behind the screen edge when the dock hides.
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons

Item {
  id: strip

  // The dock's surface (DockSurface.qml).
  required property var surface
  // Whether the pointer is on the strip.
  readonly property bool hovered: hover.hovered
  // How far past its edge the dock belongs now.
  readonly property real tuckTarget: strip.surface.reveal.tucked ? strip.surface.slotSize + strip.surface.gap : 0
  // How far past its edge it is.
  property real tuck: 0
  // The workspace the dock has been placed on. It follows a switch only once
  // everything the switch changes has settled, so whatever comes of the switch
  // finds the two apart, in whichever order the bindings update.
  property int tuckWorkspace: -1

  // Slides the dock to where it belongs, but only on the workspace it was
  // already out on: one that arrives with a switch of workspace is there at
  // once. Under a fullscreen window it stays as it was: the compositor brings a
  // hidden layer back as last drawn, some frames before it can be drawn again.
  function placeTuck(): void {
    if (strip.surface.covered())
      return
    tuckMotion.stop()
    if (strip.surface.present && strip.tuckWorkspace === strip.surface.workspaceId) {
      tuckMotion.to = strip.tuckTarget
      tuckMotion.start()
    } else {
      strip.tuck = strip.tuckTarget
    }
  }

  // Puts the dock where it belongs without a slide.
  function catchUp(): void {
    if (strip.surface.covered())
      return
    tuckMotion.stop()
    strip.tuck = strip.tuckTarget
  }

  // Notes that the dock is placed on the workspace in view.
  function settleWorkspace(): void {
    strip.tuckWorkspace = strip.surface.workspaceId
  }

  onTuckTargetChanged: strip.placeTuck()
  Component.onCompleted: {
    strip.settleWorkspace()
    strip.tuck = strip.tuckTarget
  }

  Connections {
    target: strip.surface
    // The user switched workspace.
    function onWorkspaceIdChanged() {
      Qt.callLater(strip.settleWorkspace)
    }
    // A fullscreen window came or went.
    function onShownChanged() {
      strip.catchUp()
    }
  }

  // Tucking away is quicker than coming back, though not so quick that the dock
  // seems to vanish.
  NumberAnimation {
    id: tuckMotion
    target: strip
    property: "tuck"
    duration: Style.duration(tuckMotion.to > 0 ? 156 : 180)
    easing.type: Easing.OutCubic
  }

  // Dimmed while the dock is dragged to another edge.
  opacity: strip.surface.mover.active ? 0.45 : 1
  Behavior on opacity {
    NumberAnimation {
      duration: Style.duration(120)
      easing.type: Easing.OutCubic
    }
  }

  // The strip keeps its order in every language, like the bar: drags reckon
  // slots along x from the first app. Only the menus mirror.
  LayoutMirroring.enabled: false
  LayoutMirroring.childrenInherit: true

  width: slots.implicitWidth
  height: slots.implicitHeight
  x: strip.surface.position === "left" ? -strip.tuck : strip.surface.position === "right" ? strip.surface.width - width + strip.tuck : Math.round((strip.surface.width - width) / 2)
  y: strip.surface.position === "top" ? -strip.tuck : strip.surface.position === "bottom" ? strip.surface.height - height + strip.tuck : Math.round((strip.surface.height - height) / 2)

  HoverHandler {
    id: hover
    // Only a real move ends a stale hover: the drop itself reports the pointer.
    onPointChanged: {
      var drag = strip.surface.drag
      if (!drag.hoverStale || drag.active)
        return
      var at = hover.point.position
      if (Math.hypot(at.x - drag.dropPoint.x, at.y - drag.dropPoint.y) > Style.space(4))
        drag.hoverStale = false
    }
  }

  Grid {
    id: slots
    anchors.centerIn: parent
    columns: strip.surface.vertical ? 1 : appRepeater.count + 1

    DockAppsSlot {
      surface: strip.surface
    }

    Repeater {
      id: appRepeater
      model: strip.surface.dock.apps.model

      delegate: DockAppSlot {
        surface: strip.surface
      }
    }
  }
}
