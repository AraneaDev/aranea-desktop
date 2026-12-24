// The Shure MV7+ panel's rules, and the queue every monitor's bar shares.
const assert = require("node:assert/strict")
const { test } = require("node:test")

const mic = require("../../plugins/araneadev.mv7plus/MicLogic.js")
const { loadPragma } = require("./lib/load-pragma.js")

const plain = (/** @type {*} */ value) => JSON.parse(JSON.stringify(value))

test("the helper's answer becomes settings, skipping what it could not read", () => {
  const answer = mic.readAnswer(
    JSON.stringify({
      connected: true,
      state: { auto_level: 0, gain_db: 24.5, tone_pct: -30, hpf: null, extra: 1 }
    })
  )
  assert.deepEqual(answer, {
    connected: true,
    error: "",
    values: { auto: false, gain: 24.5, tone: -30 }
  })
  assert.deepEqual(mic.readAnswer('{"connected": true, "error": "permission"}'), {
    connected: true,
    error: "permission",
    values: null
  })
  for (const raw of ["", "not json", "3", undefined])
    assert.equal(mic.readAnswer(/** @type {*} */ (raw)), null)
})

test("every change is a command the helper knows", () => {
  /** @type {Array<[string, *, string]>} */
  const cases = [
    ["auto", true, "mode auto"],
    ["auto", false, "mode manual"],
    ["gain", 24.3, "gain 24.5"],
    ["gain", 99, "gain 36.0"],
    ["muted", true, "mute on"],
    ["hpf", 1, "hpf 75"],
    ["compressor", 2, "compressor medium"],
    ["tone", -34, "tone -- -30"],
    ["limiter", true, "limiter on"],
    ["denoiser", false, "denoiser off"],
    ["popper", true, "popper on"],
    ["reverb", true, "reverb on"],
    ["reverbType", 1, "reverb type hall"],
    ["reverbIntensity", 42, "reverb intensity 40"],
    ["reverbMonitor", false, "reverb monitor off"],
    ["voiceLevel", 60, "monitor mic 60"],
    ["computerLevel", 100, "monitor playback 100"],
    ["nothing", 1, ""]
  ]
  for (const [field, value, expected] of cases)
    assert.equal(mic.commandFor(field, value).join(" "), expected)
})

test("the thread says which filters work, and who sets them", () => {
  const values = Object.assign(mic.defaults(), {
    hpf: 1,
    limiter: true,
    compressor: 1,
    denoiser: true
  })
  const words = () => mic.FILTERS.map((filter) => mic.filterText(values, filter.field))
  assert.deepEqual(words(), ["75 Hz", "on", "off", "auto", "auto", "off"])
  assert.equal(mic.filterOn(values, "limiter"), false)
  assert.match(mic.filterAbout(values, "limiter"), /itself/)
  values.auto = false
  assert.deepEqual(words(), ["75 Hz", "on", "off", "on", "light", "off"])
  assert.equal(mic.filterOn(values, "limiter"), true)
  assert.match(mic.filterAbout(values, "limiter"), /distorting/)
  values.compressor = 9
  assert.equal(mic.filterText(values, "compressor"), "off")
  assert.equal(mic.filter("unknown").field, "hpf")
})

test("the rows follow the mode and an open reverb", () => {
  const values = mic.defaults()
  assert.deepEqual(mic.rows(values, "reverb"), [
    "muted",
    "auto",
    "tone",
    "filters",
    "voiceLevel",
    "computerLevel",
    "presets"
  ])
  values.auto = false
  values.reverb = true
  assert.ok(mic.rows(values, "hpf").includes("gain"))
  assert.ok(!mic.rows(values, "hpf").includes("reverbType"))
  assert.ok(mic.rows(values, "reverb").includes("reverbMonitor"))
})

test("left and right change one step and stop at the ends", () => {
  const values = mic.defaults()
  assert.deepEqual(mic.adjust(values, "gain", 1), { field: "gain", value: 28.5 })
  assert.deepEqual(mic.adjust(values, "tone", -1), { field: "tone", value: -10 })
  assert.equal(mic.adjust(values, "voiceLevel", 1), null)
  assert.deepEqual(mic.adjust(values, "auto", 1), { field: "auto", value: false })
  assert.equal(mic.adjust(values, "auto", -1), null)
  assert.deepEqual(mic.adjust(values, "muted", -1), { field: "muted", value: true })
  assert.deepEqual(mic.adjust(values, "reverbMonitor", 1), { field: "reverbMonitor", value: true })
  assert.equal(mic.adjust(values, "presets", 1), null)
})

test("Enter flips a switch and steps a choice, but not what the microphone sets", () => {
  const values = mic.defaults()
  assert.deepEqual(mic.press(values, "muted", "hpf"), { field: "muted", value: true })
  assert.deepEqual(mic.press(values, "filters", "denoiser"), { field: "denoiser", value: true })
  assert.equal(mic.press(values, "filters", "compressor"), null)
  values.auto = false
  values.compressor = 3
  assert.deepEqual(mic.press(values, "filters", "compressor"), { field: "compressor", value: 0 })
  assert.equal(mic.press(values, "gain", "hpf"), null)
  assert.equal(mic.press(values, "presets", "hpf"), null)
  assert.equal(mic.nextFilter("denoiser", 1), "popper")
  assert.equal(mic.nextFilter("reverb", 1), "reverb")
})

test("the wording is plain", () => {
  const values = mic.defaults()
  assert.equal(mic.caption(values), "Automatic level")
  values.auto = false
  assert.equal(mic.caption(values), "Manual · 28.0 dB")
  values.muted = true
  assert.equal(mic.caption(values), "Muted")
  assert.notEqual(mic.glyph(true), mic.glyph(false))
  assert.deepEqual([0, -30, 30].map(mic.toneText), ["Natural", "Dark -30%", "Bright +30%"])
  assert.match(mic.hint("filters", values, "hpf"), /enter next/)
  assert.match(mic.hint("filters", values, "popper"), /enter switch/)
  assert.doesNotMatch(mic.hint("filters", mic.defaults(), "limiter"), /enter/)
  assert.match(mic.hint("presets", values, "hpf"), /enter apply/)
  assert.match(mic.hint("muted", values, "hpf"), /enter switch/)
  assert.match(mic.hint("", values, "hpf"), /move/)
})

/** A fresh store with COUNT widgets that record what they were given. */
function store(count = 1) {
  const shared = loadPragma("plugins/araneadev.mv7plus/MicBridge.js")
  const widgets = Array.from({ length: count }, () => {
    const widget = {
      /** @type {*} */ seen: null,
      /** @type {string[]} */ ran: [],
      plug: false,
      plugged: () => widget.plug,
      show: (/** @type {*} */ state) => (widget.seen = plain(state)),
      run: (/** @type {string[]} */ args) => widget.ran.push(Array.from(args).join(" "))
    }
    shared.join(widget, mic.defaults())
    return widget
  })
  return { shared, widgets }
}

test("one command runs at a time and only the newest of each setting", () => {
  const { shared, widgets } = store(2)
  shared.change("gain", 10, ["gain", "10"])
  shared.change("gain", 11, ["gain", "11"])
  shared.change("gain", 12, ["gain", "12"])
  shared.change("tone", 20, ["tone", "20"])
  assert.deepEqual(widgets[0].ran, ["gain 10"])
  assert.equal(widgets[1].seen.values.gain, 12, "every bar shows the change at once")
  shared.finish({ connected: true, error: "", values: { gain: 10 } })
  assert.equal(widgets[0].seen.values.gain, 12, "an older answer does not undo a newer change")
  shared.finish({ connected: true, error: "", values: { gain: 12 } })
  shared.finish({ connected: true, error: "", values: { tone: 20 } })
  assert.deepEqual(widgets[0].ran, ["gain 10", "gain 12", "tone 20"])
  assert.deepEqual(widgets[1].ran, [])
})

test("a refused change is followed by a read of the truth", () => {
  const { shared, widgets } = store()
  shared.change("limiter", true, ["limiter", "on"])
  shared.finish(null)
  assert.match(widgets[0].seen.error, /did not answer/)
  shared.finish({ connected: true, error: "", values: { limiter: false } })
  assert.equal(shared.connected, true)
  assert.match(widgets[0].seen.error, /did not answer/, "the reason outlasts the read after it")
  shared.change("limiter", true, ["limiter", "on"])
  shared.finish({ connected: true, error: "busy", values: null })
  assert.equal(widgets[0].ran.at(-1), "status")
  shared.finish({ connected: true, error: "", values: { limiter: false } })
  assert.deepEqual([widgets[0].seen.values.limiter, widgets[0].seen.error], [false, "busy"])
  shared.change("limiter", true, ["limiter", "on"])
  shared.finish({ connected: true, error: "", values: { limiter: true } })
  assert.equal(widgets[0].seen.error, "", "the next change clears it")
  shared.send("status", ["status"])
  shared.finish({ connected: true, error: "busy", values: null })
  assert.equal(
    widgets[0].ran.filter((args) => args === "status").length,
    2,
    "a failed read is not repeated"
  )
})

test("another bar takes over a command, and unplugging drops the rest", () => {
  const { shared, widgets } = store(2)
  shared.change("hpf", 1, ["hpf", "75"])
  shared.leave(widgets[0])
  assert.deepEqual(widgets[1].ran, ["hpf 75"])
  assert.equal(shared.leads(widgets[1]), true)
  shared.send("preset", ["preset", "neutral"])
  assert.equal(shared.waiting("hpf"), true, "a queued preset outranks every older answer")
  shared.unplug()
  assert.equal(widgets[1].seen.connected, false)
  shared.finish({ connected: false, error: "", values: null })
  assert.deepEqual(widgets[1].ran, ["hpf 75"])
  shared.leave(widgets[1])
})

test("the next bar reads a microphone the first one had only just seen", () => {
  const { shared, widgets } = store(3)
  shared.leave(widgets[0])
  assert.deepEqual(widgets[1].ran, [], "nothing to read without a microphone")
  widgets[2].plug = true
  shared.leave(widgets[1])
  assert.deepEqual(widgets[2].ran, ["status"])
})

test("an answer that lands after unplugging does not bring the microphone back", () => {
  const { shared, widgets } = store()
  shared.send("status", ["status"])
  shared.unplug()
  shared.finish({ connected: true, error: "", values: { gain: 3 } })
  assert.equal(widgets[0].seen.connected, false)
  shared.send("status", ["status"])
  shared.unplug()
  shared.send("status", ["status"])
  shared.finish({ connected: true, error: "", values: { gain: 3 } })
  assert.equal(widgets[0].seen.connected, false)
  shared.finish({ connected: true, error: "", values: { gain: 4 } })
  assert.deepEqual(
    [widgets[0].seen.connected, widgets[0].seen.values.gain],
    [true, 4],
    "plugged in again"
  )
})
