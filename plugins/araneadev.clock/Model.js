// Pure date and format math for the clock widget and its calendar panel.
// Everything here is locale- and Qt-free so it can be unit tested under node
// (test/shell.d/clock-test.sh); the QML owns month/weekday naming through
// Qt.locale().

var MS_PER_DAY = 86400000

// Weekday indices match both JS Date.getDay() and QML's Locale.Sunday…
// Locale.Saturday, so a locale's firstDayOfWeek can be passed straight in.
var WEEKDAY_NAMES = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

// ---- Bar label formats. Right-clicking the clock walks these in order and
//      writes the result back to shell.json, so the label the bar shows and
//      the format the config stores are always the same thing.
//
// The locale-shaped time presets are each followed by their 12-hour twin, so
// the walk from a 24-hour label to the same label in AM/PM is a single right
// click rather than a lap of the ring. The ISO preset is deliberately left
// without one: ISO 8601 writes time on a 24-hour clock, so an AM/PM variant
// would contradict the only thing that format is for.
var CLOCK_FORMATS = [
  "ddd dd MMM HH:mm",
  "dddd HH:mm",
  "dddd h:mm AP",
  "HH:mm",
  "h:mm AP",
  "ddd d MMM HH:mm",
  "ddd d MMM h:mm AP",
  "d MMMM 'W'ww yyyy",
  "yyyy-MM-dd HH:mm"
]

// Vertical bars have room for a few stacked lines and nothing else, so the
// ring stays short. AM/PM costs a fourth line, which is why only the plain
// time carries it here.
var VERTICAL_CLOCK_FORMATS = ["HH\n—\nmm", "h\n—\nmm\nAP", "dd\nMMM\n'W'ww\n''yy", "HH\nmm"]

/**
 * The time part at the end of a label format that also shows a date, which
 * the bar draws in mint as the picked mockup does.
 * @param {string} format - a horizontal label format
 * @returns {string} the trailing time format, or "" when the format has no
 *   date before its time or no time at all
 */
function clockTimeFormat(format) {
  var value = String(format || "")
  var match = /\s((?:h{1,2}|H{1,2}):mm(?::ss)?(?:\s?(?:AP|ap|A|a))?)$/.exec(value)
  return match ? match[1] : ""
}

/**
 * The format ring for one orientation.
 * @param {boolean} vertical - true for the bar's vertical layout
 * @returns {string[]} a fresh copy of that orientation's preset formats
 */
function clockFormats(vertical) {
  return vertical ? VERTICAL_CLOCK_FORMATS.slice() : CLOCK_FORMATS.slice()
}

// The presets in a fixed order, plus the configured alternate and current
// format when they are something else. The order must not depend on which
// entry is current: cycling writes the result back to shell.json, and a ring
// that reshuffled itself around the current value would bounce between two
// entries instead of walking.
/**
 * Builds the ring cycleFormat() walks: the fixed presets followed by the
 * configured alternate and current formats, each kept once.
 * @param {string} configured - the format currently in effect
 * @param {string} configuredAlt - the configured alternate format
 * @param {string[]} presets - the orientation's preset formats
 * @returns {string[]} the deduplicated ring, "HH:mm" alone when every
 *   candidate was empty
 */
function clockFormatRing(configured, configuredAlt, presets) {
  var ring = []
  var candidates = (presets || []).concat([configuredAlt, configured])
  for (var i = 0; i < candidates.length; i++) {
    var format = String(candidates[i] === undefined || candidates[i] === null ? "" : candidates[i])
    if (format === "" || ring.indexOf(format) !== -1) continue
    ring.push(format)
  }
  return ring.length > 0 ? ring : ["HH:mm"]
}

/**
 * The entry after `current` in `ring`, wrapping around.
 * @param {string[]} ring - the format ring
 * @param {string} current - the format in effect
 * @returns {string} the next format; "" when ring is empty. An unknown
 *   current format (a hand-written one that is not in the ring) starts the
 *   walk at the top.
 */
function nextClockFormat(ring, current) {
  if (!ring || ring.length === 0) return ""
  var index = ring.indexOf(String(current === undefined || current === null ? "" : current))
  return ring[(index + 1) % ring.length]
}

/**
 * Two-digit ISO week, substituted into a format's 'ww' token before Qt
 * formats it -- Qt has no ISO week specifier of its own.
 * @param {number} year - the calendar year
 * @param {number} month - the zero-based month
 * @param {number} day - the day of month
 * @returns {string} the zero-padded ISO week number
 */
function isoWeekLiteral(year, month, day) {
  return pad2(isoWeek(year, month, day))
}

/**
 * Zero-pads a number to two digits.
 * @param {*} value - the number to pad
 * @returns {string} the two-digit (or wider) text
 */
function pad2(value) {
  var n = Number(value)
  return (n < 10 ? "0" : "") + n
}

/**
 * Stable "yyyy-MM-dd" identity for a day, so a grid cell can be compared
 * against today without dragging Date objects through bindings.
 * @param {number} year - the calendar year
 * @param {number} month - the zero-based month
 * @param {number} day - the day of month
 * @returns {string} the "yyyy-MM-dd" key
 */
function dateKey(year, month, day) {
  return year + "-" + pad2(Number(month) + 1) + "-" + pad2(day)
}

/**
 * dateKey for a Date instance.
 * @param {Date} date - the date
 * @returns {string} the "yyyy-MM-dd" key
 */
function keyForDate(date) {
  return dateKey(date.getFullYear(), date.getMonth(), date.getDate())
}

/**
 * Parses a week-start setting value (a weekday name, abbreviation or
 * number) into a 0 (Sunday) - 6 (Saturday) index.
 * @param {*} value - the raw setting value
 * @returns {?number} the weekday index, null when it cannot be parsed
 */
function coerceWeekStart(value) {
  if (value === undefined || value === null) return null
  if (typeof value === "number") return isFinite(value) ? ((Math.round(value) % 7) + 7) % 7 : null

  var text = String(value)
    .replace(/^\s+|\s+$/g, "")
    .toLowerCase()
  if (text === "") return null

  for (var i = 0; i < WEEKDAY_NAMES.length; i++)
    if (WEEKDAY_NAMES[i] === text || WEEKDAY_NAMES[i].substr(0, 3) === text) return i

  var parsed = parseInt(text, 10)
  return isFinite(parsed) ? ((parsed % 7) + 7) % 7 : null
}

/**
 * Configured week start, falling back to the locale's own first day when
 * the setting is missing or nonsense.
 * @param {*} value - the raw weekStartDay setting
 * @param {*} fallback - the locale's firstDayOfWeek
 * @returns {number} the weekday index to start weeks on
 */
function normalizedWeekStart(value, fallback) {
  var configured = coerceWeekStart(value)
  if (configured !== null) return configured
  var fallbackStart = coerceWeekStart(fallback)
  return fallbackStart === null ? 1 : fallbackStart
}

/**
 * The shell.json setting name for a week-start index.
 * @param {*} index - the weekday index
 * @returns {string} the weekday name to persist
 */
function weekStartSettingName(index) {
  return WEEKDAY_NAMES[normalizedWeekStart(index, 1)]
}

// The toggle flips between the two conventions people actually switch
// between. A calendar configured to any other start (Saturday, say) is
// shown as-is and lands on Monday the first time it is toggled.
/**
 * The other week-start convention from `index` (Monday <-> Sunday).
 * @param {*} index - the current week-start index
 * @returns {number} 0 when index normalizes to Monday, 1 otherwise
 */
function toggledWeekStart(index) {
  return normalizedWeekStart(index, 1) === 1 ? 0 : 1
}

/**
 * The seven weekday indices in display order for a given week start.
 * @param {*} weekStart - the week-start index or setting value
 * @returns {number[]} the weekday indices, starting at weekStart
 */
function weekdayOrder(weekStart) {
  var start = normalizedWeekStart(weekStart, 1)
  var out = []
  for (var i = 0; i < 7; i++) out.push((start + i) % 7)
  return out
}

/**
 * ISO-8601 week number: the week owning the Thursday of that date's
 * Monday-based week. Mirrors the clock widget's 'ww' format token.
 * @param {number} year - the calendar year
 * @param {number} month - the zero-based month
 * @param {number} day - the day of month
 * @returns {number} the ISO week number
 */
function isoWeek(year, month, day) {
  var date = new Date(Date.UTC(year, month, day))
  var weekday = date.getUTCDay() || 7
  date.setUTCDate(date.getUTCDate() + 4 - weekday)
  var yearStart = new Date(Date.UTC(date.getUTCFullYear(), 0, 1))
  return Math.ceil(((date.getTime() - yearStart.getTime()) / MS_PER_DAY + 1) / 7)
}

/**
 * The 1-based ordinal day of the year.
 * @param {number} year - the calendar year
 * @param {number} month - the zero-based month
 * @param {number} day - the day of month
 * @returns {number} the day's ordinal within the year
 */
function dayOfYear(year, month, day) {
  return Math.round((Date.UTC(year, month, day) - Date.UTC(year, 0, 1)) / MS_PER_DAY) + 1
}

/**
 * The number of days in a calendar year.
 * @param {number} year - the calendar year
 * @returns {number} 365 or 366
 */
function daysInYear(year) {
  return dayOfYear(year, 11, 31)
}

// Share of the year already behind you: whole days completed over days in
// the year, so January 1 reads 0% and December 31 reads 100%.
/**
 * The fraction of the year completed as of this date.
 * @param {number} year - the calendar year
 * @param {number} month - the zero-based month
 * @param {number} day - the day of month
 * @returns {number} the fraction, 0 to 1
 */
function yearProgress(year, month, day) {
  var total = daysInYear(year)
  if (total <= 0) return 0
  return Math.max(0, Math.min(1, (dayOfYear(year, month, day) - 1) / total))
}

/**
 * yearProgress as a rounded whole percent.
 * @param {number} year - the calendar year
 * @param {number} month - the zero-based month
 * @param {number} day - the day of month
 * @returns {number} the percent, 0 to 100
 */
function yearProgressPercent(year, month, day) {
  return Math.round(yearProgress(year, month, day) * 100)
}

// Memento mori. The default span is a round number rather than anything from
// an actuarial table: the point of the bar is the reminder, not the
// arithmetic, and whoever wants a different number can say so.
var DEFAULT_LIFE_EXPECTANCY = 90

/**
 * Parses a birth-year setting. A birth year rather than an age, so the bar
 * keeps counting on its own instead of going stale the moment it is
 * entered. 0 means "not set", which is also what a blank, malformed,
 * future, or implausibly distant year means.
 * @param {*} value - the raw birthYear setting
 * @param {*} currentYear - the current calendar year
 * @returns {number} the birth year, or 0 when unset or invalid
 */
function parseBirthYear(value, currentYear) {
  var now = Math.round(Number(currentYear))
  if (!isFinite(now)) return 0
  var text = String(value === undefined || value === null ? "" : value).replace(/^\s+|\s+$/g, "")
  if (!/^\d{4}$/.test(text)) return 0
  var year = parseInt(text, 10)
  if (!isFinite(year) || year > now || year < now - 120) return 0
  return year
}

/**
 * Whole years, the way people say their age: born in 1979 makes you 47 for
 * all of 2026, whichever side of your birthday today falls.
 * @param {*} birthYear - the raw birthYear setting
 * @param {*} currentYear - the current calendar year
 * @returns {number} the age in whole years, or 0 when birthYear is unset
 */
function ageFromBirthYear(birthYear, currentYear) {
  var born = parseBirthYear(birthYear, currentYear)
  if (born <= 0) return 0
  return Math.round(Number(currentYear)) - born
}

/**
 * Parses an age value. 0 means "not set", which is also what a blank,
 * negative, fractional, or absurd entry means - the life bar simply stays
 * hidden.
 * @param {*} value - the raw age
 * @returns {number} the age in whole years, or 0 when unset or invalid
 */
function parseAge(value) {
  var text = String(value === undefined || value === null ? "" : value).replace(/^\s+|\s+$/g, "")
  if (!/^\d+$/.test(text)) return 0
  var years = parseInt(text, 10)
  if (!isFinite(years) || years <= 0 || years > 120) return 0
  return years
}

/**
 * Parses a life-expectancy setting. Unset or nonsense falls back to the
 * default rather than to zero, so the bar always has something to measure
 * against.
 * @param {*} value - the raw lifeExpectancy setting
 * @returns {number} the life expectancy in years
 */
function parseLifeExpectancy(value) {
  var text = String(value === undefined || value === null ? "" : value).replace(/^\s+|\s+$/g, "")
  if (!/^\d+$/.test(text)) return DEFAULT_LIFE_EXPECTANCY
  var years = parseInt(text, 10)
  if (!isFinite(years) || years <= 0 || years > 150) return DEFAULT_LIFE_EXPECTANCY
  return years
}

/**
 * The fraction of life expectancy reached at a given age.
 * @param {*} age - the raw age
 * @param {*} expectancy - the raw life expectancy
 * @returns {number} the fraction, 0 to 1
 */
function lifeProgress(age, expectancy) {
  var years = parseAge(age)
  var span = parseLifeExpectancy(expectancy)
  if (years <= 0 || span <= 0) return 0
  return Math.max(0, Math.min(1, years / span))
}

/**
 * lifeProgress as a rounded whole percent.
 * @param {*} age - the raw age
 * @param {*} expectancy - the raw life expectancy
 * @returns {number} the percent, 0 to 100
 */
function lifeProgressPercent(age, expectancy) {
  return Math.round(lifeProgress(age, expectancy) * 100)
}

/**
 * Builds a six-week, seven-day grid for a month in UTC so missing local
 * midnights during DST transitions never repeat or skip a civil date. Always six rows of seven
 * days: a fixed grid keeps the popup exactly the same height in every
 * month, so stepping through the year never makes the panel jump under
 * the pointer.
 * @param {number} year - the viewed year
 * @param {number} month - the viewed zero-based month
 * @param {*} weekStart - the week-start index or setting value
 * @param {string} todayKey - today's dateKey, to mark the matching cell
 * @returns {Array<{week: number, days: object[]}>} six week rows, each with
 *   its ISO week number and seven day cells
 */
function monthGrid(year, month, weekStart, todayKey) {
  var start = normalizedWeekStart(weekStart, 1)
  var leading = (new Date(Date.UTC(year, month, 1)).getUTCDay() - start + 7) % 7
  var cursor = new Date(Date.UTC(year, month, 1 - leading))
  var today = String(todayKey || "")
  var weeks = []

  for (var w = 0; w < 6; w++) {
    var days = []
    var thursday = null
    for (var d = 0; d < 7; d++) {
      var cellYear = cursor.getUTCFullYear()
      var cellMonth = cursor.getUTCMonth()
      var cellDay = cursor.getUTCDate()
      var weekday = cursor.getUTCDay()
      var key = dateKey(cellYear, cellMonth, cellDay)
      if (weekday === 4) thursday = { year: cellYear, month: cellMonth, day: cellDay }
      days.push({
        key: key,
        year: cellYear,
        month: cellMonth,
        day: cellDay,
        weekday: weekday,
        inMonth: cellMonth === month && cellYear === year,
        weekend: weekday === 0 || weekday === 6,
        today: key === today
      })
      cursor.setUTCDate(cursor.getUTCDate() + 1)
    }
    // Number every row by the ISO week owning its Thursday. That is the
    // definition itself for Monday-start weeks, and the only answer that
    // stays stable for the other starts, where a row straddles two ISO
    // weeks but shares all of Monday through Thursday with one of them.
    var anchor = thursday || days[0]
    weeks.push({
      week: isoWeek(anchor.year, anchor.month, anchor.day),
      days: days
    })
  }
  return weeks
}

/**
 * Epoch-aligned delay to the next tick, unaffected by repeated local DST hours.
 * @param {number} epochMs - current epoch milliseconds
 * @param {number} periodMs - tick period in milliseconds
 * @returns {number} delay in (0, periodMs]
 */
function msUntilNextTick(epochMs, periodMs) {
  return periodMs - (epochMs % periodMs)
}

/**
 * The year and month `delta` months away from (year, month), using UTC
 * so a missing local midnight cannot shift the first into another month.
 * @param {number} year - the starting year
 * @param {number} month - the starting zero-based month
 * @param {number} delta - the number of months to step, positive or negative
 * @returns {{year: number, month: number}} the resulting year and month
 */
function stepMonth(year, month, delta) {
  var target = new Date(Date.UTC(year, Number(month) + Number(delta), 1))
  return { year: target.getUTCFullYear(), month: target.getUTCMonth() }
}

if (typeof module !== "undefined") {
  module.exports = {
    clockTimeFormat: clockTimeFormat,
    msUntilNextTick: msUntilNextTick,
    dateKey: dateKey,
    keyForDate: keyForDate,
    normalizedWeekStart: normalizedWeekStart,
    weekStartSettingName: weekStartSettingName,
    toggledWeekStart: toggledWeekStart,
    weekdayOrder: weekdayOrder,
    isoWeek: isoWeek,
    dayOfYear: dayOfYear,
    daysInYear: daysInYear,
    yearProgress: yearProgress,
    yearProgressPercent: yearProgressPercent,
    parseAge: parseAge,
    parseBirthYear: parseBirthYear,
    ageFromBirthYear: ageFromBirthYear,
    parseLifeExpectancy: parseLifeExpectancy,
    lifeProgress: lifeProgress,
    lifeProgressPercent: lifeProgressPercent,
    monthGrid: monthGrid,
    stepMonth: stepMonth,
    clockFormats: clockFormats,
    clockFormatRing: clockFormatRing,
    nextClockFormat: nextClockFormat,
    isoWeekLiteral: isoWeekLiteral
  }
}
