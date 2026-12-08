// Pure validation and argument formatting for the Aranea reminders flow.

/**
 * Normalizes a positive integer minute count, returning "" when invalid.
 * @param {string} value - raw user input
 * @returns {string} trimmed positive minute string or ""
 */
function validMinutes(value) {
  var minutes = String(value || "").trim()
  return /^[0-9]+$/.test(minutes) && Number(minutes) > 0 ? minutes : ""
}

/**
 * Builds the omarchy-reminder argument vector from validated minutes and message.
 * @param {string} minutes - minute string
 * @param {string} message - optional reminder message
 * @returns {Array<string>} argument list, or empty when minutes are invalid
 */
function reminderArgs(minutes, message) {
  var valid = validMinutes(minutes)
  if (!valid) return []

  var args = [valid]
  var text = String(message || "").trim()
  if (text.length > 0) args.push(text)
  return args
}

/**
 * Returns the Straylight step subtitle for the active reminder stage.
 * @param {string} step - "minutes" or "message"
 * @param {string} minutes - accepted minute count when on the message step
 * @returns {string} spaced uppercase subtitle
 */
function stepSubtitle(step, minutes) {
  if (step === "message") {
    var count = validMinutes(minutes)
    return count ? "IN " + count + " MIN // MESSAGE" : "STEP 2 // MESSAGE"
  }
  return "STEP 1 // MINUTES"
}

/**
 * Returns the keyboard hint footer for the current reminder stage.
 * @param {string} step - "minutes" or "message"
 * @param {boolean} hasFilter - whether the input currently has text
 * @returns {string} keyboard hint string
 */
function stepHint(step, hasFilter) {
  var clearOrClose = hasFilter ? "ESC CLEAR" : "ESC CLOSE"
  if (step === "message") return "ENTER SCHEDULE  ·  BACKSPACE STEP  ·  " + clearOrClose
  return "ENTER NEXT  ·  " + clearOrClose
}

if (typeof module !== "undefined") {
  module.exports = {
    validMinutes: validMinutes,
    reminderArgs: reminderArgs,
    stepSubtitle: stepSubtitle,
    stepHint: stepHint
  }
}
