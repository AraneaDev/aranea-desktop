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
      // The center peek opens on either side of the anchor, never over it.
      t.check(barOwner.centerPeekAt(10, 100, 200), "a pointer before the anchor peeks")
      t.check(barOwner.centerPeekAt(250, 100, 200), "a pointer after the anchor peeks")
      t.check(!barOwner.centerPeekAt(150, 100, 200), "a pointer over the anchor does not peek")
      t.done()
    })
  }
}
