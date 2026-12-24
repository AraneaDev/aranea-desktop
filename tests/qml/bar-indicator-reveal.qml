// Hidden indicators around the clock: real Bar slots hosting Omarchy's native Indicators.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.bar" as Bar

ShellRoot {
  id: testRoot
  Window {
    id: stage
    visible: false
    width: 800
    height: 600
  }
  QmlTest {
    id: t
  }
  QtObject {
    id: registry
    property var widgets: ({})
    function metadataFor(id) {
      return {
        firstParty: id === "omarchy.indicators"
      }
    }
  }
  Bar.Bar {
    id: barOwner
    barWidgetRegistry: registry
  }
  Row {
    id: row
    // A shown neighbour, so a slot left unplaced at the row's origin shows.
    Rectangle {
      width: 50
      height: 20
    }
    Bar.BarModuleSlot {
      id: first
      owner: barOwner
      fixedEdge: "start"
      entry: ({
          id: "omarchy.indicators",
          items: ["Dnd"]
        })
    }
    Bar.BarModuleSlot {
      id: second
      owner: barOwner
      fixedEdge: "start"
      entry: ({
          id: "omarchy.indicators",
          items: ["Dnd"]
        })
    }
  }
  // The first native status icon under ITEM, or null.
  function findIndicator(item) {
    if ("indicatorHost" in item)
      return item
    for (var i = 0; i < item.children.length; i++) {
      var hit = findIndicator(item.children[i])
      if (hit)
        return hit
    }
    return null
  }
  Component.onCompleted: {
    row.parent = stage.contentItem
    var native = Qt.createComponent("file://" + Quickshell.env("OMARCHY_PATH") + "/shell/plugins/bar/widgets/Indicators.qml")
    registry.widgets = ({
        "omarchy.indicators": {
          component: native
        }
      })
    t.waitFor(function () {
      return first.activeItem && second.activeItem
    }, 4000, "slots load the native indicators", function () {
      var item = first.activeItem
      if ("fixedEdge" in item)
        t.equal(item.fixedEdge, "start", "a slot hands its fixed edge to the native indicators")
      row.forceLayout()
      if (item.visible && item.implicitWidth === 0) {
        t.check(first.width > 0, "an empty but shown indicators slot keeps a place in its row")
        t.check(first.x >= 50 && second.x >= 50, "the row places empty indicators slots after their neighbour")
      }
      t.check(!item.hoverRevealHeld, "the indicators start hidden")
      var icon = findIndicator(item)
      t.check(icon && icon.useActiveColor && Qt.colorEqual(icon.activeColor, barOwner.urgent), "a status icon lights up in the bar's active colour when on")
      // The pointer reaches the bar anywhere, not only beside the clock.
      barOwner.setBarHovered(true)
      t.check(item.hoverRevealHeld && second.activeItem.hoverRevealHeld, "hovering the bar reveals every indicators widget")
      // The native widget's own zone and icons gain and lose the pointer as it
      // crosses them; the bar still holds the reveal.
      item.setIndicatorAreaHovered(true)
      item.setIndicatorAreaHovered(false)
      item.setIndicatorItemHovered(true, row)
      item.setIndicatorItemHovered(false, row)
      settle.start()
    })
  }
  // Outlasts the native 120 ms hide timer plus the bar's own.
  Timer {
    id: settle
    interval: 400
    onTriggered: {
      t.check(first.activeItem.hoverRevealHeld, "leaving an icon keeps the indicators revealed while the bar is hovered")
      barOwner.setBarHovered(false)
      t.waitFor(function () {
        return !first.activeItem.hoverRevealHeld && !second.activeItem.hoverRevealHeld
      }, 2000, "leaving the bar hides the indicators", function () {
        t.done()
      })
    }
  }
}
