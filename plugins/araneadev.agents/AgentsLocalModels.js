// Pure multi-account expansion and omarchy.local-models normalization for
// araneadev.agents.

/**
 * Splits providers with multiple subscription accounts into per-account lines
 * while leaving single-account providers unchanged.
 * @param {Array<*>} list - discovered provider records
 * @returns {Array<*>} normalized provider list with unique lineId keys
 */
function expandAccounts(list) {
  var source = Array.isArray(list) ? list : []
  var out = []
  for (var i = 0; i < source.length; i++) {
    var p = source[i]
    if (!p) continue
    var accounts = Array.isArray(p.accounts) ? p.accounts : []
    if (accounts.length < 2) {
      out.push(p)
      continue
    }
    for (var j = 0; j < accounts.length; j++) {
      var a = accounts[j] || {}
      var acctId = String(a.email || a.id || j)
      var acctTag = String(a.label || a.email || a.id || "")
      var baseId = String(p.providerId || "")
      var baseName = String(p.providerName || baseId)
      out.push(
        Object.assign({}, p, {
          providerId: baseId + "/" + acctId,
          baseProviderId: baseId,
          providerName: acctTag ? baseName + " · " + acctTag : baseName,
          account: a,
          accounts: accounts,
          accountName: String(a.email || a.label || ""),
          limits: Array.isArray(a.limits) ? a.limits : [],
          limitsStale: a.stale === true,
          limitsFetchedAt: Number(a.fetchedAt || 0),
          tierLabel: String(a.plan || p.tierLabel || ""),
          resetCredits: a.resetCredits || null,
          usageStatusText: String(a.usageStatusText || ""),
          authHelpText: String(a.authHelpText || "")
        })
      )
    }
  }
  return out
}

/**
 * Formats memory, decode speed, and context specs for a local coding model.
 * @param {*} model - local or recipe model metadata
 * @returns {string} compact middle-dot separated spec readout
 */
function formatModelSpecs(model) {
  if (!model) return ""
  var parts = []
  if (model.memory_gib != null && isFinite(Number(model.memory_gib)))
    parts.push(Math.round(Number(model.memory_gib)) + " GB")
  if (model.decode_tok_s != null && isFinite(Number(model.decode_tok_s)))
    parts.push(Math.round(Number(model.decode_tok_s)) + " tok/s")
  if (model.context != null && isFinite(Number(model.context)) && Number(model.context) > 0)
    parts.push(Math.round(Number(model.context) / 1024) + "K ctx")
  return parts.join(" · ")
}

/**
 * Maps a local model runtime unit state to a human status label and tone.
 * @param {*} model - local model status record
 * @returns {{status: string, tone: string, running: boolean}} status summary
 */
function localModelStatus(model) {
  var unit = String((model && model.unit) || "")
  var sub = String((model && model.sub_state) || "")
  var installPhase = String((model && model.install && model.install.phase) || "")
  if (unit === "active" && (sub === "running" || sub === ""))
    return { status: "Running", tone: "accent", running: true }
  if (unit === "activating") return { status: "Loading", tone: "amber", running: false }
  if (unit === "deactivating") return { status: "Stopping", tone: "amber", running: false }
  if (unit === "installing")
    return {
      status: installPhase === "dependencies" ? "Installing" : "Setting up",
      tone: "amber",
      running: false
    }
  if (unit === "removing") return { status: "Removing", tone: "amber", running: false }
  if (unit === "failed" || installPhase === "failed" || (model && model.fits === false))
    return {
      status: String(
        (model && model.error) || (model && model.fits === false ? "Low memory" : "Failed")
      ),
      tone: "urgent",
      running: false
    }
  if (unit === "waiting") return { status: "Queued", tone: "plain", running: false }
  return { status: "Stopped", tone: "plain", running: false }
}

/**
 * Normalizes on-device models, in-flight setup rows, and Tailnet-shared models
 * into view rows for AgentsLocalModelsSection.
 * @param {*} modelsMap - status.json models map keyed by recipe id
 * @param {Array<*>} setupRows - active or failed setup rows from localModelsService
 * @param {*} networkModels - tailnet peer models map keyed by host or host/id
 * @returns {Array<*>} sorted local model view rows
 */
function buildLocalModelRows(modelsMap, setupRows, networkModels) {
  var rows = []
  /** @type {{[key: string]: boolean}} */
  var seen = {}
  var localMap = modelsMap && typeof modelsMap === "object" ? modelsMap : {}
  var ids = Object.keys(localMap).sort()

  for (var i = 0; i < ids.length; i++) {
    var id = ids[i]
    var m = localMap[id]
    if (!m || (m.kind && m.kind !== "text")) continue
    seen[id] = true
    var st = localModelStatus(m)
    rows.push({
      key: "local:" + id,
      id: id,
      name: String(m.name || id),
      host: "",
      status: st.status,
      tone: st.tone,
      specs: formatModelSpecs(m),
      running: st.running,
      canLaunch: st.running,
      canStart: !st.running && st.tone === "plain",
      canStop: st.running,
      canDismiss: false
    })
  }

  var setups = Array.isArray(setupRows) ? setupRows : []
  for (var s = 0; s < setups.length; s++) {
    var row = setups[s]
    if (!row) continue
    var recipeId = String(row.recipe || row.id || "")
    if (!recipeId || seen[recipeId]) continue
    seen[recipeId] = true
    var setupState = localModelStatus(row)
    rows.push({
      key: "setup:" + recipeId,
      id: recipeId,
      name: String(row.name || recipeId),
      host: "",
      status: setupState.status,
      tone: setupState.tone,
      specs: formatModelSpecs(row),
      running: false,
      canLaunch: false,
      canStart: false,
      canStop: false,
      canDismiss: setupState.tone === "urgent" || setupState.status === "Queued"
    })
  }

  var net = networkModels && typeof networkModels === "object" ? networkModels : {}
  var netKeys = Object.keys(net).sort()
  for (var n = 0; n < netKeys.length; n++) {
    var entry = net[netKeys[n]]
    if (!entry) continue
    if (entry.kind && entry.kind !== "text") continue
    var host = String(entry.host || netKeys[n].split("/")[0] || "tailnet")
    var modelId = String(
      entry.id || entry.recipe || netKeys[n].split("/").slice(1).join("/") || netKeys[n]
    )
    var online = entry.online !== false && entry.running !== false
    rows.push({
      key: "net:" + host + "/" + modelId,
      id: modelId,
      name: String(entry.name || modelId),
      host: host,
      status: online ? "Tailnet" : "Offline",
      tone: online ? "accent" : "plain",
      specs: formatModelSpecs(entry),
      running: online,
      canLaunch: online,
      canStart: false,
      canStop: false,
      canDismiss: false
    })
  }

  return rows
}

/**
 * Returns true when a provider record signals an auth or sign-in problem.
 * @param {*} provider - normalized provider record
 * @returns {boolean} true when re-authentication is actionable
 */
function needsReauth(provider) {
  if (!provider) return false
  var combined = (
    String(provider.usageStatusText || "") +
    " " +
    String(provider.authHelpText || "")
  ).toLowerCase()
  return (
    combined.indexOf("sign-in") >= 0 ||
    combined.indexOf("sign in") >= 0 ||
    combined.indexOf("login") >= 0 ||
    combined.indexOf("re-auth") >= 0 ||
    combined.indexOf("auth") >= 0
  )
}

/**
 * Builds the argv to re-authenticate or add a subscription account for provider.
 * @param {*} provider - normalized provider record
 * @returns {Array<string>} command argv, or empty when no provider is present
 */
function reauthCommand(provider) {
  if (!provider) return []
  var id = String(provider.baseProviderId || provider.providerId || "").split("/")[0]
  if (!id) return []
  return ["omarchy", "agent", "account", "add", id]
}

/**
 * Builds the argv to launch a coding agent for the active provider.
 * @param {*} provider - active provider record or null
 * @returns {Array<string>} command argv
 */
function launchAgentCommand(provider) {
  var id = provider
    ? String(provider.baseProviderId || provider.providerId || "").split("/")[0]
    : ""
  return id ? ["omarchy", "agent", id] : ["omarchy", "agent"]
}

/**
 * Builds the argv to launch a local or Tailnet-shared coding model.
 * @param {{id: string, host?: string}} row - local model view row
 * @returns {Array<string>} command argv, or empty when id is missing
 */
function launchLocalModelCommand(row) {
  if (!row || !row.id) return []
  var target = row.host ? row.host + "/" + row.id : row.id
  return ["omarchy", "agent", "--local-model", target]
}

if (typeof module !== "undefined") {
  module.exports = {
    expandAccounts: expandAccounts,
    formatModelSpecs: formatModelSpecs,
    localModelStatus: localModelStatus,
    buildLocalModelRows: buildLocalModelRows,
    needsReauth: needsReauth,
    reauthCommand: reauthCommand,
    launchAgentCommand: launchAgentCommand,
    launchLocalModelCommand: launchLocalModelCommand
  }
}
