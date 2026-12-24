// Characterize the production Bar API before and after controller extraction.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.bar" as Bar

ShellRoot {
  QmlTest {
    id: t
  }
  BarForegroundFixture {
    id: fixture
  }
  Bar.Bar {
    id: owner
    motionEnabled: false
    themeForeground: "#123456"
    themeContrastForeground: "#abcdef"
    barConfig: ({
        transparent: false
      })
  }

  // Stands in for a widget with an open dropdown.
  component FakePopout: QtObject {
    property bool opened: true
    property int closes: 0
    function close() {
      closes++
      opened = false
    }
  }
  FakePopout {
    id: activePopout
  }
  FakePopout {
    id: otherPopout
  }
  // Omarchy clears overlays through closePopouts when all windows close.
  function checkClosePopouts() {
    var slots = owner.moduleSlots
    owner.activePopout = activePopout
    owner.moduleSlots = [
      {
        activeItem: activePopout
      },
      {
        activeItem: otherPopout
      },
      {
        activeItem: null
      }
    ]
    owner.closePopouts()
    owner.closePopouts()
    t.equal([activePopout.opened, otherPopout.opened, otherPopout.closes], [false, false, 1], "closePopouts closes every open dropdown once")
    owner.activePopout = null
    owner.moduleSlots = slots
  }

  Component.onCompleted: fixture.configure({
    started: 0,
    finished: 0,
    calls: [],
    delay: 0.5,
    response: "  #AaBbcC  "
  }, function () {
    checkClosePopouts()
    owner.setRequestedTransparency(true)
    t.check(owner.transparent, "bar surface becomes transparent before its probe completes")
    t.check(!owner.useTransparentForeground, "pending bar probe keeps the theme foreground")
    t.waitFor(function () {
      return owner.useTransparentForeground
    }, 2000, "bar API receives the contrast result", function () {
      t.check(Qt.colorEqual(owner.transparentForeground, "#aabbcc"), "the probe result stays exposed")
      t.check(Qt.colorEqual(owner.barForeground, owner.themeForeground), "the Straylight slab keeps the theme foreground")
      var api = owner.pluginBarApiFor("araneadev.clock", "araneadev.clock", true)
      t.check(Qt.colorEqual(api.barForeground, owner.themeForeground) && api.transparent, "plugin API observes the glass bar with the theme foreground")
      owner.setRequestedTransparency(false)
      t.check(!owner.transparent && !owner.useTransparentForeground, "opaque request resets the bar synchronously")
      t.check(Qt.colorEqual(owner.transparentForeground, "#123456") && Qt.colorEqual(api.barForeground, "#123456"), "opaque request resets both root and plugin foreground")
      t.check(!owner.foregroundAnimationEnabled, "opaque foreground jumps without animation")
      Qt.callLater(function () {
        t.check(!owner.foregroundAnimationEnabled, "foreground animation stays disabled through the first deferred turn")
        Qt.callLater(function () {
          t.check(owner.foregroundAnimationEnabled && api.foregroundAnimationEnabled, "foreground animation returns on the second deferred turn")
          // An opaque request one turn after another: the first one's pending
          // restore must not end the second one's suppression early.
          owner.setRequestedTransparency(false)
          Qt.callLater(function () {
            owner.setRequestedTransparency(false)
            Qt.callLater(function () {
              t.check(!owner.foregroundAnimationEnabled, "an older restore does not re-enable animation during a newer jump")
              Qt.callLater(function () {
                t.check(owner.foregroundAnimationEnabled, "the newest restore still re-enables animation")
                owner.setRequestedTransparency(true)
                t.waitFor(function () {
                  return fixture.state.finished === 2
                }, 2000, "second transparent probe finishes", function () {
                  owner.barConfig = {
                    transparent: true,
                    unrelatedSetting: "changed"
                  }
                  t.step(350, function () {
                    t.equal(fixture.state.started, 2, "unrelated persisted setting does not probe contrast")
                    fixture.changeWallpaper(function () {
                      t.waitFor(function () {
                        return fixture.state.finished === 3
                      }, 2000, "wallpaper refresh completes", function () {
                        t.step(250, function () {
                          t.equal(fixture.state.started, 3, "wallpaper change schedules one debounced probe")
                          t.done()
                        })
                      })
                    })
                  })
                })
              })
            })
          })
        })
      })
    })
  })
}
