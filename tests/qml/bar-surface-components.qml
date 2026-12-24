// Behaviour contracts for larger bar surface components.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.bar" as BarComponents
import "plugins/araneadev.shared" as Shared

ShellRoot {
  QmlTest {
    id: t
  }

  BarComponents.Bar {
    id: tooltipBar
    motionEnabled: false
    barConfig: ({
        transparent: false
      })
  }
  Item {
    id: firstTarget
    property bool tooltipHovered: true
  }
  Item {
    id: secondTarget
    property bool tooltipHovered: true
  }

  QtObject {
    id: barOwner
    property bool motionEnabled: true
    property bool vertical: false
    property bool transparent: false
    property color background: "black"
    property color barForeground: "white"
    property string position: "top"
    property QtObject drag: QtObject {
      property var barDragSource: null
    }
    property QtObject clicks: QtObject {
      function moduleClickTargetAt(item, x, y) {
        return false
      }
    }
    property var activePopout: null
    property var barWidgetRegistry: null
    property var shell: null
    function registerModuleSlot(item) {
    }
    function unregisterModuleSlot(item) {
    }
  }

  BarComponents.BarModuleSlot {
    id: slot
    owner: barOwner
    width: 30
    height: 30
    moduleId: "clock"
    openIndicatorVisible: true
  }

  BarComponents.BarDragOverlay {
    id: drag
    active: true
    barPosition: "top"
  }
  BarComponents.CenterGestureArea {
    id: gesture
  }
  BarComponents.CustomCommandModule {
    id: custom
    entry: ({
        id: "custom"
      })
  }

  BarComponents.Bar {
    id: leftBar
    motionEnabled: false
    barConfig: ({
        position: "left",
        transparent: true
      })
  }

  Component.onCompleted: {
    t.equal(tooltipBar.surfaceSize, tooltipBar.barSize + Shared.Straylight.barInset, "the bar surface includes the slab inset")
    t.check(!tooltipBar.slabGlass, "an opaque bar config gives the solid slab")
    t.check(leftBar.vertical && leftBar.slabGlass, "a left bar is a glass slab")
    t.check(Qt.colorEqual(leftBar.barForeground, leftBar.themeForeground), "a slab bar uses the theme foreground")
    t.equal(tooltipBar.barSizeFor("any-screen"), tooltipBar.surfaceSize, "panels clear the bar's inset, not just the slab")
    t.check(t.findChild(tooltipBar, "glassKeeper") !== null, "the bar keeps the glass applied across Hyprland reloads")
    var stockApi = tooltipBar.pluginBarApiFor("omarchy.power", "omarchy.power", true)
    t.equal(stockApi.barSizeFor("any-screen"), tooltipBar.surfaceSize, "stock panels hosted on the bar clear its inset")
    t.equal(stockApi.barSize, tooltipBar.barSize, "widgets keep the slab's thickness for their own height")
    var sizes = tooltipBar.screenBarSizes
    t.check(Object.keys(sizes).every(function (k) {
      return sizes[k] === tooltipBar.surfaceSize
    }), "every screen reports the bar's full thickness to the shell")
    t.equal(slot.moduleId, "clock", "bar slots expose module identity")
    t.equal(slot.openIndicatorVisible, true, "bar slots expose indicator state")
    t.equal(drag.active, true, "bar drag overlays expose active state")
    t.equal(drag.barPosition, "top", "bar drag overlays expose bar position")
    t.equal(gesture.dragThreshold > 0, true, "center gesture areas expose a drag threshold")
    t.equal(custom.moduleName, "custom", "custom command modules expose their entry identity")
    slot.openIndicatorVisible = false
    t.step(200, function () {
      var indicator = t.childrenOf(slot).find(function (item) {
        return item.z === 50
      })
      t.check(indicator && indicator.opacity === 0, "bar indicator finishes its hide animation")
      barOwner.motionEnabled = false
      slot.openIndicatorVisible = true
      t.equal(indicator.opacity, 0.75, "bar indicator changes immediately with motion disabled")
      tooltipBar.showTooltip(firstTarget, "First")
      t.check(!tooltipBar.tooltipShown, "first tooltip waits for initial delay")
      t.waitFor(function () {
        return tooltipBar.tooltipShown
      }, 1000, "first tooltip appears", function () {
        tooltipBar.hideTooltip(firstTarget)
        t.step(350, function () {
          tooltipBar.showTooltip(secondTarget, "Second")
          t.step(30, function () {
            t.check(tooltipBar.tooltipShown && tooltipBar.tooltipText === "Second", "tooltip handoff across the icon gap skips the initial delay")
            t.done()
          })
        })
      })
    })
  }
}
