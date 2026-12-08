const test = require("node:test")
const assert = require("node:assert/strict")
const local = require("../../plugins/araneadev.agents/AgentsLocalModels.js")

test("expandAccounts splits multi-account providers and preserves single-account ones", () => {
  const single = { providerId: "codex", providerName: "Codex", accounts: [{ id: "only" }] }
  const multi = {
    providerId: "claude",
    providerName: "Claude",
    tierLabel: "Pro",
    accounts: [
      {
        id: "a1",
        email: "work@example.com",
        label: "Work",
        plan: "Max 20x",
        limits: [{ percent: 0.4 }]
      },
      {
        id: "a2",
        email: "home@example.com",
        limits: [],
        stale: true,
        authHelpText: "Sign in again"
      }
    ]
  }
  const expanded = local.expandAccounts([null, single, multi])
  assert.equal(expanded.length, 3)
  assert.equal(expanded[0].providerId, "codex")
  assert.equal(expanded[1].providerId, "claude/work@example.com")
  assert.equal(expanded[1].baseProviderId, "claude")
  assert.equal(expanded[1].providerName, "Claude · Work")
  assert.equal(expanded[1].tierLabel, "Max 20x")
  assert.equal(expanded[2].providerId, "claude/home@example.com")
  assert.equal(expanded[2].limitsStale, true)
  assert.equal(expanded[2].authHelpText, "Sign in again")
})

test("formatModelSpecs and localModelStatus summarize runtime states", () => {
  assert.equal(local.formatModelSpecs(null), "")
  assert.equal(
    local.formatModelSpecs({ memory_gib: 15.6, decode_tok_s: 42.4, context: 32768 }),
    "16 GB · 42 tok/s · 32K ctx"
  )
  assert.equal(local.localModelStatus({ unit: "active", sub_state: "running" }).running, true)
  assert.equal(local.localModelStatus({ unit: "activating" }).tone, "amber")
  assert.equal(local.localModelStatus({ unit: "deactivating" }).status, "Stopping")
  assert.equal(
    local.localModelStatus({ unit: "installing", install: { phase: "dependencies" } }).status,
    "Installing"
  )
  assert.equal(local.localModelStatus({ unit: "installing" }).status, "Setting up")
  assert.equal(local.localModelStatus({ unit: "removing" }).status, "Removing")
  assert.equal(local.localModelStatus({ unit: "failed", error: "OOM" }).status, "OOM")
  assert.equal(local.localModelStatus({ fits: false }).status, "Low memory")
  assert.equal(local.localModelStatus({ unit: "waiting" }).status, "Queued")
  assert.equal(local.localModelStatus({ unit: "inactive" }).status, "Stopped")
})

test("buildLocalModelRows merges on-device, setup queue, and Tailnet models", () => {
  const rows = local.buildLocalModelRows(
    {
      qwen: {
        name: "Qwen 2.5 Coder",
        kind: "text",
        unit: "active",
        sub_state: "running",
        memory_gib: 12
      },
      flux: { name: "Flux", kind: "image", unit: "active" },
      llama: { name: "Llama 3", kind: "text", unit: "inactive" }
    },
    [
      { recipe: "qwen", unit: "installing" },
      { recipe: "deepseek", name: "DeepSeek", unit: "waiting" },
      { recipe: "broken", name: "Broken", unit: "failed", error: "Disk full" }
    ],
    {
      "workstation/coder": {
        name: "Remote Coder",
        host: "workstation",
        id: "coder",
        kind: "text",
        online: true,
        context: 65536
      },
      "node2/sleep": { name: "Asleep", host: "node2", id: "sleep", kind: "text", online: false }
    }
  )
  assert.equal(rows.length, 6)
  const qwen = rows.find((r) => r.key === "local:qwen")
  assert.equal(qwen.canLaunch, true)
  assert.equal(qwen.canStop, true)
  const llama = rows.find((r) => r.key === "local:llama")
  assert.equal(llama.canStart, true)
  const deepseek = rows.find((r) => r.key === "setup:deepseek")
  assert.equal(deepseek.canDismiss, true)
  const broken = rows.find((r) => r.key === "setup:broken")
  assert.equal(broken.tone, "urgent")
  assert.equal(broken.canDismiss, true)
  const remote = rows.find((r) => r.key === "net:workstation/coder")
  assert.equal(remote.canLaunch, true)
  assert.equal(remote.host, "workstation")
  const asleep = rows.find((r) => r.key === "net:node2/sleep")
  assert.equal(asleep.canLaunch, false)
})

test("reauth and launch command builders resolve base provider and model targets", () => {
  assert.equal(local.needsReauth(null), false)
  assert.equal(local.needsReauth({ usageStatusText: "Sign-in required" }), true)
  assert.equal(local.needsReauth({ authHelpText: "Token expired, please login" }), true)
  assert.equal(local.needsReauth({ usageStatusText: "Rate limited" }), false)

  assert.deepEqual(local.reauthCommand(null), [])
  assert.deepEqual(
    local.reauthCommand({ providerId: "claude/work@example.com", baseProviderId: "claude" }),
    ["omarchy", "agent", "account", "add", "claude"]
  )
  assert.deepEqual(local.launchAgentCommand({ providerId: "codex" }), ["omarchy", "agent", "codex"])
  assert.deepEqual(local.launchAgentCommand(null), ["omarchy", "agent"])
  assert.deepEqual(local.launchLocalModelCommand({ id: "qwen", host: "" }), [
    "omarchy",
    "agent",
    "--local-model",
    "qwen"
  ])
  assert.deepEqual(local.launchLocalModelCommand({ id: "coder", host: "box" }), [
    "omarchy",
    "agent",
    "--local-model",
    "box/coder"
  ])
  assert.deepEqual(local.launchLocalModelCommand(null), [])
})
