// Real menu presentation: hidden/reduced motion never keeps moving.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.menu" as Menu

ShellRoot {
  QmlTest {
    id: t
  }
  FloatingWindow {
    id: hostWindow
    visible: true
    implicitWidth: 600
    implicitHeight: 300
    Menu.MenuCardChrome {
      id: menu
      width: 560
      height: 280
      fullRootHeader: true
      motionEnabled: true
    }
  }
  Component.onCompleted: t.step(30, function () {
    var halo = t.findChild(menu, "menuOrbitalHalo")
    t.check(!!halo, "menu has layered halo")
    if (!halo) {
      t.done()
      return
    }
    t.check(halo.running, "presented root halo moves")
    var spider = t.findChild(menu, "menuBrandEmblem")
    t.equal(spider.rotation, 0, "spider remains fixed independently of halo")
    var spiderSize = spider.width
    menu.presented = false
    t.equal(halo.running, false, "closed menu stops halo")
    menu.presented = true
    menu.motionEnabled = false
    t.equal(halo.running, false, "reduced motion stops halo")
    menu.fullRootHeader = false
    t.equal(halo.visible, false, "compact search header hides halo")
    t.check(spider.width < spiderSize, "compact header preserves emblem sizing transition")
    menu.fullRootHeader = true
    menu.motionEnabled = true
    hostWindow.visible = false
    t.equal(halo.running, false, "hidden native menu window stops decorative loops")
    hostWindow.visible = true
    t.done()
  })
}
