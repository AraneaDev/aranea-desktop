// Pure rules for the Aranea Displays dropdown (Panel.qml): parsing
// `omarchy-toggle-nightlight --status` and its on/off caption, finding and
// parsing the keyboard backlight device from `/sys/class/leds` and
// `brightnessctl -d <device> -m`, the command a keyboard-light change runs,
// which sections the dropdown shows and the keyboard order through them,
// the header caption (`Model.cleanScale`'s companion), the pending/queue
// helpers (araneadev.power's `PowerLogic` pattern), the last-display guard
// (never switch off the last display confirmed on), the focus-checked
// scale command, the display lock (no switch behind a stale read), the
// display switch command and its settling, what
// runs when the scale/display command exits, the
// night light toggle's prediction, the SCALE caption and the keyboard
// hint. No QML, no I/O; tests/js/displays-logic.test.js runs this under
// Node.

/**
 * The night light's parsed status, from `omarchy-toggle-nightlight
 * --status`'s JSON (`{enabled, temperature}`).
 * @typedef {{available: boolean, enabled: boolean, temperature: number|null}} NightlightState
 */

/**
 * The keyboard backlight's parsed state, from `brightnessctl -d <device>
 * -m`'s one-line reply (`name,class,current,percent,max`).
 * @typedef {{device: string, current: number, max: number}} KbdLight
 */

/**
 * A display's identity and mode, as `omarchy-monitor-state`'s displays JSON
 * carries it (only the fields `headerCaption` needs).
 * @typedef {{name?: string, width?: number, height?: number}} Display
 */

/**
 * Parses `omarchy-toggle-nightlight --status`'s JSON reply, e.g.
 * `{"enabled":false,"temperature":null}`. `temperature` is `null` while
 * hyprsunset isn't running. Invalid input (bad JSON, not an object, or no
 * boolean `enabled`) gives `available: false` rather than throwing.
 * @param {string|undefined} json - the command's stdout
 * @returns {NightlightState} the parsed status
 */
function parseNightlight(json) {
  var parsed
  try {
    parsed = JSON.parse(String(json))
  } catch (e) {
    return { available: false, enabled: false, temperature: null }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed))
    return { available: false, enabled: false, temperature: null }
  if (typeof parsed.enabled !== "boolean")
    return { available: false, enabled: false, temperature: null }
  var temperature =
    typeof parsed.temperature === "number" && isFinite(parsed.temperature)
      ? parsed.temperature
      : null
  return { available: true, enabled: parsed.enabled, temperature: temperature }
}

/**
 * The night light row's caption: the temperature while it is on, else "Off"
 * (also "Off" while unavailable, or on with no temperature yet).
 * @param {{enabled?: boolean, temperature?: number|null}|null|undefined} state - from `parseNightlight`
 * @returns {string} "<temperature> K" or "Off"
 */
function nightlightCaption(state) {
  var s = state || {}
  if (s.enabled && typeof s.temperature === "number" && isFinite(s.temperature))
    return s.temperature + " K"
  return "Off"
}

/**
 * Parses `omarchy-shell idle status`'s JSON reply (`{stayAwake, appInhibited}`).
 * Invalid input gives `available: false` rather than throwing.
 * @param {string|undefined} json - the command's stdout
 * @returns {{available: boolean, enabled: boolean, appInhibited: boolean}} parsed status
 */
function parseStayAwake(json) {
  var parsed
  try {
    parsed = JSON.parse(String(json))
  } catch (e) {
    return { available: false, enabled: false, appInhibited: false }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed))
    return { available: false, enabled: false, appInhibited: false }
  if (typeof parsed.stayAwake !== "boolean")
    return { available: false, enabled: false, appInhibited: false }
  return {
    available: true,
    enabled: parsed.stayAwake,
    appInhibited: parsed.appInhibited === true
  }
}

/**
 * The keep-awake row's caption: "On" while manually enabled, "App active"
 * when only an application holds an inhibit, else "Off".
 * @param {{enabled?: boolean, appInhibited?: boolean}|null|undefined} state - from `parseStayAwake`
 * @returns {string} row caption
 */
function stayAwakeCaption(state) {
  var s = state || {}
  if (s.enabled) return "On"
  if (s.appInhibited) return "App active"
  return "Off"
}

/**
 * The `omarchy-shell idle` command to set keep-awake: disabling idle turns
 * keep-awake on, enabling idle turns keep-awake off.
 * @param {boolean} enable - whether keep-awake should be enabled
 * @returns {string[]} argv to run
 */
function stayAwakeCommand(enable) {
  return ["omarchy-shell", "idle", enable ? "disable" : "enable"]
}

/**
 * The first `*kbd_backlight*` entry in a newline list of `/sys/class/leds`
 * names (as `ls /sys/class/leds` prints them, one per line).
 * @param {string|undefined} lsOutput - `ls /sys/class/leds`'s stdout
 * @returns {string} the device name, or "" when there is none
 */
function kbdDevice(lsOutput) {
  var lines = String(lsOutput || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var name = lines[i].trim()
    if (name !== "" && name.indexOf("kbd_backlight") !== -1) return name
  }
  return ""
}

/**
 * Parses `brightnessctl -d <device> -m`'s one-line reply:
 * `name,class,current,percent,max`, e.g.
 * `platform::kbd_backlight,leds,1,100%,1`. Invalid input (too few fields, no
 * device name, or a non-finite current/max) gives `max: 0` rather than
 * throwing.
 * @param {string|undefined} text - the command's stdout
 * @returns {KbdLight} the parsed state
 */
function parseKbdLight(text) {
  var parts = String(text || "")
    .trim()
    .split(",")
  var device = parts[0] || ""
  var current = Number(parts[2])
  var max = Number(parts[4])
  if (parts.length < 5 || !device || !isFinite(current) || !isFinite(max))
    return { device: "", current: 0, max: 0 }
  return { device: device, current: current, max: max }
}

/**
 * The command a keyboard-light change runs: the stock off-switch script
 * when the device is a plain on/off switch (`max === 1`) being turned off,
 * else `brightnessctl` set to the value, clamped to `[0, max]`.
 * @param {string} device - the backlight device name
 * @param {number} value - the requested level
 * @param {number} max - the device's maximum level, from `parseKbdLight`
 * @returns {string[]} the argv to run
 */
function kbdCommand(device, value, max) {
  var dev = String(device || "")
  var m = Number(max)
  if (!isFinite(m) || m < 0) m = 0
  var v = Number(value)
  if (!isFinite(v)) v = 0
  v = Math.round(v)
  if (v < 0) v = 0
  if (v > m) v = m
  if (m === 1 && v === 0) return ["omarchy-brightness-keyboard", "off"]
  return ["brightnessctl", "-sd", dev, "set", String(v)]
}

/**
 * Which control the keyboard-light row shows: a switch for a plain on/off
 * device (`max === 1`), a slider for a stepped one (`max > 1`), or none
 * with no device (`max <= 0`).
 * @param {number} max - the device's maximum level, from `parseKbdLight`
 * @returns {"switch"|"slider"|"none"} the control kind
 */
function kbdMode(max) {
  var m = Number(max)
  if (!isFinite(m) || m <= 0) return "none"
  if (m === 1) return "switch"
  return "slider"
}

/**
 * The dropdown's visible sections, in keyboard order: brightness, night
 * light, keep awake, keyboard light, text size, scale, then monitors.
 * Brightness, night light, keep awake and keyboard light are included only
 * when available; text size and scale are always shown; monitors only when
 * there is more than one display (stock's rule).
 * @param {{brightness?: boolean, nightlight?: boolean, stayAwake?: boolean, kbd?: boolean, displayCount?: number}|null|undefined} s
 * @returns {string[]} the section keys, in order
 */
function sectionsFor(s) {
  var opts = s || {}
  var sections = []
  if (opts.brightness) sections.push("brightness")
  if (opts.nightlight) sections.push("nightlight")
  if (opts.stayAwake) sections.push("stayawake")
  if (opts.kbd) sections.push("kbdlight")
  sections.push("textsize")
  sections.push("scale")
  if (Number(opts.displayCount) > 1) sections.push("monitors")
  return sections
}

/**
 * Moves the section cursor by `dy` steps through `sections`, clamped to the
 * ends with no wrap. A `current` not in the list starts from its front.
 * @param {string[]|null|undefined} sections - from `sectionsFor`, in order
 * @param {string|null|undefined} current - the cursor's section
 * @param {number} dy - the step, usually -1 or 1
 * @returns {string} the section the cursor lands on, "" with no sections
 */
function moveSection(sections, current, dy) {
  var list = Array.isArray(sections) ? sections : []
  if (list.length === 0) return ""
  var idx = list.indexOf(current)
  if (idx === -1) idx = 0
  var step = Math.trunc(Number(dy))
  if (!isFinite(step)) step = 0
  var next = idx + step
  if (next < 0) next = 0
  if (next > list.length - 1) next = list.length - 1
  return list[next]
}

/**
 * Trims a decimal scale string's trailing zeros (and a bare trailing
 * point), so `cleanScale`-shaped values like "2.00" or "2.670" render as
 * "2" or "2.67".
 * @param {string} scale - the cleaned scale string
 * @returns {string} the trimmed string
 */
function trimScale(scale) {
  var s = String(scale)
  if (s.indexOf(".") === -1) return s
  return s.replace(/0+$/, "").replace(/\.$/, "")
}

/**
 * The header caption: the display's name, its resolution (as
 * `<width>×<height>`) and its effective scale (as `<scale>×`,
 * trailing zeros trimmed), joined with " · ". A missing part (no name,
 * no finite width/height, or no scale) is left out rather than shown blank.
 * @param {Display|null|undefined} display - the focused display
 * @param {string|null|undefined} scale - the already-`Model.cleanScale`d scale string
 * @returns {string} the caption, e.g. "eDP-1 · 3840×2160 · 2.67×"
 */
function headerCaption(display, scale) {
  var d = display || {}
  var parts = []
  if (d.name) parts.push(String(d.name))
  var width = Number(d.width)
  var height = Number(d.height)
  if (isFinite(width) && isFinite(height)) parts.push(width + "×" + height)
  var trimmed = scale ? trimScale(scale) : ""
  if (trimmed) parts.push(trimmed + "×")
  return parts.join(" · ")
}

/**
 * Whether a freshly read actual value confirms a pending request: once it
 * matches, the request is settled and dropped (and its busy pulse with
 * it); a request a refresh hasn't caught up to yet, or none at all, is
 * unchanged. Mirrors `araneadev.power`'s `PowerLogic.settlePending`.
 * @param {string|null|undefined} pending - requested but unconfirmed, "" for none
 * @param {string|null|undefined} actual - the freshly read value
 * @returns {string} the pending value to keep, "" once it is confirmed
 */
function settlePending(pending, actual) {
  var p = pending || ""
  if (p !== "" && p === actual) return ""
  return p
}

/**
 * The last-wins run-queue helper, mirroring `araneadev.power`'s
 * `actionProc.onExited` pattern: while a command is running, a newly
 * queued request is only held (not run); once nothing is running, the
 * queued request (if any) is what runs next and the queue is drained. Call
 * it both when a new request arrives (with the request as `queued`, and
 * `running` set from the action process) and when the process exits (with
 * `running: false` and the queue so far), so one pure rule covers both
 * call sites.
 * @param {{running?: boolean, queued?: string}|null|undefined} state
 * @returns {{run: string, queue: string}} what to run now ("" for nothing) and what stays queued
 */
function takeQueued(state) {
  var s = state || {}
  var queued = s.queued || ""
  if (s.running) return { run: "", queue: queued }
  return { run: queued, queue: "" }
}

/**
 * Whether display `name` is confirmed on: read enabled, with no pending
 * entry at all (any request in flight or unconfirmed makes it uncertain).
 * @param {string} name - the monitor name
 * @param {{[name: string]: boolean}} enabledMap - which displays read enabled
 * @param {{[name: string]: boolean}} pendingMap - requests not yet confirmed
 * @returns {boolean} true when it is confirmed on
 */
function confirmedOn(name, enabledMap, pendingMap) {
  return enabledMap[name] === true && !Object.prototype.hasOwnProperty.call(pendingMap, name)
}

/**
 * Whether display `name` may be switched off: only while ANOTHER display is
 * confirmed on (`confirmedOn`), so a failed or slow enable elsewhere can never
 * leave zero enabled displays. When in doubt (no name, no maps) it refuses.
 * @param {string|null|undefined} name - the display to switch off
 * @param {{[name: string]: boolean}|null|undefined} enabledMap - which displays read enabled
 * @param {{[name: string]: boolean}|null|undefined} pendingMap - requests not yet confirmed
 * @returns {boolean} true when the disable may run
 */
function mayDisable(name, enabledMap, pendingMap) {
  if (!name) return false
  var enabled = enabledMap || {}
  var pending = pendingMap || {}
  var names = Object.keys(enabled)
  for (var i = 0; i < names.length; i++) {
    if (names[i] !== name && confirmedOn(names[i], enabled, pending)) return true
  }
  return false
}

/**
 * The display whose switch is locked on: the only one confirmed on
 * (`confirmedOn`), or "" when there are none or several. The same rule as
 * `mayDisable`, so the view never offers a disable the panel would refuse.
 * @param {{[name: string]: boolean}|null|undefined} enabledMap - which displays read enabled
 * @param {{[name: string]: boolean}|null|undefined} pendingMap - requests not yet confirmed
 * @returns {string} the monitor name, or ""
 */
function lastEnabledName(enabledMap, pendingMap) {
  var enabled = enabledMap || {}
  var pending = pendingMap || {}
  var on = Object.keys(enabled).filter(function (n) {
    return confirmedOn(n, enabled, pending)
  })
  return on.length === 1 ? on[0] : ""
}

/**
 * The argv that sets `scale` on display `name`, and only if `name` is still
 * the focused display when it runs (`omarchy-hyprland-monitor-scaling` acts
 * on whichever display is focused). The name and the scale are passed as
 * positional arguments, never spliced into the script; a focus mismatch
 * exits non-zero.
 * @param {string|null|undefined} name - the display the scale was chosen on
 * @param {string|null|undefined} scale - the scale preset
 * @returns {string[]|null} the argv, or null with no display or no scale
 */
function scaleCommand(name, scale) {
  if (!name || !scale) return null
  return [
    "bash",
    "-c",
    '[ "$(hyprctl monitors -j | jq -r ".[]|select(.focused).name")" = "$1" ] && exec omarchy-hyprland-monitor-scaling "$2"',
    "_",
    String(name),
    String(scale)
  ]
}

/**
 * Whether every display switch and row is refused: while a command runs
 * (`actionProc`), and after a display command exits until a state read that
 * STARTED after that exit has landed (`landedSerial` is the exit count the
 * landed read started at; `exitSerial` the exit count of the last display
 * command, 0 before any). With `openMark` (the read count when the dropdown
 * opened) it also stays locked until a read started since the open lands
 * (`landedRead`, the count the last landed read started as). Display
 * switches are never queued, so no request can act on a stale read; an
 * unknown landed read counts as stale.
 * @param {{running?: boolean, exitSerial?: number, landedSerial?: number, openMark?: number, landedRead?: number}|null|undefined} state
 * @returns {boolean} true while the display switches are locked
 */
function displaysLocked(state) {
  var s = state || {}
  if (s.running) return true
  var exit = Number(s.exitSerial) || 0
  if (exit > 0 && !(Number(s.landedSerial) >= exit)) return true
  if (s.openMark !== undefined && !(Number(s.landedRead) > Number(s.openMark))) return true
  return false
}

/**
 * Whether a display switch request may run now: never while
 * `displaysLocked`; an enable otherwise, a disable only through `mayDisable`.
 * @param {{name?: string, enable?: boolean, locked?: boolean, enabledMap?: {[name: string]: boolean}, pendingMap?: {[name: string]: boolean}}|null|undefined} state
 * @returns {boolean} true when the request may run
 */
function mayToggleDisplay(state) {
  var s = state || {}
  if (!s.name || s.locked !== false) return false
  return s.enable === true || mayDisable(s.name, s.enabledMap, s.pendingMap)
}

/**
 * The argv that switches display `name` on or off through `hyprctl eval`
 * (`hyprctl keyword` is rejected under Hyprland's Lua config), Omarchy's own
 * `hl.monitor` pattern; an enable only clears disabled, retaining the saved mode,
 * position and scale. The name lands inside a Lua string, so anything
 * but `[A-Za-z0-9._-]` is refused.
 * @param {string|null|undefined} name - the monitor name
 * @param {boolean} enable - true to switch it on, false to switch it off
 * @returns {string[]|null} the argv, or null for a refused name
 */
function displayCommand(name, enable) {
  var n = typeof name === "string" ? name : ""
  if (!/^[A-Za-z0-9._-]+$/.test(n)) return null
  var lua = enable
    ? 'hl.monitor({ output = "' + n + '", disabled = false })'
    : 'hl.monitor({ output = "' + n + '", disabled = true })'
  return ["hyprctl", "eval", lua]
}

/**
 * Settles the display requests against a state read. A request the read
 * shows is dropped. One whose command has exited (`exits[name]`, the exit
 * count then) and that a fresh read (started at or after that exit) doesn't
 * show yet is kept, counting fresh reads, and dropped on the third (Hyprland
 * can apply the rule a frame later). Bookkeeping for names no longer
 * pending goes with them.
 * @param {{pending?: {[name: string]: boolean}, exits?: {[name: string]: number}, reads?: {[name: string]: number}, enabledMap?: {[name: string]: boolean}, readSerial?: number}|null|undefined} state
 * @returns {{pending: {[name: string]: boolean}, exits: {[name: string]: number}, reads: {[name: string]: number}}} the state to keep
 */
function settleDisplayPending(state) {
  var s = state || {}
  var pending = s.pending || {}
  var exits = s.exits || {}
  var reads = s.reads || {}
  var enabledMap = s.enabledMap || {}
  /** @type {{pending: {[name: string]: boolean}, exits: {[name: string]: number}, reads: {[name: string]: number}}} */
  var out = { pending: {}, exits: {}, reads: {} }
  var names = Object.keys(pending)
  for (var i = 0; i < names.length; i++) {
    var name = names[i]
    if (enabledMap[name] === pending[name]) continue
    var exit = exits[name]
    var count = reads[name] || 0
    if (typeof exit === "number" && Number(s.readSerial) >= exit) count++
    if (count >= 3) continue
    out.pending[name] = pending[name]
    if (typeof exit === "number") out.exits[name] = exit
    if (count > 0) out.reads[name] = count
  }
  return out
}

/**
 * The settle bookkeeping once a new command starts for display `name`: its
 * read count and its previous exit are cleared, so the new request gets its
 * own full window (`settleDisplayPending` counts only reads after its own
 * exit, up to 3). Other displays are kept.
 * @param {{exits?: {[name: string]: number}, reads?: {[name: string]: number}}|null|undefined} state
 * @param {string} name - the display the new command is for
 * @returns {{exits: {[name: string]: number}, reads: {[name: string]: number}}} the bookkeeping to keep
 */
function startDisplayRequest(state, name) {
  var s = state || {}
  var exits = Object.assign({}, s.exits || {})
  var reads = Object.assign({}, s.reads || {})
  delete exits[name]
  delete reads[name]
  return { exits: exits, reads: reads }
}

/**
 * What the scale/display command (`actionProc`) does next once it exits, and
 * the pending and queued state that leaves. A failed request drops its own
 * pending state (a display entry only while it still holds that request's
 * state); a scale queued behind a display command is dropped (the displays,
 * and so the focus, may have moved under it), as is one with no display
 * recorded; else a queued scale runs on the display it was chosen on.
 * Display switches are never queued (`displaysLocked`).
 * @param {{done?: {kind: string, key: string, enable?: boolean}|null, exitCode?: number, queuedScale?: string, queuedScaleMonitor?: string, pendingScale?: string, pendingDisplays?: {[name: string]: boolean}}|null|undefined} state
 * @returns {{run: ({kind: string, key: string, monitor: string}|null), queuedScale: string, queuedScaleMonitor: string, pendingScale: string, pendingDisplays: {[name: string]: boolean}}} what to run (null for nothing) and the state to keep
 */
function nextAction(state) {
  var s = state || {}
  var done = s.done || null
  var pendingScale = s.pendingScale || ""
  var pendingDisplays = Object.assign({}, s.pendingDisplays || {})
  var queuedScale = s.queuedScale || ""
  var queuedScaleMonitor = s.queuedScaleMonitor || ""
  var run = null
  if (done && s.exitCode !== 0) {
    if (done.kind === "scale" && pendingScale === done.key) pendingScale = ""
    else if (done.kind === "display" && pendingDisplays[done.key] === done.enable)
      delete pendingDisplays[done.key]
  }
  if (queuedScale !== "" && ((done && done.kind === "display") || queuedScaleMonitor === "")) {
    if (pendingScale === queuedScale) pendingScale = ""
  } else if (queuedScale !== "") {
    run = { kind: "scale", key: queuedScale, monitor: queuedScaleMonitor }
  }
  return {
    run: run,
    queuedScale: "",
    queuedScaleMonitor: "",
    pendingScale: pendingScale,
    pendingDisplays: pendingDisplays
  }
}

/**
 * The night light state `omarchy-toggle-nightlight` will leave, for the
 * instant prediction: on (4000 K) only from no temperature or exactly
 * 6500 K; from any other temperature it sets 6500 K, so an odd one such as
 * 6200 K (which `--status` already reads as off) is treated as off.
 * @param {{temperature?: number|null}|null|undefined} state - from `parseNightlight`
 * @returns {boolean} true when the toggle will turn the light on
 */
function nightToggleTarget(state) {
  var t = (state || {}).temperature
  return typeof t !== "number" || t === 6500
}

/**
 * The SCALE caption's trailing text: "<scale>× · custom" while the focused
 * display's scale matches no preset (and none is pending), else "".
 * @param {string|null|undefined} selectedKey - the preset the scale matches, "" for none
 * @param {string|null|undefined} pendingKey - a scale asked for, "" for none
 * @param {string|null|undefined} scale - the already-`Model.cleanScale`d scale string
 * @returns {string} e.g. "2.67× · custom", or ""
 */
function scaleCaption(selectedKey, pendingKey, scale) {
  if (selectedKey || pendingKey || !scale) return ""
  return trimScale(scale) + "× · custom"
}

/**
 * The key-hint line for the cursor's section; the keyboard light toggles
 * with enter in switch mode and adjusts with the arrows as a slider.
 * @param {string|undefined} section - the cursor's section
 * @param {string} [kbdMode] - the keyboard light's control (`kbdMode`)
 * @returns {string} the hint
 */
function keyHint(section, kbdMode) {
  if (
    section === "nightlight" ||
    section === "stayawake" ||
    section === "monitors" ||
    (section === "kbdlight" && kbdMode === "switch")
  )
    return "↑↓ move · enter toggle"
  if (section === "scale") return "↑↓ move · ←→ pick · enter set"
  if (section === "brightness" || section === "kbdlight" || section === "textsize")
    return "↑↓ move · ←→ adjust"
  return "esc close"
}

if (typeof module !== "undefined")
  module.exports = {
    parseNightlight: parseNightlight,
    nightlightCaption: nightlightCaption,
    parseStayAwake: parseStayAwake,
    stayAwakeCaption: stayAwakeCaption,
    stayAwakeCommand: stayAwakeCommand,
    kbdDevice: kbdDevice,
    parseKbdLight: parseKbdLight,
    kbdCommand: kbdCommand,
    kbdMode: kbdMode,
    sectionsFor: sectionsFor,
    moveSection: moveSection,
    headerCaption: headerCaption,
    settlePending: settlePending,
    takeQueued: takeQueued,
    mayDisable: mayDisable,
    lastEnabledName: lastEnabledName,
    scaleCommand: scaleCommand,
    nextAction: nextAction,
    displaysLocked: displaysLocked,
    mayToggleDisplay: mayToggleDisplay,
    displayCommand: displayCommand,
    settleDisplayPending: settleDisplayPending,
    startDisplayRequest: startDisplayRequest,
    nightToggleTarget: nightToggleTarget,
    scaleCaption: scaleCaption,
    keyHint: keyHint
  }
