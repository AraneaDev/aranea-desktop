// Behaviour of the Aranea dock (araneadev.dock) offscreen, with stand-in apps
// and windows: it reads its settings from shell.json, its apps button opens
// Aranea's app grid, `omarchy.dock` calls reach the right plugin whichever one
// loads first, clicks focus, restore or launch, moves are saved as pins, the
// menus act, and an auto-hidden dock tucks away.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "lib"
import "plugins/araneadev.dock" as DockPlugin
import "plugins/araneadev.menu" as Menu

ShellRoot {
  id: shell

  // Shell commands the dock ran.
  property var ran: []
  // Hyprland dispatchers the dock ran.
  property var dispatched: []
  // Plugins the dock asked the host to hide.
  property var hidden: []
  // Windows closed.
  property int closed: 0
  // Where the test keeps its shell.json.
  readonly property string configPath: Quickshell.env("HOME") + "/dock-shell.json"

  // A desktop entry.
  function entry(id: string, name: string): var {
    return {
      id: id,
      name: name,
      icon: id,
      categories: [],
      command: [id],
      noDisplay: false
    }
  }

  // A window as Hyprland lists it.
  function win(appId: string, address: string, workspace: int, name: string, activated: bool): var {
    return {
      address: address,
      workspace: {
        id: workspace,
        name: name
      },
      wayland: {
        appId: appId,
        activated: activated,
        parent: null,
        close: function () {
          shell.closed++
        }
      }
    }
  }

  // Saves the dock settings to the test's shell.json.
  function save(settings): void {
    writer.command = ["bash", "-c", "printf '%s' \"$1\" >\"$2.new\" && mv \"$2.new\" \"$2\"", "bash", JSON.stringify({
        version: 1,
        dock: settings
      }), shell.configPath]
    writer.running = true
  }

  // What ran since the last call, on one line.
  function taken(): string {
    var commands = shell.ran.join("|")
    shell.ran = []
    return commands
  }

  // The keys on the dock, in order.
  function keys(): string {
    var list = []
    for (var i = 0; i < service.apps.model.count; i++)
      list.push(service.apps.model.get(i).key)
    return list.join()
  }

  QmlTest {
    id: t
  }

  Process {
    id: writer
  }

  QtObject {
    id: host
    // Stand-in bar state.
    property var bar: ({
        position: "top",
        barHidden: false
      })
    // Records a hide.
    function hide(id) {
      shell.hidden = shell.hidden.concat([id])
    }
  }

  QtObject {
    id: library
    // Apps the library launched.
    property var launched: []
    // No icons here.
    function iconSource(names) {
      return ""
    }
    // Records a launch.
    function launch(id, name) {
      library.launched = library.launched.concat([id])
    }
    // The grid lists nothing.
    function sortedEntries(query) {
      return []
    }
    // Nothing to scan.
    function refreshIcons() {
    }
  }

  Menu.MenuStyle {
    id: menuStyle
  }

  // Aranea's app grid, loaded and unloaded like the menu that owns it.
  Component {
    id: gridComponent
    Menu.AppGrid {
      windowEnabled: false
      appLibrary: library
      style: menuStyle
      run: function (command) {}
    }
  }

  // A second dock, loaded late.
  Component {
    id: lateDock
    DockPlugin.Dock {
      windowEnabled: false
      run: function (command) {}
    }
  }

  DockPlugin.Dock {
    id: service
    windowEnabled: false
    shell: host
    run: function (command) {
      shell.ran = shell.ran.concat([command])
    }
    dispatch: function (command) {
      shell.dispatched = shell.dispatched.concat([command])
    }
  }

  // What a monitor shows; its workspace is never one Hyprland knows.
  Item {
    width: 1600
    height: 900
    DockPlugin.DockSurface {
      id: surface
      width: 1600
      height: depth
      dock: service
      screen: ({
          width: 1600,
          height: 900
        })
      workspaceId: 1
      hasWorkspace: true
    }
  }

  Component.onCompleted: {
    service.apps.byId = function (id) {
      return ["files", "foot", "gimp"].indexOf(id) >= 0 ? shell.entry(id, id.toUpperCase()) : null
    }
    service.apps.guess = service.apps.byId
    service.config.userPath = shell.configPath
    shell.save({
      pinned: ["files", "foot", "missing"],
      position: "left"
    })
    t.waitFor(function () {
      return shell.keys() === "files,foot"
    }, 5000, "the pins in shell.json show, without an app that is not installed", shell.checkIpc)
  }

  // Every `omarchy.dock` call, with the grid loaded before and after the dock.
  function checkIpc(): void {
    var registry = Commons.IpcRegistry
    t.check(shell.taken().indexOf("omarchy-dock sync-glass") >= 0, "the blur is matched to the settings at the start")
    t.equal(surface.position, "left", "the position comes from shell.json")
    t.check(surface.vertical, "a left dock runs down the side")

    registry.call("omarchy.dock", "apps", [])
    t.equal(shell.taken(), "omarchy-menu summon", "without Aranea's menu the button opens the menu that is there")

    var grid = gridComponent.createObject(shell)
    t.step(100, function () {
      t.check(service.askGrid("close", []).ran, "a grid that loads after the dock is found")
      registry.call("omarchy.dock", "apps", [])
      t.check(grid.opened, "the apps call opens Aranea's grid")
      registry.call("omarchy.dock", "apps", [])
      t.check(!grid.opened, "and closes it")
      shell.hidden = []
      service.openApps()
      t.check(grid.opened, "the apps button opens Aranea's grid")
      t.equal(shell.hidden, ["omarchy.menu"], "and closes the menu")
      service.closeApps()
      t.check(!grid.opened, "the host can close it through the dock")
      t.equal(shell.taken(), "", "no command is needed for any of it")

      var generation = service.layouts.generation
      registry.call("omarchy.dock", "refresh", [])
      t.equal(service.layouts.generation, generation + 1, "refresh still reaches the dock")

      // A dock that loads after the grid registers behind it.
      var late = lateDock.createObject(shell)
      t.step(100, function () {
        registry.call("omarchy.dock", "apps", [])
        t.check(grid.opened, "the grid still answers with a dock that loaded last")
        grid.close()
        late.openApps()
        t.check(grid.opened, "and that dock's button opens it")
        grid.close()
        late.destroy()
        grid.destroy()
        t.waitFor(function () {
          return !service.askGrid("close", []).ran
        }, 5000, "the dock notices the grid is gone", function () {
          registry.call("omarchy.dock", "apps", [])
          t.equal(shell.taken(), "omarchy-menu summon", "and answers the call again")
          gridComponent.createObject(shell)
          t.step(100, shell.checkClicks)
        })
      })
    })
  }

  // What a click does, and how the slots are marked.
  function checkClicks(): void {
    service.apps.toplevels = [shell.win("gimp", "a1", 1, "1", true), shell.win("foot", "b2", -98, "special:minimized", false), shell.win("ghost", "c3", 1, "1", false)]
    t.equal(shell.keys(), "files,foot,gimp", "running apps follow the pins, without a window no entry claims")
    var apps = service.apps
    service.activate(apps.itemFor("files"))
    t.equal(library.launched, ["files"], "a click launches an app that is not running")
    t.check(service.launches.isLaunching("files"), "and marks it as starting")
    service.launches.layerOpened("omarchy-osd")
    t.check(service.launches.isLaunching("files"), "another layer does not end the wait")
    service.launches.layerOpened("omarchy-keyboard-panel")
    t.check(!service.launches.isLaunching("files"), "a panel that opens does")

    shell.dispatched = []
    service.activate(apps.itemFor("gimp"))
    t.check(shell.dispatched[0].indexOf("focus({ window = \"address:0xa1\"") >= 0, "a click focuses a running app")
    apps.clickModes = {
      gimp: "new"
    }
    service.activate(apps.itemFor("gimp"))
    t.equal(library.launched, ["files", "gimp"], "an app that wants a new window gets one")
    service.quit(apps.itemFor("gimp"))
    t.equal(shell.closed, 1, "quit closes its windows")
    shell.checkPins()
  }

  // Reordering, pinning and the menus.
  function checkPins(): void {
    var apps = service.apps
    shell.taken()
    apps.moveItem(1, 0)
    t.equal(shell.keys(), "foot,files,gimp", "a move shows at once")
    t.equal(shell.taken(), "omarchy-dock pinned 'foot' 'files' 'missing'", "and is saved, with a pin the dock cannot show")

    var menus = surface.menus
    menus.openFor(apps.itemFor("gimp"), surface.body)
    t.equal(menus.rows.map(function (row) {
      return row.action
    }), ["launch", "pin", "quit"], "a running app can be launched again, kept or quit")
    t.check(menus.rows[2].destructive === true && !menus.rows[1].destructive, "only quitting is destructive")
    menus.trigger("pin")
    t.equal(shell.taken(), "omarchy-dock pinned 'foot' 'files' 'gimp' 'missing'", "keeping an app saves it at the end")
    t.check(!menus.open, "a row closes the menu")
    apps.setPinned("gimp", false)
    t.equal(shell.taken(), "omarchy-dock unpin 'gimp'", "and taking it out saves that")

    menus.openSettings(surface.body)
    t.equal(menus.choices.position.map(function (choice) {
      return choice[0]
    }), ["bottom", "left", "right"], "the bar's edge is not offered")
    t.equal(menus.current.position, "left", "the menu ticks the position in effect")
    menus.choose("position", "left")
    t.equal(shell.taken(), "", "the edge it is on changes nothing")
    menus.choose("visibility", "hidden")
    menus.choose("background", "none")
    menus.choose("position", "right")
    t.equal(shell.taken(), "omarchy-dock visibility hidden|omarchy-dock background none|omarchy-dock position right", "choices go through omarchy-dock")
    menus.choose("layout", "floating")
    t.check(shell.taken().indexOf("omarchy-hyprland-workspace-layout-toggle floating") === 0, "a layout goes through the layout commands")
    // The save comes back, as it would from omarchy-dock.
    shell.save({
      pinned: ["foot", "files", "missing"],
      position: "left"
    })
    t.waitFor(function () {
      return service.apps.pendingPins === null
    }, 5000, "saved pins end the wait for them", shell.checkReveal)
  }

  // Settings written elsewhere, the shelf and hiding.
  function checkReveal(): void {
    var shelf = t.findChild(surface, "dockShelf")
    t.check(!surface.glassy && !surface.reveal.autohide, "an empty workspace has a clear dock that stays out")
    surface.occupied = true
    t.check(surface.glassy && surface.reveal.tucked === !surface.reveal.held, "a window brings the shelf and lets the dock hide")
    surface.reveal.revealed = true
    t.check(surface.contentShown, "the pointer calls it up")
    surface.fullscreenMode = 2
    t.check(!surface.shown, "a fullscreen window covers it")
    surface.fullscreenMode = 0
    surface.occupied = false

    surface.drag.follow(0, surface.slotSize * 1.1)
    t.equal([surface.drag.shiftOf(1), surface.drag.shiftOf(2), surface.drag.to], [-surface.slotSize, 0, 1], "a dragged app makes its neighbour step aside")
    surface.drag.end(Qt.point(0, 0))
    t.check(surface.drag.hoverStale && !surface.drag.active, "a drop ends the drag")

    surface.mover.track(Qt.point(800, 899))
    t.equal(service.move.edge, "bottom", "a dragged dock previews the nearest edge")
    surface.mover.end()
    t.equal(service.move.edge, "", "and the preview ends with the drag")

    shell.save({
      pinned: ["gimp", "files"],
      background: "none",
      visibility: "always"
    })
    t.waitFor(function () {
      return shell.keys() === "gimp,files,foot"
    }, 5000, "pins saved elsewhere take over from the session's order", function () {
      t.equal([surface.position, surface.glassy, service.blurred], ["bottom", false, false], "so do the other settings")
      t.check(shell.taken().indexOf("omarchy-dock sync-glass") >= 0, "a dock without a shelf drops the blur")
      t.step(50, function () {
        t.check(!shelf.visible, "and draws no shelf")
        shell.save({
          visibility: "off"
        })
        t.waitFor(function () {
          return !surface.present
        }, 5000, "a dock turned off is gone", t.done)
      })
    })
  }
}
