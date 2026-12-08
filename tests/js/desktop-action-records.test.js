const assert = require("node:assert/strict")
const { test } = require("node:test")
const {
  actionRecords,
  actionFamily
} = require("../../plugins/araneadev.menu/DesktopActionRecords.js")

test("changing DND preserves identity and distinguishes quiet hours from the manual preference", () => {
  const off = actionRecords({ dnd: { available: true, enabled: false, quietHours: true } })[0]
  const on = actionRecords({ dnd: { available: true, enabled: true, quietHours: true } })[0]
  assert.equal(off.key, "action:dnd")
  assert.equal(on.key, off.key)
  assert.match(off.label, /Enable/)
  assert.match(on.label, /Disable/)
  assert.match(off.detail, /quiet hours/i)
  assert.ok(off.aliases.includes("dnd"))
})

test("only available installed wallpaper and fresh audio targets become action records", () => {
  const rows = actionRecords({
    audio: {
      available: true,
      outputs: [
        { key: "7:speaker", label: "Studio Speakers", current: true },
        { key: "8:headset", label: "Headset", current: false }
      ]
    },
    wallpaper: {
      available: true,
      activeId: "night",
      scheduled: true,
      choices: [
        { id: "night", label: "Night", available: true },
        { id: "day", label: "Day", available: true },
        { id: "missing", label: "Missing", available: false }
      ]
    }
  })
  assert.deepEqual(
    rows.map((row) => row.key),
    [
      "action:audio:7:speaker",
      "action:audio:8:headset",
      "action:wallpaper:night",
      "action:wallpaper:day"
    ]
  )
  assert.match(rows[0].detail, /Current/)
  assert.match(rows[2].detail, /Current/)
  assert.match(rows[3].detail, /schedule/i)
  assert.deepEqual(rows[0].target, { actionId: "audio:7:speaker" })
  assert.deepEqual(
    actionRecords({
      audio: { available: false, outputs: [{ key: "7:speaker", label: "Speakers" }] }
    }),
    []
  )
})

test("missing and malformed capabilities do not create selectable defaults", () => {
  assert.deepEqual(actionRecords(null), [])
  assert.deepEqual(actionRecords({ dnd: { available: true, enabled: null } }), [])
  assert.deepEqual(
    actionRecords({ audio: { available: true, outputs: [{ key: "", label: "Unidentified" }] } }),
    []
  )
})

test("expanded system, audio mute/input, power, VPN, motion, glass and screensaver actions project cleanly", () => {
  const rows = actionRecords({
    audio: {
      available: true,
      muted: true,
      outputs: [],
      inputs: [{ key: "9:mic", label: "Studio Mic", current: true }]
    },
    nightlight: { available: true, enabled: true, caption: "4000 K" },
    stayawake: { available: true, enabled: false, appInhibited: true },
    power: {
      available: true,
      profiles: ["power-saver", "balanced", "performance"],
      active: "balanced"
    },
    vpn: {
      available: true,
      profiles: [
        { name: "work", connected: true },
        { name: "home", connected: false }
      ]
    },
    motion: { available: true, enabled: true },
    glass: { available: true, applied: true },
    screensaver: { available: true }
  })
  assert.deepEqual(
    rows.map((r) => r.key),
    [
      "action:audio-mute",
      "action:audio-input:9:mic",
      "action:nightlight",
      "action:stayawake",
      "action:power:power-saver",
      "action:power:balanced",
      "action:power:performance",
      "action:vpn:work",
      "action:vpn:home",
      "action:motion",
      "action:glass",
      "action:screensaver"
    ]
  )
  assert.equal(rows[0].label, "Unmute audio")
  assert.equal(rows[1].detail, "Current audio input")
  assert.equal(rows[2].label, "Disable Night Light")
  assert.equal(rows[2].detail, "4000 K")
  assert.equal(rows[3].label, "Enable Keep Awake")
  assert.match(rows[3].detail, /App inhibiting/)
  assert.equal(rows[4].label, "Use Power Saver power profile")
  assert.equal(rows[5].detail, "Current power profile")
  assert.equal(rows[7].label, "Disconnect work VPN")
  assert.equal(rows[8].label, "Connect home VPN")
  assert.equal(rows[9].label, "Disable desktop animations")
  assert.equal(rows[10].label, "Reapply Straylight glass")
  assert.equal(rows[11].label, "Start screensaver")
})

test("actionFamily maps every supported action id to its request family", () => {
  assert.equal(actionFamily("dnd"), "dnd")
  assert.equal(actionFamily("audio-mute"), "audio-mute")
  assert.equal(actionFamily("audio-input:9:mic"), "audio-input")
  assert.equal(actionFamily("audio:7:speaker"), "audio")
  assert.equal(actionFamily("wallpaper:night"), "wallpaper")
  assert.equal(actionFamily("nightlight"), "nightlight")
  assert.equal(actionFamily("stayawake"), "stayawake")
  assert.equal(actionFamily("power:balanced"), "power")
  assert.equal(actionFamily("vpn:work"), "vpn")
  assert.equal(actionFamily("motion"), "motion")
  assert.equal(actionFamily("glass"), "glass")
  assert.equal(actionFamily("screensaver"), "screensaver")
  assert.equal(actionFamily("unknown"), "")
})
