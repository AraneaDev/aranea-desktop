// Pure helpers for the Aranea lock screen: parsing Hyprland keyboard state
// (Caps Lock and active layout) and projecting MPRIS players into a compact
// Now Playing strip. No QML, no I/O; tests/js/lock-logic.test.js runs under Node.

/**
 * Normalizes a Hyprland `active_keymap` name into a short mono layout badge
 * (e.g. "English (US)" -> "US", "Dutch" -> "NL").
 * @param {string|null|undefined} keymap - active_keymap string from hyprctl
 * @returns {string} short uppercase layout label, or ""
 */
function shortLayoutLabel(keymap) {
  var raw = String(keymap || "").trim()
  if (!raw) return ""
  var paren = raw.match(/\(([^)]+)\)/)
  if (paren && paren[1]) {
    var inner = paren[1].trim()
    if (inner.length <= 4) return inner.toUpperCase()
  }
  var lower = raw.toLowerCase()
  /** @type {{[key: string]: string}} */
  var known = {
    english: "EN",
    dutch: "NL",
    german: "DE",
    french: "FR",
    spanish: "ES",
    italian: "IT",
    portuguese: "PT",
    swedish: "SE",
    norwegian: "NO",
    danish: "DK",
    finnish: "FI",
    polish: "PL",
    japanese: "JP",
    korean: "KR",
    russian: "RU"
  }
  for (var name in known) {
    if (lower.indexOf(name) === 0) return known[name]
  }
  return raw.slice(0, 3).toUpperCase()
}

/**
 * Parses `hyprctl devices -j` for the main keyboard's Caps Lock state and
 * layout badge. The layout badge is only shown when more than one layout is
 * configured so single-layout setups stay quiet.
 * @param {string|null|undefined} json - stdout of `hyprctl devices -j`
 * @returns {{capsLock: boolean, layout: string, layoutCount: number}}
 */
function parseKeyboardState(json) {
  var parsed
  try {
    parsed = JSON.parse(String(json || ""))
  } catch (e) {
    return { capsLock: false, layout: "", layoutCount: 0 }
  }
  if (!parsed || typeof parsed !== "object" || !Array.isArray(parsed.keyboards))
    return { capsLock: false, layout: "", layoutCount: 0 }
  var keyboards = parsed.keyboards
  if (keyboards.length === 0) return { capsLock: false, layout: "", layoutCount: 0 }
  var chosen = keyboards[0]
  for (var i = 0; i < keyboards.length; i++) {
    if (keyboards[i] && keyboards[i].main === true) {
      chosen = keyboards[i]
      break
    }
  }
  if (!chosen || typeof chosen !== "object") return { capsLock: false, layout: "", layoutCount: 0 }
  var layouts = String(chosen.layout || "")
    .split(",")
    .map(function (s) {
      return s.trim()
    })
    .filter(function (s) {
      return s.length > 0
    })
  var layoutCount = layouts.length
  var layout = layoutCount > 1 ? shortLayoutLabel(chosen.active_keymap) : ""
  return {
    capsLock: chosen.capsLock === true,
    layout: layout,
    layoutCount: layoutCount
  }
}

/**
 * Chooses the best active MPRIS player for the lock screen: a playing player
 * with a non-empty track title wins over a paused one.
 * @param {Array<any>|null|undefined} players - MPRIS player list
 * @returns {any} chosen player or null
 */
function selectMediaPlayer(players) {
  if (!Array.isArray(players)) return null
  var fallback = null
  for (var i = 0; i < players.length; i++) {
    var p = players[i]
    if (!p || !String(p.trackTitle || "").trim()) continue
    if (p.isPlaying === true) return p
    if (!fallback) fallback = p
  }
  return fallback
}

/**
 * Projects an MPRIS player into a plain object for LockView's Now Playing slab.
 * @param {any} player - selected MPRIS player, or null
 * @returns {{visible: boolean, title: string, artist: string, playing: boolean, canPrevious: boolean, canNext: boolean}}
 */
function nowPlayingState(player) {
  var title = player ? String(player.trackTitle || "").trim() : ""
  if (!title) {
    return {
      visible: false,
      title: "",
      artist: "",
      playing: false,
      canPrevious: false,
      canNext: false
    }
  }
  return {
    visible: true,
    title: title,
    artist: String(player.trackArtist || "").trim(),
    playing: player.isPlaying === true,
    canPrevious: player.canGoPrevious === true,
    canNext: player.canGoNext === true
  }
}

/**
 * Advances the two-step arm-to-confirm state for lock screen power controls.
 * The first click arms the action; a second click while armed confirms it.
 * @param {string|null|undefined} currentArmed - currently armed action id or ""
 * @param {string|null|undefined} action - clicked action ("suspend" or "poweroff")
 * @returns {{armed: string, execute: string}} next armed state and confirmed action
 */
function armPowerAction(currentArmed, action) {
  var target = String(action || "")
  if (target !== "suspend" && target !== "poweroff") return { armed: "", execute: "" }
  if (String(currentArmed || "") === target) return { armed: "", execute: target }
  return { armed: target, execute: "" }
}

/**
 * Formats the Straylight chip label for a lock power action.
 * @param {string} action - "suspend" or "poweroff"
 * @param {string|null|undefined} armedAction - currently armed action id or ""
 * @returns {string} uppercase button label
 */
function powerActionLabel(action, armedAction) {
  var armed = String(armedAction || "") === action
  if (action === "suspend") return armed ? "CONFIRM SUSPEND?" : "SUSPEND"
  if (action === "poweroff") return armed ? "CONFIRM POWER OFF?" : "POWER OFF"
  return ""
}

/**
 * Returns the systemctl argv for a confirmed lock power action.
 * @param {string} action - "suspend" or "poweroff"
 * @returns {Array<string>} command argv, or empty for unknown actions
 */
function powerActionCommand(action) {
  if (action === "suspend") return ["systemctl", "suspend"]
  if (action === "poweroff") return ["systemctl", "poweroff"]
  return []
}

if (typeof module !== "undefined")
  module.exports = {
    shortLayoutLabel: shortLayoutLabel,
    parseKeyboardState: parseKeyboardState,
    selectMediaPlayer: selectMediaPlayer,
    nowPlayingState: nowPlayingState,
    armPowerAction: armPowerAction,
    powerActionLabel: powerActionLabel,
    powerActionCommand: powerActionCommand
  }
