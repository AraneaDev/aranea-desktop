// Pure rules for the Shure MV7+ panel: reading omarchy-audio-mv7plus, the
// commands it takes, the filters on the thread, and what each key changes.

/**
 * Every setting by its panel name.
 * @typedef {Record<string, *>} Values
 */

/**
 * One change to make: a setting and its new value.
 * @typedef {{field: string, value: *}} Change
 */

/**
 * The helper's JSON name of each setting, and whether it is an on/off one.
 * @type {Record<string, {json: string, flag: boolean}>}
 */
var FIELDS = {
  auto: { json: "auto_level", flag: true },
  gain: { json: "gain_db", flag: false },
  muted: { json: "mute", flag: true },
  hpf: { json: "hpf", flag: false },
  limiter: { json: "limiter", flag: true },
  compressor: { json: "compressor", flag: false },
  denoiser: { json: "denoiser", flag: true },
  popper: { json: "popper_stopper", flag: true },
  tone: { json: "tone_pct", flag: false },
  reverb: { json: "reverb_output", flag: true },
  reverbType: { json: "reverb_type", flag: false },
  reverbIntensity: { json: "reverb_intensity", flag: false },
  reverbMonitor: { json: "reverb_monitor", flag: true },
  voiceLevel: { json: "mic_level", flag: false },
  computerLevel: { json: "playback_level", flag: false }
}

/**
 * Lowest value, highest value and key step of each number.
 * @type {Record<string, number[]>}
 */
var RANGES = {
  gain: [0, 36, 0.5],
  tone: [-100, 100, 10],
  hpf: [0, 2, 1],
  compressor: [0, 3, 1],
  reverbType: [0, 2, 1],
  reverbIntensity: [0, 100, 5],
  voiceLevel: [0, 100, 5],
  computerLevel: [0, 100, 5]
}

/**
 * The filters, in the order they sit on the thread. Those marked manual are
 * the microphone's own business in automatic mode.
 * @type {Array<{field: string, short: string, title: string, about: string, manual?: boolean, options?: string[]}>}
 */
var FILTERS = [
  {
    field: "hpf",
    short: "Rumble",
    title: "Rumble cut",
    about: "Cuts low rumble from desks and fans.",
    options: ["Off", "75 Hz", "150 Hz"]
  },
  {
    field: "denoiser",
    short: "Noise",
    title: "Noise removal",
    about: "Takes out steady background and room noise."
  },
  { field: "popper", short: "Pops", title: "Pop filter", about: "Softens hard P and B sounds." },
  {
    field: "limiter",
    short: "Limit",
    title: "Peak limiter",
    about: "Stops loud moments from distorting.",
    manual: true
  },
  {
    field: "compressor",
    short: "Even out",
    title: "Compressor",
    about: "Evens out quiet and loud speech.",
    manual: true,
    options: ["Off", "Light", "Med", "Heavy"]
  },
  { field: "reverb", short: "Reverb", title: "Reverb", about: "Adds room sound to your voice." }
]

/** The reverb kinds, in the helper's order. */
var REVERBS = ["Plate", "Hall", "Studio"]

/** The two presets: the helper's name and the button's label. */
var PRESETS = [
  { name: "neutral", label: "Neutral" },
  { name: "factory", label: "Factory defaults" }
]

/**
 * What the panel shows until the microphone has answered.
 * @returns {Values} the factory settings
 */
function defaults() {
  return {
    auto: true,
    gain: 28,
    muted: false,
    hpf: 0,
    limiter: false,
    compressor: 0,
    denoiser: false,
    popper: false,
    tone: 0,
    reverb: false,
    reverbType: 0,
    reverbIntensity: 0,
    reverbMonitor: false,
    voiceLevel: 100,
    computerLevel: 100
  }
}

/**
 * Reads the helper's JSON answer.
 * @param {string} raw - its output
 * @returns {{connected: boolean, error: string, values: Values|null}|null} the answer, null when it is not one
 */
function readAnswer(raw) {
  var data
  try {
    data = JSON.parse(String(raw || ""))
  } catch (_) {
    return null
  }
  if (!data || typeof data !== "object") return null
  var values = null
  if (data.state && typeof data.state === "object") {
    values = /** @type {Values} */ ({})
    for (var field in FIELDS) {
      var value = data.state[FIELDS[field].json]
      if (value === null || value === undefined || !isFinite(Number(value))) continue
      values[field] = FIELDS[field].flag ? Number(value) !== 0 : Number(value)
    }
  }
  return {
    connected: !!data.connected,
    error: data.error ? String(data.error) : "",
    values: values
  }
}

/**
 * A number held to its setting's range and step.
 * @param {string} field - the setting
 * @param {number} value - the wanted value
 * @returns {number} the value the microphone takes
 */
function fit(field, value) {
  var range = RANGES[field]
  var step = range[2]
  return Math.max(range[0], Math.min(range[1], Math.round(value / step) * step))
}

/**
 * The helper arguments that make one change.
 * @param {string} field - the setting
 * @param {*} value - its new value
 * @returns {string[]} arguments, empty for an unknown setting
 */
function commandFor(field, value) {
  var onOff = value ? "on" : "off"
  switch (field) {
    case "auto":
      return ["mode", value ? "auto" : "manual"]
    case "gain":
      return ["gain", fit(field, value).toFixed(1)]
    case "muted":
      return ["mute", onOff]
    case "hpf":
      return ["hpf", ["off", "75", "150"][fit(field, value)]]
    case "compressor":
      return ["compressor", ["off", "light", "medium", "heavy"][fit(field, value)]]
    case "tone":
      // "--" keeps a negative tone from reading as an option.
      return ["tone", "--", String(fit(field, value))]
    case "limiter":
    case "denoiser":
    case "popper":
    case "reverb":
      return [field, onOff]
    case "reverbType":
      return ["reverb", "type", REVERBS[fit(field, value)].toLowerCase()]
    case "reverbIntensity":
      return ["reverb", "intensity", String(fit(field, value))]
    case "reverbMonitor":
      return ["reverb", "monitor", onOff]
    case "voiceLevel":
      return ["monitor", "mic", String(fit(field, value))]
    case "computerLevel":
      return ["monitor", "playback", String(fit(field, value))]
  }
  return []
}

/**
 * The filter for a setting, the first one when unknown.
 * @param {string} field - the setting
 * @returns {{field: string, short: string, title: string, about: string, manual?: boolean, options?: string[]}} the filter
 */
function filter(field) {
  for (var i = 0; i < FILTERS.length; i++) if (FILTERS[i].field === field) return FILTERS[i]
  return FILTERS[0]
}

/**
 * Whether the microphone sets this filter itself now.
 * @param {Values} values - the settings
 * @param {string} field - the filter's setting
 * @returns {boolean} true in automatic mode for the manual filters
 */
function automatic(values, field) {
  return !!values.auto && !!filter(field).manual
}

/**
 * The word under a filter on the thread.
 * @param {Values} values - the settings
 * @param {string} field - the filter's setting
 * @returns {string} "auto", "off", "on" or the chosen option
 */
function filterText(values, field) {
  if (automatic(values, field)) return "auto"
  var options = filter(field).options
  if (options) {
    var chosen = options[values[field]] || options[0]
    return /^\d/.test(chosen) ? chosen : chosen.toLowerCase()
  }
  return values[field] ? "on" : "off"
}

/**
 * Whether a filter is known to be working on the voice.
 * @param {Values} values - the settings
 * @param {string} field - the filter's setting
 * @returns {boolean} true when it is on and not left to the microphone
 */
function filterOn(values, field) {
  return !automatic(values, field) && !!values[field]
}

/**
 * The line under a filter's name.
 * @param {Values} values - the settings
 * @param {string} field - the filter's setting
 * @returns {string} what it does, or who is setting it
 */
function filterAbout(values, field) {
  return automatic(values, field)
    ? "The microphone sets this itself in Automatic."
    : filter(field).about
}

/**
 * The rows the up and down keys walk, top to bottom.
 * @param {Values} values - the settings
 * @param {string} selected - the filter now chosen on the thread
 * @returns {string[]} row names
 */
function rows(values, selected) {
  var list = ["muted", "auto"]
  if (!values.auto) list.push("gain")
  list.push("tone", "filters")
  if (selected === "reverb" && values.reverb)
    list.push("reverbType", "reverbIntensity", "reverbMonitor")
  return list.concat(["voiceLevel", "computerLevel", "presets"])
}

/**
 * What left or right changes on a row that holds one setting.
 * @param {Values} values - the settings
 * @param {string} row - the row
 * @param {number} direction - -1 or 1
 * @returns {Change|null} the change, null when there is none
 */
function adjust(values, row, direction) {
  /** @type {*} */
  var next
  if (row === "auto") next = direction < 0
  else if (row === "muted") next = direction < 0
  else if (row === "reverbMonitor") next = direction > 0
  else if (RANGES[row]) next = fit(row, values[row] + direction * RANGES[row][2])
  else return null
  return next === values[row] ? null : { field: row, value: next }
}

/**
 * What Enter changes on a row, or on the chosen filter: a switch flips, a
 * choice moves to its next option.
 * @param {Values} values - the settings
 * @param {string} row - the row
 * @param {string} selected - the filter now chosen on the thread
 * @returns {Change|null} the change, null when there is none
 */
function press(values, row, selected) {
  var field = row === "filters" ? selected : row
  if (row === "filters" && automatic(values, field)) return null
  if (!FIELDS[field]) return null
  if (FIELDS[field].flag) return { field: field, value: !values[field] }
  if (field === "hpf" || field === "compressor" || field === "reverbType") {
    return { field: field, value: (values[field] + 1) % (RANGES[field][1] + 1) }
  }
  return null
}

/**
 * The filter next to the chosen one on the thread.
 * @param {string} selected - the chosen filter
 * @param {number} direction - -1 or 1
 * @returns {string} the filter's setting, the same one at either end
 */
function nextFilter(selected, direction) {
  var at = FILTERS.indexOf(filter(selected))
  return FILTERS[Math.max(0, Math.min(FILTERS.length - 1, at + direction))].field
}

/**
 * A gain for reading.
 * @param {number} value - dB
 * @returns {string} e.g. "24.0 dB"
 */
function gainText(value) {
  return fit("gain", value).toFixed(1) + " dB"
}

/**
 * A tone for reading.
 * @param {number} value - -100 dark to 100 bright
 * @returns {string} e.g. "Bright +30%"
 */
function toneText(value) {
  var tone = fit("tone", value)
  return tone === 0 ? "Natural" : tone < 0 ? "Dark " + tone + "%" : "Bright +" + tone + "%"
}

/**
 * The line under the microphone's name.
 * @param {Values} values - the settings
 * @returns {string} how the level is set, or that it is muted
 */
function caption(values) {
  if (values.muted) return "Muted"
  return values.auto ? "Automatic level" : "Manual · " + gainText(values.gain)
}

/**
 * The microphone glyph.
 * @param {boolean} muted - whether it is muted
 * @returns {string} an icon-font character
 */
function glyph(muted) {
  return String.fromCodePoint(muted ? 0xf036d : 0xf036c)
}

/**
 * The key hint for the row the keyboard is on.
 * @param {string} row - the row, "" before the first key
 * @param {Values} values - the settings
 * @param {string} selected - the filter now chosen on the thread
 * @returns {string} the hint
 */
function hint(row, values, selected) {
  var end = "m mute · esc close"
  if (row === "filters") {
    var change = automatic(values, selected)
      ? ""
      : filter(selected).options
        ? "enter next · "
        : "enter switch · "
    return "←→ choose · " + change + end
  }
  if (row === "presets") return "←→ choose · enter apply · " + end
  if (row === "muted") return "enter switch · esc close"
  return "↑↓ move · ←→ adjust · " + end
}

if (typeof module !== "undefined") {
  module.exports = {
    FILTERS: FILTERS,
    PRESETS: PRESETS,
    REVERBS: REVERBS,
    defaults: defaults,
    readAnswer: readAnswer,
    fit: fit,
    commandFor: commandFor,
    filter: filter,
    automatic: automatic,
    filterText: filterText,
    filterOn: filterOn,
    filterAbout: filterAbout,
    rows: rows,
    adjust: adjust,
    press: press,
    nextFilter: nextFilter,
    gainText: gainText,
    toneText: toneText,
    caption: caption,
    glyph: glyph,
    hint: hint
  }
}
