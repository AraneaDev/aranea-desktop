// Dragging on the bar: where a widget would land, what is saved on a drop,
// and moving the bar to another screen edge, with and without a shell to
// save through.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.bar" as BarComponents

ShellRoot {
  QmlTest {
    id: t
  }

  // Stands in for the bar: three slots in a row, all in one window.
  Item {
    id: bar
    property string position: "top"
    property bool vertical: false
    property var moduleSlots: [first, second, third]
    property var shell: null
    // One region's entries, as shell.json lists them.
    function layoutEntries(region) {
      return region === "left" ? ["first", "hidden", "second", "third"] : []
    }
    function slotWindow(slot) {
      return null
    }
    function sameWindow(left, right) {
      return left === right
    }
    Slot {
      id: first
      moduleName: "first"
    }
    Slot {
      id: second
      moduleName: "second"
      x: 40
    }
    Slot {
      id: third
      moduleName: "third"
      x: 80
    }
  }

  component Slot: Item {
    property string region: "left"
    property string moduleName: ""
    property var activeItem: null
    width: 40
    height: 20
  }
  QtObject {
    id: savingShell
    property var config: ({
        bar: {
          position: "top",
          layout: {
            left: ["first", "hidden", "second", "third"]
          }
        }
      })
    function mutateShellConfig(change) {
      change(config)
    }
  }
  BarComponents.BarDrag {
    id: drag
    bar: bar
  }

  Component.onCompleted: {
    var drop = drag.moduleDropAtScene(Qt.point(45, 10), first)
    t.check(drop.slot === second && !drop.after, "the near side of a widget means before it")
    drop = drag.moduleDropAtScene(Qt.point(119, 10), first)
    t.check(drop.slot === third && drop.after, "the far side means after it")
    var marker = drag.dropMarkerRect(third, true)
    t.check(marker.x > 118 && marker.x < 120 && marker.height === 20, "the marker stands on that edge")
    t.check(!drag.dropBarModuleAtTarget(first, third, true), "without a shell nothing is moved")
    bar.shell = savingShell
    t.check(drag.dropBarModuleAtTarget(first, second, true), "a drop is saved")
    t.equal(savingShell.config.bar.layout.left, ["hidden", "second", "first", "third"], "after the widget, before the next one shown")

    drag.beginBarMove(null)
    t.check(drag.barMoveActive && drag.barMoveCandidate === "top", "a bar move starts at its own edge")
    drag.finishBarMove()
    t.equal(savingShell.config.bar.position, "top", "letting go there changes nothing")
    drag.beginBarMove({
      screen: {
        width: 1000,
        height: 500
      }
    })
    drag.updateBarMove(Qt.point(500, 490))
    t.equal(drag.barMoveCandidate, "bottom", "the nearest edge is offered")
    drag.finishBarMove()
    t.equal(savingShell.config.bar.position, "bottom", "and saved")
    t.check(!drag.barMoveActive && drag.barMoveCandidate === "", "the move is over")
    bar.shell = null
    drag.setBarPosition("left")
    t.equal(bar.position, "left", "without a shell the bar itself moves")
    t.done()
  }
}
