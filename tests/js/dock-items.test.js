// The dock's apps: pins, which windows show and under which app, their order,
// the window a click picks and the mark beside an icon.
const assert = require("node:assert/strict")
const { test } = require("node:test")

const dock = require("../../plugins/araneadev.dock/DockItems.js")

test("pins come from the user, or the defaults when none were saved", () => {
  assert.deepEqual(dock.pinnedIds({ pinned: ["a.desktop", "a", " ", "b"] }, { pinned: ["z"] }), [
    "a",
    "b"
  ])
  assert.deepEqual(dock.pinnedIds({ pinned: [] }, { pinned: ["z"] }), [])
  assert.deepEqual(dock.pinnedIds({}, { pinned: ["z"] }), ["z"])
  assert.deepEqual(dock.pinnedIds(null, null), [])
})

test("only app windows on regular workspaces show, and every minimized one", () => {
  assert.equal(dock.isDockWindow({ key: "a", hasEntry: true, workspaceId: 2 }), true)
  assert.equal(dock.isDockWindow({ key: "a", hasEntry: true, workspaceId: -98 }), false)
  assert.equal(dock.isDockWindow({ key: "a", hasEntry: false, workspaceId: 2 }), false)
  assert.equal(dock.isDockWindow({ key: "a", minimized: true, workspaceId: -98 }), true)
  assert.equal(dock.isDockWindow({ minimized: true }), false)
  assert.equal(dock.isMinimizedWorkspace("special:minimized"), true)
  assert.equal(dock.isMinimizedWorkspace("special:scratchpad"), false)
})

test("a terminal app's window is claimed by the entry that named it", () => {
  const entries = [
    { id: "btop", execString: "foot --app-id=org.omarchy.btop btop" },
    { id: "nvim", command: ["/usr/bin/nvim", "%F"], runInTerminal: true }
  ]
  assert.equal(dock.claimingEntryId("org.omarchy.btop", entries), "btop")
  assert.equal(dock.claimingEntryId("org.omarchy.nvim", entries), "nvim")
  assert.equal(dock.claimingEntryId("org.omarchy.htop", entries), "")
  assert.equal(dock.claimingEntryId("firefox", entries), "")
  assert.equal(dock.claimingEntryId("", entries), "")
})

test("a web app's other windows go to the entry on the same host", () => {
  const entries = [{ id: "HEY", startupClass: "chrome-app.hey.com__-Default" }]
  assert.equal(dock.webAppEntryId("chrome-app.hey.com__new-Default", entries), "HEY")
  assert.equal(dock.webAppEntryId("chrome-zoom.us__-Default", entries), "")
  assert.equal(dock.webAppEntryId("firefox", entries), "")
})

test("an icon is looked up by entry, then app id, then Omarchy's own", () => {
  assert.deepEqual(dock.iconCandidates("gimp", "org.gimp"), ["gimp"])
  assert.deepEqual(dock.iconCandidates("", "org.gimp"), ["org.gimp"])
  assert.deepEqual(dock.iconCandidates("", "org.omarchy.agent"), [
    "org.omarchy.agent",
    "agent",
    "omarchy"
  ])
  assert.deepEqual(dock.iconCandidates("", "Omarchy"), ["Omarchy", "omarchy"])
  assert.deepEqual(dock.iconCandidates("", ""), [])
})

test("a pinned Terminal claims any terminal that is not pinned itself", () => {
  assert.equal(
    dock.standInKey("foot", ["TerminalEmulator"], ["omarchy-terminal"]),
    "omarchy-terminal"
  )
  assert.equal(dock.standInKey("foot", ["TerminalEmulator"], ["omarchy-terminal", "foot"]), "foot")
  assert.equal(dock.standInKey("foot", ["TerminalEmulator"], []), "foot")
})

test("pins lead, then running apps by their first window", () => {
  const windows = [
    { key: "c", hasEntry: true, workspaceId: 1 },
    { key: "a", hasEntry: true, workspaceId: 1 },
    { key: "c", hasEntry: true, workspaceId: 2 },
    { key: "hidden", hasEntry: false, workspaceId: 1 }
  ]
  const items = dock.buildItems(["a", "b"], windows)
  assert.deepEqual(
    items.map((item) => [item.key, item.pinned, item.windows.length]),
    [
      ["a", true, 1],
      ["b", true, 0],
      ["c", false, 2]
    ]
  )
  assert.deepEqual(
    dock.orderItems(items, ["c", "gone", "a", "c"]).map((item) => item.key),
    ["c", "a", "b"]
  )
})

test("the session order follows moves and yields to other pins", () => {
  assert.deepEqual(dock.orderWithKeyAt(["a", "b", "c"], "a", 2), ["b", "c", "a"])
  assert.deepEqual(dock.orderWithKeyAt(["a", "b"], "z", 99), ["a", "b", "z"])
  assert.equal(dock.orderKeepsPins(["b", "x", "a"], ["b", "a"]), true)
  assert.equal(dock.orderKeepsPins(["b", "a"], ["a", "b"]), false)
})

test("saved pins keep the ones the dock cannot show", () => {
  assert.deepEqual(dock.pinsInOrder(["b", "x", "a"], { a: true, b: true }, ["a", "gone", "b"]), [
    "b",
    "a",
    "gone"
  ])
})

test("a click prefers this workspace, then minimized windows, and cycles", () => {
  const windows = [
    { workspaceId: 3 },
    { workspaceId: -98, minimized: true },
    { workspaceId: 1 },
    { workspaceId: 1 }
  ]
  assert.equal(dock.pickWindow(windows, 1), 2)
  windows[2].activated = true
  assert.equal(dock.pickWindow(windows, 1), 3)
  assert.equal(dock.pickWindow([], 1), -1)
})

test("a click mode decides when a click launches instead", () => {
  const windows = [{ workspaceId: 3 }, { workspaceId: 1 }]
  assert.equal(dock.pickClickWindow("", windows, 1), 1)
  assert.equal(dock.pickClickWindow("new", windows, 1), -1)
  assert.equal(dock.pickClickWindow("workspace", windows, 1), 1)
  assert.equal(dock.pickClickWindow("workspace", windows, 2), -1)
  assert.equal(dock.pickClickWindow("new", [{ minimized: true }], 1), 0)
})

test("click modes are read from Omarchy's desktop entry scan", () => {
  assert.deepEqual(dock.clickModes("hidden\tx\ndock-click\tnew\tfoot.desktop\ndock-click\tbad\n"), {
    foot: "new"
  })
  assert.deepEqual(dock.clickModes(""), {})
})

test("the mark tells starting, active, running and minimized apart", () => {
  assert.equal(dock.markFor(null, false), "none")
  assert.equal(dock.markFor({ key: "a" }, false), "none")
  assert.equal(dock.markFor(null, true), "launching")
  assert.equal(dock.markFor({ key: "a", windows: [{ minimized: true }] }, false), "minimized")
  assert.equal(dock.markFor({ key: "a", windows: [{ minimized: true }, {}] }, false), "running")
  assert.equal(dock.markFor({ key: "a", windows: [{}, { activated: true }] }, false), "active")
})

test("a terminal app launches through Omarchy's TUI launcher", () => {
  assert.deepEqual(dock.launchWords({ id: "nvim", runInTerminal: true, command: ["nvim", "%F"] }), [
    "omarchy-launch-tui",
    "nvim"
  ])
  assert.deepEqual(dock.launchWords({ id: "foot", command: ["foot"] }), [
    "uwsm-app",
    "--",
    "gtk-launch",
    "--",
    "foot.desktop"
  ])
})
