// The Wi-Fi sharing card's parsing, code drawing and wording.
const assert = require("node:assert/strict")
const { test } = require("node:test")

const qr = require("../../plugins/araneadev.wifiqr/QrLogic.js")

test("the helper's output becomes a network and dark runs", () => {
  const parsed = qr.parseOutput("meta\twlan0\tWPA\tMy\tHome\n0110\n0000\n1001\n1111\n")
  assert.deepEqual(parsed, {
    iface: "wlan0",
    secured: true,
    ssid: "My\tHome",
    size: 4,
    runs: [
      { x: 1, y: 0, length: 2 },
      { x: 0, y: 2, length: 1 },
      { x: 3, y: 2, length: 1 },
      { x: 0, y: 3, length: 4 }
    ]
  })
  assert.equal(qr.parseOutput("meta\twlan0\tnopass\tCafe\n1").secured, false)
})

test("a damaged code comes back empty", () => {
  for (const raw of ["", undefined, "01\n0", "0x\n00", "01\n00\n11"])
    assert.equal(qr.parseOutput(raw).size, 0)
})

test("only plain interface names reach a command", () => {
  assert.equal(qr.safeIface(" wlan0 "), "wlan0")
  assert.equal(qr.safeIface("--help"), "")
  assert.equal(qr.safeIface("a;b"), "")
  assert.equal(qr.safeIface(undefined), "")
})

test("modules are whole screen pixels and fit the space", () => {
  const module = qr.moduleSize(250, 45, 8 / 3)
  assert.ok(Math.abs((module * 8) / 3 - Math.round((module * 8) / 3)) < 1e-9)
  assert.ok(module * 45 <= 250)
  assert.equal(qr.moduleSize(250, 0, 2), 0)
  assert.equal(qr.moduleSize(90, 45, 0), 2)
})

test("the hint only offers what works", () => {
  assert.equal(qr.hint(false, false), "esc close")
  assert.equal(qr.hint(true, false), "enter show · c copy · esc close")
  assert.equal(qr.hint(true, true), "enter hide · c copy · esc close")
})
