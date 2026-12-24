// The fingerprint setup's helper events, wording and web geometry.
const assert = require("node:assert/strict")
const { test } = require("node:test")

const print = require("../../plugins/araneadev.fingerprint/PrintLogic.js")

test("known helper lines become events", () => {
  const cases = {
    "step enroll": { kind: "step", value: "enroll" },
    "finger left-thumb": { kind: "finger", value: "left-thumb" },
    "scan swipe": { kind: "scan", value: "swipe" },
    "scan odd": { kind: "scan", value: "" },
    "retry center": { kind: "retry", value: "center" },
    "retry odd": { kind: "retry", value: "again" },
    "fail no-reader": { kind: "fail", value: "no-reader" },
    "stages 12": { kind: "stages", value: 12 },
    " stage 3\n": { kind: "stage", value: 3 },
    done: { kind: "done", value: "" }
  }
  for (const [line, event] of Object.entries(cases)) assert.deepEqual(print.parseEvent(line), event)
})

test("anything else is dropped", () => {
  for (const line of [
    "",
    undefined,
    "step reboot",
    "finger toe",
    "fail ../../x",
    "stages 0",
    "stages 101",
    "stage 2x",
    "done now",
    "stage",
    "stage 1 2",
    "other thing"
  ])
    assert.equal(print.parseEvent(line), null)
})

test("a failure is explained where it can be", () => {
  assert.equal(print.failureKind("duplicate"), "line")
  assert.equal(print.failureKind("platform"), "terminal")
  assert.equal(print.failureKind("packages"), "log")
})

test("the print lights with the touches", () => {
  assert.equal(print.progress("setup", 3, 12), 0)
  assert.equal(print.progress("enroll", 3, 12), 0.25)
  assert.equal(print.progress("enroll", 12, 12), 0.96)
  assert.equal(print.progress("enroll", 0, 0), 0)
  assert.ok(print.progress("enroll", 5, 0) > print.progress("enroll", 4, 0))
  assert.equal(print.progress("verify", 0, 0), 1)
})

test("the next free finger is offered", () => {
  assert.equal(print.suggestFinger([]), "right-index-finger")
  assert.equal(print.suggestFinger(["right-index-finger"]), "left-index-finger")
  assert.equal(print.suggestFinger(print.FINGERS), "")
})

test("the status line follows the run", () => {
  const key = (state) =>
    print.statusKey(Object.assign({ hint: "", failure: "", scanType: "", stage: 0 }, state))
  assert.equal(key({ phase: "idle" }), "")
  assert.equal(key({ phase: "full" }), "fingerprint.allEnrolled")
  assert.equal(key({ phase: "setup" }), "fingerprint.preparing")
  assert.equal(key({ phase: "enroll" }), "fingerprint.touch")
  assert.equal(key({ phase: "enroll", stage: 1, scanType: "swipe" }), "fingerprint.swipeAgain")
  assert.equal(key({ phase: "enroll", hint: "fast" }), "fingerprint.retryFast")
  assert.equal(key({ phase: "verify" }), "fingerprint.verifyTouch")
  assert.equal(key({ phase: "verify", scanType: "swipe" }), "fingerprint.verifySwipe")
  assert.equal(key({ phase: "secure" }), "fingerprint.secure")
  assert.equal(key({ phase: "done" }), "fingerprint.done")
  assert.equal(key({ phase: "failed", failure: "full" }), "fingerprint.failFull")
  assert.equal(key({ phase: "failed", failure: "packages" }), "fingerprint.failStopped")
})

test("the readout names the finger and counts touches", () => {
  assert.equal(print.readout("", "setup", 0, 0), "")
  assert.equal(print.readout("left-thumb", "setup", 0, 8), "left thumb")
  assert.equal(print.readout("left-thumb", "enroll", 3, 8), "left thumb · 3 / 8")
  assert.equal(print.readout("left-thumb", "enroll", 9, 8), "left thumb · 8 / 8")
})

test("the hint only offers what works", () => {
  assert.equal(print.hint("failed"), "enter try again · esc close")
  assert.equal(print.hint("done"), "esc close")
  assert.equal(print.hint("enroll"), "esc cancel")
})

test("ridges fill from the core outward", () => {
  const lit = (filled) => print.RIDGES.map((ridge, i) => print.litLength(i, filled))
  assert.deepEqual(lit(0), [0, 0, 0, 0, 0])
  assert.deepEqual(lit(0.02).slice(1), [0, 0, 0, 0])
  lit(1).forEach((length, i) => assert.ok(Math.abs(length - print.RIDGES[i].length) < 1e-9))
})

test("the web starts at the top and closes", () => {
  const top = print.webPoint(50, 40, 0)
  assert.ok(Math.abs(top.x - 50) < 1e-9 && Math.abs(top.y - 10) < 1e-9)
  assert.equal(print.webThread(50, 40, 0), "M50.00 10.00")
  assert.ok(print.webThread(50, 40, 1).endsWith("50.00 10.00"))
  assert.equal(print.webThread(50, 40, 0.5).split("Q").length, 7)
  assert.equal(print.webSpokes(50, 10, 40).split("M").length, 13)
})
