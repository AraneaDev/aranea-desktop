const assert = require("node:assert/strict")
const { test } = require("node:test")
const { loadPragma } = require("./lib/load-pragma.js")
const logic = loadPragma("plugins/araneadev.lock/LockLogic.js")
const plain = (value) => JSON.parse(JSON.stringify(value))

test("shortLayoutLabel normalizes parenthesized and named layouts", () => {
  assert.equal(logic.shortLayoutLabel("English (US)"), "US")
  assert.equal(logic.shortLayoutLabel("English (UK)"), "UK")
  assert.equal(logic.shortLayoutLabel("Dutch"), "NL")
  assert.equal(logic.shortLayoutLabel("German (no dead keys)"), "DE")
  assert.equal(logic.shortLayoutLabel("Czech"), "CZE")
  assert.equal(logic.shortLayoutLabel(""), "")
})

test("parseKeyboardState reads main keyboard capsLock and hides single layout", () => {
  const single = JSON.stringify({
    keyboards: [
      { name: "other", main: false, capsLock: true, layout: "us,de", active_keymap: "German" },
      { name: "main", main: true, capsLock: true, layout: "us", active_keymap: "English (US)" }
    ]
  })
  assert.deepEqual(plain(logic.parseKeyboardState(single)), {
    capsLock: true,
    layout: "",
    layoutCount: 1
  })

  const multi = JSON.stringify({
    keyboards: [
      { name: "main", main: true, capsLock: false, layout: "us,nl", active_keymap: "Dutch" }
    ]
  })
  assert.deepEqual(plain(logic.parseKeyboardState(multi)), {
    capsLock: false,
    layout: "NL",
    layoutCount: 2
  })

  for (const bad of ["", "bad", "{}", '{"keyboards":[]}', '{"keyboards":[null]}']) {
    assert.deepEqual(plain(logic.parseKeyboardState(bad)), {
      capsLock: false,
      layout: "",
      layoutCount: 0
    })
  }
})

test("selectMediaPlayer prefers playing track over paused and skips untitled", () => {
  const paused = { trackTitle: "Paused Track", isPlaying: false }
  const playing = { trackTitle: "Active Track", isPlaying: true }
  const blank = { trackTitle: "   ", isPlaying: true }
  assert.equal(logic.selectMediaPlayer([blank, paused, playing]), playing)
  assert.equal(logic.selectMediaPlayer([blank, paused]), paused)
  assert.equal(logic.selectMediaPlayer([blank]), null)
  assert.equal(logic.selectMediaPlayer(null), null)
})

test("nowPlayingState projects player fields and hides when empty", () => {
  assert.deepEqual(
    plain(
      logic.nowPlayingState({
        trackTitle: "Neuromancer",
        trackArtist: "Aranea",
        isPlaying: true,
        canGoPrevious: true,
        canGoNext: false
      })
    ),
    {
      visible: true,
      title: "Neuromancer",
      artist: "Aranea",
      playing: true,
      canPrevious: true,
      canNext: false
    }
  )
  assert.deepEqual(plain(logic.nowPlayingState(null)), {
    visible: false,
    title: "",
    artist: "",
    playing: false,
    canPrevious: false,
    canNext: false
  })
})

test("armPowerAction enforces two-step confirmation and resolves systemctl argv", () => {
  assert.deepEqual(plain(logic.armPowerAction("", "suspend")), { armed: "suspend", execute: "" })
  assert.deepEqual(plain(logic.armPowerAction("suspend", "suspend")), {
    armed: "",
    execute: "suspend"
  })
  assert.deepEqual(plain(logic.armPowerAction("suspend", "poweroff")), {
    armed: "poweroff",
    execute: ""
  })
  assert.deepEqual(plain(logic.armPowerAction("poweroff", "poweroff")), {
    armed: "",
    execute: "poweroff"
  })
  assert.deepEqual(plain(logic.armPowerAction("suspend", "reboot")), { armed: "", execute: "" })

  assert.equal(logic.powerActionLabel("suspend", ""), "SUSPEND")
  assert.equal(logic.powerActionLabel("suspend", "suspend"), "CONFIRM SUSPEND?")
  assert.equal(logic.powerActionLabel("poweroff", ""), "POWER OFF")
  assert.equal(logic.powerActionLabel("poweroff", "poweroff"), "CONFIRM POWER OFF?")
  assert.equal(logic.powerActionLabel("other", ""), "")

  assert.deepEqual(plain(logic.powerActionCommand("suspend")), ["systemctl", "suspend"])
  assert.deepEqual(plain(logic.powerActionCommand("poweroff")), ["systemctl", "poweroff"])
  assert.deepEqual(plain(logic.powerActionCommand("other")), [])
})
