// Offscreen QML coverage for the workspace bar widget, including the test
// panel host dropping its cursor key when that workspace goes away.
import QtQuick
import Quickshell
import Quickshell.Io
import "lib"
import "plugins/araneadev.workspaces" as Workspace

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
    function run(command) {
      testRoot.lastCommand = command
    }
    function hideTooltip(owner) {
    }
  }

  // Last command sent through the fake bar.
  property string lastCommand: ""

  Workspace.BarWidget {
    id: widget
    bar: fakeBar
    testWorkspaces: [
      {
        id: 1,
        windows: [
          {
            address: "a"
          }
        ]
      },
      {
        id: 2,
        windows: []
      },
      {
        id: 3,
        windows: [
          {
            title: "Editor",
            appId: "nvim"
          }
        ],
        urgent: true
      }
    ]
    testFocusedWorkspace: 1
  }

  Workspace.BarWidget {
    id: tabsWidget
    bar: fakeBar
    testWorkspaces: [
      {
        id: 1,
        windows: [
          {
            address: "a"
          }
        ]
      },
      {
        id: 2,
        windows: []
      },
      {
        id: 3,
        windows: [
          {
            address: "c"
          }
        ]
      },
      {
        id: 4,
        windows: [],
        urgent: true
      },
      {
        id: 5,
        windows: []
      }
    ]
    testFocusedWorkspace: 2
    testLayoutMode: "scrolling"
  }

  // A left bar, for the chips' geometry when the slant runs down the tab.
  QtObject {
    id: sideBar
    property string position: "left"
    property bool vertical: true
    property int barSize: 26
    property color foreground: "white"
    property color barForeground: "white"
    property color background: "#17151f"
    property string fontFamily: "monospace"
    property bool foregroundAnimationEnabled: false
    property color urgent: "#ff6688"
    property var activePopout: null
    function run(command) {
    }
    function requestPopout(owner) {
    }
    function releasePopout(owner) {
    }
    function hideTooltip(owner) {
    }
  }
  Workspace.BarWidget {
    id: sideWidget
    bar: sideBar
    testWorkspaces: [
      {
        id: 1,
        windows: []
      },
      {
        id: 2,
        windows: []
      },
      {
        id: 3,
        windows: [],
        urgent: true
      }
    ]
    testFocusedWorkspace: 2
    testLayoutMode: "dwindle"
  }

  // A stand-in layout reader: it reads the mode file, then answers slowly.
  readonly property string modeFile: Quickshell.env("TMPDIR") + "/aranea-layout-mode"
  Process {
    id: modeWriter
  }
  // Writes MODE to the stand-in reader's file.
  function writeMode(mode) {
    modeWriter.command = ["sh", "-c", "printf %s \"$1\" > \"$2\"", "sh", mode, testRoot.modeFile]
    modeWriter.running = true
  }

  Workspace.BarWidget {
    id: raceWidget
    bar: fakeBar
    testWorkspaces: [
      {
        id: 1,
        windows: []
      }
    ]
    testFocusedWorkspace: 1
    layoutReader: ["sh", "-c", "m=$(cat \"$1\"); sleep 0.4; printf %s \"$m\"", "sh", testRoot.modeFile]
  }

  // A bar that, like the real one, lists only this plugin's own copies.
  QtObject {
    id: sharedBar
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
    function run(command) {
    }
    function requestPopout(owner) {
    }
    function releasePopout(owner) {
    }
    function hideTooltip(owner) {
    }
    function moduleWidgets(name) {
      return name === "araneadev.workspaces" ? [cacheWidget] : []
    }
  }

  // One line per layout read, so the cache test can count them.
  readonly property string readLog: Quickshell.env("TMPDIR") + "/aranea-layout-reads"
  Workspace.BarWidget {
    id: cacheWidget
    bar: sharedBar
    testWorkspaces: [
      {
        id: 1,
        windows: []
      },
      {
        id: 2,
        windows: []
      }
    ]
    testFocusedWorkspace: 1
    layoutReader: ["sh", "-c", "echo \"$2\" >> \"$1\"; sleep 0.2; cat \"$3\"", "sh", testRoot.readLog, "", testRoot.modeFile]
    layoutStateDir: Quickshell.env("TMPDIR") + "/aranea-workspace-layouts"
  }
  Process {
    id: logReader
    property string text: ""
    stdout: StdioCollector {
      onStreamFinished: logReader.text = text
    }
  }

  // Runs FN once the last modeWriter command has finished.
  function afterWrite(fn) {
    t.waitFor(function () {
      return !modeWriter.running
    }, 2000, "the layout fixture is written", fn)
  }

  // Each workspace's layout is read once and kept; a workspace not read yet
  // shows its number rather than another workspace's glyph.
  function checkLayoutCache() {
    var tab2 = t.findChild(cacheWidget, "workspaceTab2")
    modeWriter.command = ["rm", "-f", testRoot.readLog]
    modeWriter.running = true
    afterWrite(function () {
      cacheWidget.refreshLayout()
      countReads("1", function () {
        t.waitFor(function () {
          return cacheWidget.layoutMode === "floating"
        }, 2000, "the first workspace's layout is read", function () {
          cacheWidget.testFocusedWorkspace = 2
          t.equal(cacheWidget.layoutMode, "", "a workspace not read yet has no layout")
          t.equal(t.findChild(tab2, "tabLabel").text, "2", "so its chip shows its number, not another glyph")
          t.waitFor(function () {
            return cacheWidget.layoutMode === "floating"
          }, 2000, "the second workspace's layout is read", function () {
            cacheWidget.testFocusedWorkspace = 1
            t.equal(cacheWidget.layoutMode, "floating", "going back shows the kept layout at once")
            t.step(300, function () {
              countReads("2", function () {
                t.equal(logReader.text.trim(), "2", "a workspace seen before is not read again")
                testRoot.checkLayoutWatch()
              })
            })
          })
        })
      })
    })
  }

  // Counts the layout reads until there are at least EXPECTED, then runs FN.
  function countReads(expected, fn) {
    logReader.text = ""
    logReader.command = ["sh", "-c", "cat \"$1\" 2>/dev/null | wc -l", "sh", testRoot.readLog]
    t.waitFor(function () {
      if (Number(logReader.text) >= Number(expected))
        return true
      logReader.running = true
      return false
    }, 2000, "layout reads reach " + expected, fn)
  }

  // The layout commands write or remove a workspace's file in Omarchy's
  // workspace-layouts folder; the widget reads again when one changes, so it
  // follows a change even when another widget answered the refresh IPC.
  function checkLayoutWatch() {
    testRoot.writeMode("scrolling")
    afterWrite(function () {
      modeWriter.command = ["sh", "-c", "mkdir -p \"$1\" && printf x > \"$1/1.lua\"", "sh", cacheWidget.layoutStateDir]
      modeWriter.running = true
      t.waitFor(function () {
        return cacheWidget.layoutMode === "scrolling"
      }, 2000, "a changed layout file makes the widget read again", t.done)
    })
  }

  // Set once the race's second refresh is sent; a blank layout after that
  // would flash the chip's number.
  property bool watchBlank: false
  // Whether the race widget's layout went blank while watched.
  property bool sawBlank: false
  Connections {
    target: raceWidget
    function onLayoutModeChanged() {
      if (testRoot.watchBlank && raceWidget.layoutMode === "")
        testRoot.sawBlank = true
    }
  }

  // A refresh that arrives while a read is running is not lost: the widget
  // reads again and ends on the new mode.
  function checkLayoutRace() {
    testRoot.writeMode("dwindle")
    afterWrite(function () {
      raceWidget.refreshLayout()
      t.waitFor(function () {
        return raceWidget.layoutMode === "dwindle"
      }, 2000, "the race starts from a read layout", function () {
        raceWidget.refreshLayout()
        t.step(100, function () {
          testRoot.writeMode("floating")
          afterWrite(function () {
            testRoot.watchBlank = true
            raceWidget.refreshLayout()
            t.waitFor(function () {
              return raceWidget.layoutMode === "floating"
            }, 2000, "a refresh during a read ends on the new layout", function () {
              t.check(!testRoot.sawBlank, "and the chip keeps its glyph meanwhile, never dropping to the number")
              testRoot.checkLayoutCache()
            })
          })
        })
      })
    })
  }

  Component.onCompleted: {
    var states = [1, 2, 3, 4, 5].map(function (id) {
      var tab = t.findChild(tabsWidget, "workspaceTab" + id)
      return tab ? tab.tabState : "missing"
    })
    t.equal(states, ["occupied", "active", "occupied", "urgent", "empty"], "each workspace tab shows its state")
    t.equal(states.filter(function (s) {
      return s === "active"
    }).length, 1, "only the focused workspace's tab is active")
    t.check(!t.findChild(widget, 'workspaceProjectContext'), 'the bar holds no project label beside the dots')
    // Mockup chips: every workspace draws its slanted chip, the empty ones
    // faintly, and the active one shows its layout instead of its number.
    var emptyTab = t.findChild(tabsWidget, "workspaceTab5")
    // The slanted chip's bottom edge runs from its left side to its width
    // less the slant; the strand and an urgent edge both sit on it.
    var strand = t.findChild(tabsWidget, "workspaceActiveIndicator")
    var activeTab = t.findChild(tabsWidget, "workspaceTab2")
    var tabLeft = activeTab.mapToItem(strand.parent, 0, 0).x
    t.check(Math.abs(strand.destination - tabLeft) < 0.5, "the strand starts where the chip's bottom edge does: " + strand.destination + " vs " + tabLeft)
    // On a side bar the slant runs down the tab: the inner edge starts at the
    // tab's top.
    var sideStrand = t.findChild(sideWidget, "workspaceActiveIndicator")
    var sideTab = t.findChild(sideWidget, "workspaceTab2")
    t.check(sideWidget.vertical, "the side widget lies along a side bar")
    var sideTop = sideTab.mapToItem(sideStrand.parent, 0, 0).y
    t.check(Math.abs(sideStrand.destination - sideTop) < 0.5, "a side bar's strand starts at the chip's top: " + sideStrand.destination + " vs " + sideTop)
    var sideUrgent = t.findChild(t.findChild(sideWidget, "workspaceTab3"), "urgentEdge")
    t.check(sideUrgent !== null && Math.abs(sideUrgent.y) < 0.5, "a side bar's urgent edge starts at the chip's top: " + (sideUrgent ? sideUrgent.y : "missing"))
    var urgentEdge = t.findChild(t.findChild(tabsWidget, "workspaceTab4"), "urgentEdge")
    t.check(urgentEdge !== null && Math.abs(urgentEdge.x) < 0.5, "an urgent edge starts at the chip's bottom-left too: " + (urgentEdge ? urgentEdge.x : "missing"))
    t.check(t.findChild(tabsWidget, "overviewChip") !== null, "the overview button is a chip too")
    t.check(emptyTab.fillAlpha > 0, "an empty workspace still draws its chip")
    t.check(t.findChild(tabsWidget, "workspaceTab3").fillAlpha > emptyTab.fillAlpha, "a workspace with windows is a step brighter")
    var activeTab = t.findChild(tabsWidget, "workspaceTab2")
    t.equal(t.findChild(activeTab, "tabLabel").text, "󰝥", "the active chip shows its workspace's layout")
    t.equal(t.findChild(emptyTab, "tabLabel").text, "5", "other chips show their number")
    tabsWidget.captureActive = false
    activeTab.pressed(Qt.LeftButton)
    t.equal(testRoot.lastCommand, "omarchy-hyprland-workspace-layout-toggle", "a click on the active chip cycles its layout")
    emptyTab.pressed(Qt.LeftButton)
    t.check(testRoot.lastCommand.indexOf('workspace = "5"') >= 0, "a click on another chip focuses it")
    tabsWidget.testLayoutMode = "floating"
    tabsWidget.refreshLayout()
    t.equal(t.findChild(activeTab, "tabLabel").text, "󰔶", "a refresh re-reads the layout")
    widget.captureActive = false
    t.check(widget.activeWorkspaceId === 1, "active workspace is exposed")
    t.equal(widget.indicatorDots.length, 3, "all normal workspaces are dotted")
    t.check(widget.indicatorDots[2].urgent, "urgent workspace is marked")
    t.equal(widget.visibleStates[1].windowLabels, ["Editor"], "window label is available")
    widget.focusPanelWorkspace(3)
    t.check(testRoot.lastCommand.indexOf('workspace = "3"') >= 0, "popover workspace focus dispatches")
    t.check(widget.implicitWidth > 0 && widget.implicitHeight > 0, "widget has bar geometry")
    fakeBar.vertical = true
    t.check(widget.implicitHeight > 0, "vertical bar geometry remains valid")
    var panelHost = t.findChild(widget, "testPanelHost")
    t.check(panelHost !== null, "the test panel host is loaded")
    panelHost.cursorKey = "3"
    t.equal(panelHost.cursorRow, 1, "the cursor key names its workspace's row")
    widget.testWorkspaces = [
      {
        id: 3,
        windows: [
          {
            address: "c"
          }
        ]
      },
      {
        id: 1,
        windows: [
          {
            address: "a"
          }
        ]
      }
    ]
    t.equal(panelHost.cursorKey, "3", "a refresh that keeps the workspace keeps the cursor key")
    widget.testWorkspaces = [
      {
        id: 1,
        windows: [
          {
            address: "a"
          }
        ]
      }
    ]
    t.equal(panelHost.cursorRow, -1, "the workspace is gone")
    t.step(50, function () {
      t.equal(panelHost.cursorKey, "", "a workspace that goes away clears the cursor key")
      testRoot.checkLayoutRace()
    })
  }
}
