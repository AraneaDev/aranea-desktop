// Authoritative owner snapshots projected into typed desktop action records.

/**
 * Creates a normalized action identity without deriving instructions from labels.
 * @param {string} id - opaque action identity
 * @param {string} label - primary action label
 * @param {string} detail - current observed context
 * @param {Array<string>} aliases - stable search terms
 * @returns {object} typed search record
 */
function actionRecord(id, label, detail, aliases) {
  return {
    key: "action:" + id,
    type: "action",
    label: label,
    detail: detail,
    aliases: aliases,
    target: { actionId: id },
    available: true
  }
}

/**
 * Formats a power-profile identifier such as "power-saver" into a readable label.
 * @param {string} profile - raw profile id
 * @returns {string} title-cased label
 */
function profileLabel(profile) {
  return String(profile || "")
    .split("-")
    .filter(function (part) {
      return part.length > 0
    })
    .map(function (part) {
      return part.charAt(0).toUpperCase() + part.slice(1)
    })
    .join(" ")
}

/**
 * Maps an opaque actionId to its independent request family, or "" when unknown.
 * @param {string} id - target.actionId
 * @returns {string} family name
 */
function actionFamily(id) {
  var value = String(id || "")
  if (value === "dnd") return "dnd"
  if (value === "audio-mute") return "audio-mute"
  if (value.indexOf("audio-input:") === 0) return "audio-input"
  if (value.indexOf("audio:") === 0) return "audio"
  if (value.indexOf("wallpaper:") === 0) return "wallpaper"
  if (value === "nightlight") return "nightlight"
  if (value === "stayawake") return "stayawake"
  if (value.indexOf("power:") === 0) return "power"
  if (value.indexOf("vpn:") === 0) return "vpn"
  if (value === "motion") return "motion"
  if (value === "glass") return "glass"
  if (value === "screensaver") return "screensaver"
  return ""
}

/**
 * Projects only capabilities and targets that their current owners can identify.
 * @param {*} snapshot - current owner snapshots
 * @returns {Array<*>} selectable action records
 */
function actionRecords(snapshot) {
  var data = snapshot || {}
  var rows = []
  var dnd = data.dnd
  if (dnd && dnd.available === true && typeof dnd.enabled === "boolean") {
    rows.push(
      actionRecord(
        "dnd",
        (dnd.enabled ? "Disable" : "Enable") + " Do not disturb",
        (dnd.enabled ? "On" : "Off") + (dnd.quietHours ? " · Quiet hours active" : ""),
        ["dnd", "notifications", "do not disturb"]
      )
    )
  }
  var audio = data.audio
  if (audio && audio.available === true && typeof audio.muted === "boolean") {
    rows.push(
      actionRecord(
        "audio-mute",
        audio.muted ? "Unmute audio" : "Mute audio",
        audio.muted ? "Muted" : "Audible",
        ["audio", "mute", "unmute", "sound", "volume"]
      )
    )
  }
  /** @type {Array<*>} */
  var outputs =
    audio && audio.available === true && Array.isArray(audio.outputs) ? audio.outputs : []
  outputs.forEach(function (output) {
    if (
      !output ||
      typeof output.key !== "string" ||
      !output.key.trim() ||
      typeof output.label !== "string" ||
      !output.label.trim()
    )
      return
    rows.push(
      actionRecord(
        "audio:" + output.key,
        "Use " + output.label,
        output.current ? "Current audio output" : "Set audio output",
        ["audio", "output", output.label]
      )
    )
  })
  /** @type {Array<*>} */
  var inputs = audio && audio.available === true && Array.isArray(audio.inputs) ? audio.inputs : []
  inputs.forEach(function (input) {
    if (
      !input ||
      typeof input.key !== "string" ||
      !input.key.trim() ||
      typeof input.label !== "string" ||
      !input.label.trim()
    )
      return
    rows.push(
      actionRecord(
        "audio-input:" + input.key,
        "Use " + input.label + " microphone",
        input.current ? "Current audio input" : "Set audio input",
        ["audio", "input", "mic", "microphone", input.label]
      )
    )
  })
  var wallpaper = data.wallpaper
  /** @type {Array<*>} */
  var choices =
    wallpaper && wallpaper.available === true && Array.isArray(wallpaper.choices)
      ? wallpaper.choices
      : []
  choices.forEach(function (choice) {
    if (
      !choice ||
      choice.available !== true ||
      typeof choice.id !== "string" ||
      !choice.id.trim() ||
      typeof choice.label !== "string" ||
      !choice.label.trim()
    )
      return
    rows.push(
      actionRecord(
        "wallpaper:" + choice.id,
        "Use " + choice.label + " wallpaper",
        (wallpaper.activeId === choice.id ? "Current wallpaper" : "Set wallpaper") +
          (wallpaper.scheduled ? " · Schedule active" : ""),
        ["wallpaper", choice.id, choice.label]
      )
    )
  })
  var nightlight = data.nightlight
  if (nightlight && nightlight.available === true && typeof nightlight.enabled === "boolean") {
    var nightDetail =
      typeof nightlight.caption === "string" && nightlight.caption.trim()
        ? nightlight.caption.trim()
        : nightlight.enabled
          ? "On"
          : "Off"
    rows.push(
      actionRecord(
        "nightlight",
        (nightlight.enabled ? "Disable" : "Enable") + " Night Light",
        nightDetail,
        ["night light", "nightlight", "hyprsunset", "warm", "display"]
      )
    )
  }
  var stayawake = data.stayawake
  if (stayawake && stayawake.available === true && typeof stayawake.enabled === "boolean") {
    rows.push(
      actionRecord(
        "stayawake",
        (stayawake.enabled ? "Disable" : "Enable") + " Keep Awake",
        stayawake.enabled ? "On" : stayawake.appInhibited ? "Off · App inhibiting" : "Off",
        ["keep awake", "caffeine", "stay awake", "idle", "inhibit"]
      )
    )
  }
  var power = data.power
  /** @type {Array<*>} */
  var profiles =
    power && power.available === true && Array.isArray(power.profiles) ? power.profiles : []
  profiles.forEach(function (profile) {
    if (typeof profile !== "string" || !profile.trim()) return
    var pretty = profileLabel(profile)
    rows.push(
      actionRecord(
        "power:" + profile,
        "Use " + pretty + " power profile",
        power.active === profile ? "Current power profile" : "Set power profile",
        ["power", "profile", "battery", profile, pretty]
      )
    )
  })
  var vpn = data.vpn
  /** @type {Array<*>} */
  var tunnels = vpn && vpn.available === true && Array.isArray(vpn.profiles) ? vpn.profiles : []
  tunnels.forEach(function (tunnel) {
    if (!tunnel || typeof tunnel.name !== "string" || !tunnel.name.trim()) return
    var connected = tunnel.connected === true
    rows.push(
      actionRecord(
        "vpn:" + tunnel.name,
        (connected ? "Disconnect " : "Connect ") + tunnel.name + " VPN",
        connected ? "Connected" : "Disconnected",
        ["vpn", "tunnel", tunnel.name]
      )
    )
  })
  var motion = data.motion
  if (motion && motion.available === true && typeof motion.enabled === "boolean") {
    rows.push(
      actionRecord(
        "motion",
        (motion.enabled ? "Disable" : "Enable") + " desktop animations",
        motion.enabled ? "On" : "Reduced motion",
        ["motion", "animations", "reduced motion", "aranea"]
      )
    )
  }
  var glass = data.glass
  if (glass && glass.available === true) {
    rows.push(
      actionRecord(
        "glass",
        "Reapply Straylight glass",
        glass.applied === true ? "Applied" : "Off",
        ["glass", "blur", "straylight", "aranea"]
      )
    )
  }
  var screensaver = data.screensaver
  if (screensaver && screensaver.available === true) {
    rows.push(
      actionRecord("screensaver", "Start screensaver", "Launch Aranea screensaver", [
        "screensaver",
        "idle",
        "spider",
        "aranea"
      ])
    )
  }
  return rows
}

if (typeof module !== "undefined")
  module.exports = { actionRecords: actionRecords, actionFamily: actionFamily }
