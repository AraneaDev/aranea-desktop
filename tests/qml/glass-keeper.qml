// The bar's GlassKeeper puts the Straylight blur back after Hyprland reloads
// its config (which drops runtime layer rules): one debounced apply per burst
// of reloads, nothing for other compositor events.
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.bar" as BarComponents

ShellRoot {
  QmlTest {
    id: t
  }
  // Commands the keeper ran.
  property var commands: []
  BarComponents.GlassKeeper {
    id: keeper
    debounceMs: 50
    runner: function (command) {
      commands = commands.concat([command])
    }
  }
  Component.onCompleted: {
    keeper.handleEvent("workspace")
    keeper.handleEvent("configreloaded")
    keeper.handleEvent("configreloaded")
    t.step(200, function () {
      t.equal(commands.length, 1, "a burst of reloads re-applies the glass once")
      t.check(commands.length === 1 && commands[0].indexOf("scripts/aranea-glass") >= 0 && /apply/.test(commands[0]), "it runs aranea-glass apply")
      keeper.handleEvent("activewindow")
      t.step(100, function () {
        t.equal(commands.length, 1, "other events leave the glass alone")
        t.done()
      })
    })
  }
}
