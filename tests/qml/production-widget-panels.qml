// Exercise each widget's real panel source and its injected live properties.
// The runner adapts only SpringPanel's native window; no test panel host is used.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.clock" as Clock
import "plugins/araneadev.weather" as Weather

ShellRoot {
  id: testRoot
  QmlTest {
    id: t
  }
  QtObject {
    id: fakeBar
    property string position: "top"
    property bool vertical: false
    property int barSize: 26
    property color foreground: "white"
    property color barForeground: "white"
    property color background: "#17151f"
    property string fontFamily: "monospace"
    property bool foregroundAnimationEnabled: false
    property color urgent: "#ff6688"
    property var activePopout: null
    function requestPopout(owner) {
      activePopout = owner
    }
    function releasePopout(owner) {
      if (activePopout === owner)
        activePopout = null
    }
    function hideTooltip(owner) {
    }
    function setCenterHoverRevealSuppressed(value) {
    }
    function moduleWidgets(name) {
      return []
    }
  }
  Clock.BarWidget {
    id: clock
    bar: fakeBar
    settings: ({
        format: "HH:mm",
        fixtureRevision: 1
      })
  }
  Weather.BarWidget {
    id: weather
    bar: fakeBar
    settings: ({
        fixtureRevision: 1
      })
  }
  Component.onCompleted: t.step(0, function () {
    checkPanel(clock, clock.clockPanel, "clock")
    checkPanel(weather, weather.weatherPanel, "weather")
    clock.settings = {
      format: "HH:mm",
      fixtureRevision: 2
    }
    weather.settings = {
      fixtureRevision: 2
    }
    t.equal(clock.clockPanel.settings.fixtureRevision, 2, "production clock settings update reaches its panel")
    t.equal(weather.weatherPanel.settings.fixtureRevision, 2, "production weather settings update reaches its panel")
    t.done()
  })
  // Checks the production panel's injected properties and open/close contract.
  function checkPanel(widget, panel, name) {
    t.check(panel !== null, name + " loads its real Panel.qml")
    if (!panel)
      return
    t.check(panel.bar === fakeBar, name + " injects the production bar")
    t.check(panel.hostWidget === widget && panel.barIdentity === widget, name + " injects the production owner identity")
    t.check(panel.anchorItem !== null, name + " injects the bar anchor")
    t.equal(panel.settings.fixtureRevision, 1, name + " injects initial settings")
    widget.open()
    t.check(widget.opened && panel.opened, name + " opens its production panel")
    widget.close()
    t.check(!widget.opened && !panel.opened, name + " closes its production panel")
  }
}
