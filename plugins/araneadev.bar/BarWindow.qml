// One monitor's bar: the floating slab, its sections and the tooltip, on a
// layer surface that keeps windows clear of it.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../araneadev.shared" as Aranea
import "BarModel.js" as BarModel

PanelWindow {
  id: barWindow

  // The bar (Bar.qml).
  required property var bar

  // A faded top layer can be lifted above fullscreen by the compositor.
  // Drop its input explicitly, without remapping or changing drag geometry.
  readonly property bool underFullscreen: {
    var monitor = Hyprland.monitorFor(screen)
    var workspace = monitor ? monitor.activeWorkspace : null
    var windows = Hyprland.toplevels.values
    if (!workspace)
      return false
    for (let i = 0; i < windows.length; i++) {
      let window = windows[i]
      if (window && window.workspace && window.workspace.id === workspace.id && window.lastIpcObject && (Number(window.lastIpcObject.fullscreen) & 2) !== 0)
        return true
    }
    return false
  }
  mask: (barWindow.bar.drag.barMoveActive || barWindow.bar.drag.barDragSource) ? null : (barWindow.bar.barHidden || underFullscreen ? noInputRegion : null)
  Region {
    id: noInputRegion
  }

  // Hiding parks the bar just past its screen edge instead of unmapping it.
  // Unmapping frees the layer surface and the whole scene graph, so every
  // reveal has to rebuild them (new surface, re-shaped glyphs, re-uploaded
  // textures), which measures ~150ms against ~20ms to tear down. Parking
  // keeps the surface alive, so showing is only a margin change.
  visible: !remapGuard.remapping
  exclusionMode: barWindow.bar.barHidden ? ExclusionMode.Ignore : ExclusionMode.Auto

  ScreenMoveRemap {
    id: remapGuard
    window: barWindow
  }

  margins {
    top: barWindow.bar.barHidden && barWindow.bar.position === "top" ? -barWindow.bar.surfaceSize : 0
    bottom: barWindow.bar.barHidden && barWindow.bar.position === "bottom" ? -barWindow.bar.surfaceSize : 0
    left: barWindow.bar.barHidden && barWindow.bar.position === "left" ? -barWindow.bar.surfaceSize : 0
    right: barWindow.bar.barHidden && barWindow.bar.position === "right" ? -barWindow.bar.surfaceSize : 0
  }

  anchors {
    top: barWindow.bar.position === "top" || barWindow.bar.vertical
    bottom: barWindow.bar.position === "bottom" || barWindow.bar.vertical
    left: barWindow.bar.position === "left" || !barWindow.bar.vertical
    right: barWindow.bar.position === "right" || !barWindow.bar.vertical
  }

  implicitWidth: barWindow.bar.vertical ? barWindow.bar.surfaceSize : 0
  implicitHeight: barWindow.bar.vertical ? 0 : barWindow.bar.surfaceSize
  // A transparent native layer carrying the floating Straylight slab.
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "omarchy-bar"
  WlrLayershell.layer: WlrLayer.Top

  // The slab area: inset from the screen edge and from both ends.
  Item {
    id: slabArea
    anchors.fill: parent
    anchors.topMargin: barWindow.bar.position === "bottom" ? 0 : barWindow.bar.slabInset
    anchors.bottomMargin: barWindow.bar.position === "top" ? 0 : barWindow.bar.slabInset
    anchors.leftMargin: barWindow.bar.position === "right" ? 0 : barWindow.bar.slabInset
    anchors.rightMargin: barWindow.bar.position === "left" ? 0 : barWindow.bar.slabInset

    Aranea.StraylightSlab {
      anchors.fill: parent
      glass: barWindow.bar.slabGlass
      vertical: barWindow.bar.vertical
      litSide: BarModel.slabLitSide(barWindow.bar.position)
    }
  }

  // The whole bar window takes input: the widgets on the slab, and the
  // inset strip around it through the edge forwarder.
  Item {
    anchors.fill: parent

    // An ancestor of the sections, not a sibling: it stays hovered while
    // the pointer is over a widget or the inset strip, where a sibling
    // would lose hover to the section the pointer entered.
    HoverHandler {
      onHoveredChanged: barWindow.bar.setBarHovered(hovered)
      // Unplugging a monitor destroys its bar without a leave event, which
      // would strand this surface's tally and hold the peek open for good.
      Component.onDestruction: if (hovered)
        barWindow.bar.setBarHovered(false)
    }

    // Behind the sections, so it only sees the inset strip.
    EdgeForwarder {
      objectName: "edgeForwarder"
      anchors.fill: parent
      contentItem: sectionsLoader
      targetRect: Qt.rect(slabArea.x, slabArea.y, slabArea.width, slabArea.height)
    }

    BarSections {
      id: sectionsLoader
      bar: barWindow.bar
      x: slabArea.x
      y: slabArea.y
      width: slabArea.width
      height: slabArea.height
    }
  }

  BarTooltipWindow {
    id: tooltipWindow
    bar: barWindow.bar
    surface: barWindow
  }
}
