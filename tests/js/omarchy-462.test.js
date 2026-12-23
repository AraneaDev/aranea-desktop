// Behaviour ported from Omarchy 4.6.1 and 4.6.2 into the Aranea forks: sink
// ports, OSD glyphs, multi-link captive portals, duplicate Bluetooth devices
// and important menu entries.
// Run with `node --test tests/js/` (tools/check runs it with coverage).
const assert = require("node:assert/strict")
const { test } = require("node:test")

const audio = require("../../plugins/araneadev.audio/Model.js")
const osd = require("../../plugins/araneadev.osd/OsdModel.js")
const network = require("../../plugins/araneadev.network/Model.js")
const bluetooth = require("../../plugins/araneadev.bluetooth/Model.js")
const menu = require("../../plugins/araneadev.menu/MenuModel.js")

const HEADPHONES = String.fromCodePoint(0xf02cb)

test("a sink's active port decides whether it is headphones", () => {
  const analog = { name: "alsa_output.analog", description: "Built-in Audio" }
  const headset = { name: "usb", description: "USB Headset" }
  assert.equal(audio.isHeadphones(analog, { headphones: true, label: "" }), true)
  assert.equal(audio.isHeadphones(headset, { headphones: false, label: "" }), false)
  assert.equal(audio.isHeadphones(headset, { headphones: undefined, label: "" }), true)
  assert.equal(audio.isHeadphones(headset), true)
  assert.equal(audio.sinkGlyph(analog, { headphones: true, label: "" }), HEADPHONES)
})

test("a multi-port sink's label names its active port once", () => {
  const sink = { name: "analog", description: "Built-in Audio" }
  const plain = audio.nodeLabel(sink)
  assert.equal(audio.sinkLabel(sink), plain)
  assert.equal(audio.sinkLabel(sink, { label: "" }), plain)
  assert.equal(audio.sinkLabel(sink, { label: "Line Out" }), plain + " · Line Out")
  assert.equal(audio.sinkLabel(sink, { label: plain.toUpperCase() }), plain)
})

test("the volume OSD shows headphones for a headphone port only", () => {
  const port = { headphones: true, label: "" }
  assert.equal(osd.stateForShow("volume-low", "", "20", "100", "", "0", port).icon, HEADPHONES)
  assert.notEqual(osd.stateForShow("volume-muted", "", "0", "100", "", "0", port).icon, HEADPHONES)
  assert.notEqual(osd.stateForShow("brightness", "", "20", "100", "", "0", port).icon, HEADPHONES)
  assert.notEqual(osd.stateForShow("volume", "Text", "", "100", "", "0", port).icon, HEADPHONES)
  assert.ok(osd.allIconGlyphs().includes(HEADPHONES), "the icon column fits the headphone glyph")
})

test("one link's portal wins over another link's limited state, never over full", () => {
  const states = { Portal: 1, Limited: 2, Full: 3, None: 4 }
  assert.equal(network.connectivityState("wifi", 2, states, true, "wlan0"), "portal")
  assert.equal(network.connectivityState("wifi", 3, states, true, "wlan0"), "full")
  assert.equal(network.connectivityState("wifi", 2, states, true, ""), "limited")
  assert.equal(network.connectivityState("wifi", 2, states, false, "wlan0"), "unknown")
  assert.equal(network.connectivityState("disconnected", 2, states, true, "wlan0"), "none")
})

test("a Bluetooth address listed twice is one row, in its most connected section", () => {
  const lists = bluetooth.deviceLists([
    { name: "Buds", address: "AA:BB:CC:DD:EE:01" },
    { name: "Buds", address: "aa:bb:cc:dd:ee:01", paired: true, connected: true },
    { name: "Buds", address: "AA:BB:CC:DD:EE:01", paired: true },
    { name: "Mouse", address: "AA:BB:CC:DD:EE:02" }
  ])
  assert.deepEqual([lists.connected.length, lists.known.length, lists.discovered.length], [1, 0, 1])
  // Without an address there is nothing to match on, so both stay.
  assert.equal(bluetooth.deviceLists([{ name: "A" }, { name: "A" }]).discovered.length, 2)
})

test("only devices sharing a name need their address to tell them apart", () => {
  const twin = { name: "Tag", address: "AA:BB:CC:DD:EE:01" }
  const other = { name: "Tag", address: "AA:BB:CC:DD:EE:02" }
  const mouse = { name: "Mouse", address: "AA:BB:CC:DD:EE:03" }
  assert.equal(bluetooth.sharesLabel([twin, other, mouse], twin), true)
  assert.equal(bluetooth.sharesLabel([twin, other, mouse], mouse), false)
  assert.equal(bluetooth.sharesLabel([], null), false)
})

test("an important menu entry wins a tie but not a better match", () => {
  const items = Object.fromEntries(
    menu
      .parseMenuJsonc(
        JSON.stringify({
          "a.omarchy": { label: "Omarchy", action: "a" },
          "b.omarchy": { label: "Omarchy", action: "b", important: true },
          "c.omarchy": { label: "About Omarchy", action: "c", important: true }
        })
      )
      .map((item, order) => [item.id, { ...item, order }])
  )
  assert.equal(items["b.omarchy"].important, true)
  assert.equal(items["a.omarchy"].important, false)
  const score = (id) => menu.searchScore(items, items[id], "omarchy")
  assert.ok(score("b.omarchy") < score("a.omarchy"))
  assert.ok(score("a.omarchy") < score("c.omarchy"))
})
