// The speed test card's parsing, scale, wording and web geometry.
const assert = require("node:assert/strict")
const { test } = require("node:test")

const speed = require("../../plugins/araneadev.speedtest/SpeedLogic.js")

test("internet lines are bare figures for the running half", () => {
  assert.deepEqual(speed.parseLine("internet", "down", "412.5\n"), { phase: "down", value: 412.5 })
  assert.equal(speed.parseLine("internet", "up", "connecting"), null)
  assert.equal(speed.parseLine("internet", "up", "-1"), null)
  assert.equal(speed.parseLine("internet", "up", undefined), null)
})

test("disk lines name the disk or their own half", () => {
  assert.deepEqual(speed.parseLine("disk", "read", "disk SAMSUNG MZVLW1T0HMLH"), {
    name: "SAMSUNG MZVLW1T0HMLH"
  })
  assert.deepEqual(speed.parseLine("disk", "read", "write 1610"), { phase: "write", value: 1610 })
  assert.equal(speed.parseLine("disk", "read", "disk"), null)
  assert.equal(speed.parseLine("disk", "read", "noise 3"), null)
})

test("the scale leaves the peak room and stops at the largest", () => {
  assert.equal(speed.scaleFor("internet", 0), 100)
  assert.equal(speed.scaleFor("internet", 95), 250)
  assert.equal(speed.scaleFor("disk", 2940), 5000)
  assert.equal(speed.scaleFor("disk", 99999), 15000)
  assert.equal(speed.fraction(50, 100), 0.5)
  assert.equal(speed.fraction(200, 100), 1)
  assert.equal(speed.fraction(5, 0), 0)
})

test("figures read easily at every size", () => {
  assert.deepEqual([0, NaN, 9.44, 87.4, 2940, 1234567].map(speed.formatRate), [
    "0",
    "0",
    "9.4",
    "87",
    "2,940",
    "1,234,567"
  ])
})

test("the line under the dial names what is measured", () => {
  assert.equal(speed.connectionLine("wifi\tHome\t70\t5180\n", ""), "Home · Wi-Fi 5GHz")
  assert.equal(speed.connectionLine("wifi\tHome\t70\t2412", ""), "Home · Wi-Fi 2.4GHz")
  assert.equal(speed.connectionLine("wifi\tHome\t70\t6135", ""), "Home · Wi-Fi 6GHz")
  assert.equal(speed.connectionLine("wifi\t\t\t", ""), "Wi-Fi")
  assert.equal(speed.connectionLine("ethernet\tenp1s0\t\t", ""), "Ethernet")
  assert.equal(speed.connectionLine("disconnected\t\t\t", ""), "")
  assert.equal(speed.connectionLine("", ""), "")
  assert.equal(speed.connectionLine("ethernet\ttun0\t\t", "Home"), "Home", "a VPN is not a cable")
  assert.equal(speed.connectionLine("wifi\tHome\t70\t5180", "Home"), "Home · Wi-Fi 5GHz")
  assert.equal(speed.diskLine("SAMSUNG", "    Avail\n672162381824"), "SAMSUNG · 626 GB free")
  assert.equal(speed.diskLine("", "1073741824"), "1 GB free")
  assert.equal(speed.diskLine("", ""), "")
})

test("the action and its hint agree", () => {
  assert.equal(speed.actionText(true, true), "Stop")
  assert.equal(speed.actionText(false, false), "Run")
  assert.equal(speed.actionText(false, true), "Run again")
  assert.equal(speed.hint("disk", "Run"), "enter run · tab internet · esc close")
  assert.equal(speed.hint("internet", "Stop"), "enter stop · tab disk · esc close")
})

test("the web is symmetrical and threads end where the reading does", () => {
  const left = speed.webPoint(100, 80, 0)
  const right = speed.webPoint(100, 80, 1)
  assert.ok(Math.abs(left.x + right.x - 200) < 1e-9)
  assert.ok(Math.abs(left.y - right.y) < 1e-9)
  assert.ok(Math.abs(speed.webPoint(100, 80, 0.5).y - 20) < 1e-9)
  const end = speed.webPoint(100, 80, 0.4)
  assert.ok(speed.webThread(100, 80, 0.4).endsWith(end.x.toFixed(2) + " " + end.y.toFixed(2)))
  assert.equal(speed.webThread(100, 80, 1).split("Q").length - 1, 8)
  assert.equal(speed.webSpokes(100, 80, 20).split("M").length - 1, 9)
})
