const test = require("node:test")
const assert = require("node:assert/strict")
const logic = require("../../plugins/araneadev.reminders/ReminderLogic.js")

test("validMinutes accepts positive integers and rejects empty, zero, or non-numeric values", () => {
  assert.equal(logic.validMinutes("15"), "15")
  assert.equal(logic.validMinutes(" 5 "), "5")
  assert.equal(logic.validMinutes("0"), "")
  assert.equal(logic.validMinutes("-3"), "")
  assert.equal(logic.validMinutes("1.5"), "")
  assert.equal(logic.validMinutes("abc"), "")
  assert.equal(logic.validMinutes(""), "")
})

test("reminderArgs formats minutes and trims optional message", () => {
  assert.deepEqual(logic.reminderArgs("10", "Stretch"), ["10", "Stretch"])
  assert.deepEqual(logic.reminderArgs("10", "   "), ["10"])
  assert.deepEqual(logic.reminderArgs("0", "Ignored"), [])
})

test("stepSubtitle and stepHint reflect active stage and filter presence", () => {
  assert.equal(logic.stepSubtitle("minutes", ""), "STEP 1 // MINUTES")
  assert.equal(logic.stepSubtitle("message", "12"), "IN 12 MIN // MESSAGE")
  assert.equal(logic.stepSubtitle("message", ""), "STEP 2 // MESSAGE")
  assert.match(logic.stepHint("minutes", false), /ESC CLOSE/)
  assert.match(logic.stepHint("minutes", true), /ESC CLEAR/)
  assert.match(logic.stepHint("message", false), /ENTER SCHEDULE/)
})
