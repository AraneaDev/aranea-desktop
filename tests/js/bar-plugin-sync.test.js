// Exercise the host's plugin layout mirror without a live layer-shell window.
const assert = require("node:assert/strict")
const fs = require("node:fs")
const { test } = require("node:test")
const source = fs.readFileSync("plugins/araneadev.bar/BarPluginApis.qml", "utf8")
/**
 * Extract a root-level QML function while retaining the real implementation.
 * @param {string} name - the QML function name
 * @returns {string} the function body
 */
function bodyOf(name) {
  return source.match(
    new RegExp(`function ${name}\\([^)]*\\)(?:: \\w+)? \\{([\\s\\S]*?)\\n {2}\\}`)
  )[1]
}
const sync = new Function("apis", "bar", "api", "layoutSnapshot", bodyOf("syncPluginBarApiObjects"))

test("click registry changes preserve an unchanged plugin layout", () => {
  let writes = 0
  let layout = { right: ["araneadev.tray"] }
  const api = {
    get layoutConfig() {
      return layout
    },
    set layoutConfig(value) {
      writes++
      layout = value
    }
  }
  const apis = { pluginOwnsBarObject: () => false, pluginClickTargets: () => [] }
  const bar = { activePopout: null, layoutConfig: { right: ["araneadev.tray"] } }
  sync(apis, bar, api)
  sync(apis, bar, api)
  assert.equal(writes, 0)
  bar.layoutConfig = { right: ["araneadev.tray", "omarchy.dropbox"] }
  sync(apis, bar, api)
  assert.equal(writes, 1)
  assert.deepEqual(layout.right, ["araneadev.tray", "omarchy.dropbox"])
})

test("a burst of click registrations queues one API refresh", () => {
  const pending = []
  const apis = { syncAllPluginBarApiObjects() {} }
  const schedule = new Function(
    "apis",
    "Qt",
    `let pluginBarApiSyncQueued = false; return function () {${bodyOf("schedulePluginBarApiSync")}}`
  )(apis, { callLater: (callback) => pending.push(callback) })
  for (let i = 0; i < 500; i++) schedule()
  assert.deepEqual(pending, [apis.syncAllPluginBarApiObjects])
})

test("a shared layout snapshot is detached for each plugin", () => {
  const apis = { pluginOwnsBarObject: () => false, pluginClickTargets: () => [] }
  const bar = { activePopout: null }
  const first = {}
  const second = {}
  const snapshot = JSON.stringify({ right: ["araneadev.tray"] })
  sync(apis, bar, first, snapshot)
  sync(apis, bar, second, snapshot)
  first.layoutConfig.right.push("foreign")
  assert.deepEqual(second.layoutConfig.right, ["araneadev.tray"])
})
