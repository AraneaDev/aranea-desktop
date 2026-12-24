.pragma library

// The one microphone behind every bar: with several monitors each bar has its
// own widget, but they share these settings and one queue of commands, so
// they never disagree or talk to the microphone at the same time. The first
// widget runs the commands; another takes over when it goes.

/**
 * A widget sharing the microphone.
 * @typedef {{show: function(*): void, run: function(string[]): void, plugged: function(): boolean}} Widget
 */

/**
 * A command waiting its turn: the setting it writes, or "status" or "preset".
 * A stale one was running when the microphone was unplugged.
 * @typedef {{field: string, args: string[], stale?: boolean}} Command
 */

/** @type {Widget[]} */
var widgets = []
/** @type {Command[]} */
var queue = []
/** @type {Command|null} */
var running = null
var connected = false
var error = ""
// Why the last change was refused, shown until the next command from outside.
var refusal = ""
/** @type {Record<string, *>} */
var values = {}

/** Gives every widget the current settings. */
function broadcast() {
  widgets.forEach(function (widget) {
    widget.show(snapshot())
  })
}

/**
 * The shared state as a fresh object.
 * @returns {{connected: boolean, error: string, values: Record<string, *>}} the state
 */
function snapshot() {
  return { connected: connected, error: error, values: Object.assign({}, values) }
}

/**
 * Adds a widget.
 * @param {Widget} widget - the widget
 * @param {Record<string, *>} defaults - settings to show until the microphone answers
 */
function join(widget, defaults) {
  if (widgets.length === 0 && !connected) values = Object.assign({}, defaults)
  if (widgets.indexOf(widget) < 0) widgets.push(widget)
  widget.show(snapshot())
}

/**
 * Removes a widget. When it was running a command, the next one repeats it.
 * @param {Widget} widget - the widget
 */
function leave(widget) {
  var led = widgets[0] === widget
  widgets = widgets.filter(function (other) {
    return other !== widget
  })
  if (!led || widgets.length === 0) return
  if (!running) {
    // It may have been about to read a microphone that was just plugged in.
    if (!connected && widgets[0].plugged()) send("status", ["status"])
    return
  }
  if (!waiting(running.field)) queue.unshift(running)
  running = null
  next()
}

/**
 * Whether this widget is the one that runs commands.
 * @param {Widget} widget - the widget
 * @returns {boolean} true for the first
 */
function leads(widget) {
  return widgets[0] === widget
}

/**
 * Whether a newer command for this setting is queued.
 * @param {string} field - the setting
 * @returns {boolean} true when its answer is still to come
 */
function waiting(field) {
  return queue.some(function (command) {
    return command.field === field || command.field === "preset"
  })
}

/**
 * Queues a command, replacing an older one for the same setting.
 * @param {string} field - the setting, or "status" or "preset"
 * @param {string[]} args - the helper's arguments
 */
function send(field, args) {
  refusal = ""
  queue = queue.filter(function (command) {
    return command.field !== field
  })
  queue.push({ field: field, args: args })
  next()
}

/**
 * Shows a change at once and sends it.
 * @param {string} field - the setting
 * @param {*} value - its new value
 * @param {string[]} args - the helper's arguments
 */
function change(field, value, args) {
  values[field] = value
  broadcast()
  send(field, args)
}

/** Runs the next command when none is running. */
function next() {
  if (running || widgets.length === 0) return
  var command = queue.shift()
  if (!command) return
  running = command
  widgets[0].run(command.args)
}

/**
 * Takes the answer to the running command. A change the microphone did not
 * confirm is followed by a full read, so the panel never keeps a setting the
 * microphone does not have; the reason stays on show through that read.
 * @param {{connected: boolean, error: string, values: Record<string, *>|null}|null} answer - the answer, null for none
 */
function finish(answer) {
  var done = running
  running = null
  if (done && done.stale) {
    next()
    return
  }
  if (!answer) answer = { connected: connected, error: "The microphone did not answer.", values: null }
  connected = answer.connected
  if (done && done.field !== "status" && answer.error) refusal = answer.error
  error = answer.error || refusal
  if (!connected) queue = []
  else if (answer.values) {
    for (var field in answer.values) if (!waiting(field)) values[field] = answer.values[field]
  } else if (done && done.field !== "status" && !waiting("status")) queue.push({ field: "status", args: ["status"] })
  broadcast()
  next()
}

/** Forgets the microphone after it was unplugged, and the answer still to come. */
function unplug() {
  if (running) running.stale = true
  connected = false
  error = ""
  refusal = ""
  queue = []
  broadcast()
}
