// Wi-Fi: the networks in range, scanning, joining, leaving and forgetting them,
// and the passphrase prompt. One action runs at a time. The host supplies the
// radio, says when the panel is open, and draws and navigates the rows.
pragma ComponentBehavior: Bound
import QtQml
import QtQuick
import Quickshell.Io
import Quickshell.Networking
import "Model.js" as Model

Item {
  id: root
  visible: false

  // The Wi-Fi device to drive, or null.
  property var device: null
  // Whether the panel is open. The host's open handler sets it before
  // refreshing or stopping a scan: a binding could still hold the old value
  // there, and the scan would not start or the scanner not be released.
  property bool active: false

  // Raw WifiNetwork objects from device, or [] when there's no device.
  readonly property var networkObjects: device && device.networks ? device.networks.values : []
  // The currently connected Wi-Fi network, or null.
  readonly property var connectedNetwork: findConnectedNetwork()
  // Plain-object snapshots of networkObjects for the row list, sorted for display.
  property var networks: []
  // Whether a Wi-Fi scan triggered by this panel is in flight.
  property bool scanning: false
  // Whether a Wi-Fi device is present to scan and connect with.
  property bool available: false
  // Per-row in-flight state. `actionSsid` flips on for the row whose action
  // is currently running so it can render "Connecting…" / "Disconnecting…" /
  // "Forgetting…". `passwordSsid` is the row currently expanded into
  // password-entry mode; we keep it open across refresh cycles so a slow scan
  // doesn't collapse the input the user is typing into. Rows must gate
  // comparisons on the matching `*Kind`/`*Reason` being non-empty so a
  // hidden-SSID row (ssid == "") doesn't collide with the "" defaults.
  property string actionSsid: ""
  // Which action is running, or "" when idle.
  property string actionKind: ""  // "connect" | "disconnect" | "forget"
  // The SSID the last action failed for, until cleared.
  property string failureSsid: ""
  // Human-readable reason the last action failed, until cleared.
  property string failureReason: ""
  // The SSID whose row is expanded into the passphrase prompt, or "".
  property string passwordSsid: ""
  // The passphrase text currently typed into the inline prompt.
  property string passwordText: ""
  // The 802.1X identity text typed into the inline prompt (enterprise networks).
  property string identityText: ""
  // ConnectionFailReason values as a plain object, so Model.js helpers stay
  // pure JS and Node-testable.
  readonly property var connectionFailReasons: ({
      NoSecrets: ConnectionFailReason.NoSecrets,
      WifiAuthTimeout: ConnectionFailReason.WifiAuthTimeout,
      WifiNetworkLost: ConnectionFailReason.WifiNetworkLost,
      WifiClientDisconnected: ConnectionFailReason.WifiClientDisconnected,
      WifiClientFailed: ConnectionFailReason.WifiClientFailed
    })
  // True while any wifi action is mid-flight. Rows
  // disable themselves on this so clicks on the other rows don't silently
  // no-op against runNetworkAction's serialized guard.
  readonly property bool busy: actionKind !== ""
  // scannerEnabled lives on the shared WifiDevice, which has no reference
  // counting, and a bar widget is instantiated once per monitor. Tracking the
  // device this instance turned scanning on for keeps the release correct when
  // the panel closes, the device is replaced, or the widget is destroyed,
  // without a closed instance ever claiming the scanner.
  property var scannerDevice: null

  // SSID -> {text, failed, busy} for every Wi-Fi row (NetworkDropdown.wifiStatus).
  readonly property var statusView: {
    var out = {}
    for (let i = 0; i < networks.length; i++) {
      let net = networks[i]
      if (net)
        out[net.ssid] = statusFor(net)
    }
    return out
  }

  // The passphrase prompt (NetworkDropdown.prompt); ssid "" while closed.
  readonly property var promptView: {
    var net = passwordSsid !== "" ? networks[indexForSsid(passwordSsid)] : null
    return {
      ssid: passwordSsid,
      enterprise: !!net && isEnterpriseSecurity(net.security),
      busy: passwordSsid !== "" && actionKind !== "" && actionSsid === passwordSsid,
      failed: passwordSsid !== "" && failureReason !== "" && failureSsid === passwordSsid,
      passphrase: passwordText,
      identity: identityText
    }
  }

  // The host should read everything again: an action ended.
  signal refreshRequested

  Component.onDestruction: {
    if (scannerDevice)
      scannerDevice.scannerEnabled = false
  }

  onDeviceChanged: {
    setScannerEnabled(true)
    syncNetworks()
  }

  onNetworkObjectsChanged: syncNetworks()

  // A closed prompt keeps nothing that was typed.
  onPasswordSsidChanged: {
    if (passwordSsid === "" && active)
      passwordText = ""
  }

  // Lists what is in range, with a fresh scan when SCANWIFI. A closed panel
  // has no nearby-network list to fill, and this also runs after actions,
  // timeouts and construction, so it scans only while active.
  function refresh(scanWifi) {
    if (active && device) {
      if (scanWifi) {
        scanning = true
        setScannerEnabled(false)
        scanRestart.start()
      } else {
        setScannerEnabled(true)
      }
    }
    syncNetworks()
  }

  // Drops a restart armed by this open and releases the scanner: without it
  // a close/reopen inside the 100ms window reuses the running timer and
  // re-enables the scanner almost immediately, undoing the deferral #6605
  // restored.
  function stopScan() {
    scanRestart.stop()
    setScannerEnabled(false)
  }

  // Clears the inline passphrase prompt's state.
  function cancelPasswordPrompt() {
    passwordSsid = ""
    passwordText = ""
    identityText = ""
  }

  // What choosing the row NET does (stock's NetworkRow semantics): connected
  // disconnects, secured and unknown opens the prompt, anything else
  // connects. Only a row that still resolves is acted on: disconnect() falls
  // back to connectedNetwork when handed null, so a row left stale by
  // scan churn would otherwise tear down whatever is connected now instead.
  function activate(net) {
    if (net.connected)
      disconnectRow(net.ssid)
    else if (requiresCredentials(net.security) && !net.known)
      openPasswordPrompt(net.ssid)
    else
      connectDirectly(net.ssid)
  }

  // Turns the Wi-Fi scanner on or off for whichever device this panel owns scanning for.
  function setScannerEnabled(enabled) {
    var nextDevice = active ? device : null

    if (scannerDevice && scannerDevice !== nextDevice)
      scannerDevice.scannerEnabled = false

    scannerDevice = nextDevice

    if (scannerDevice)
      scannerDevice.scannerEnabled = enabled
  }

  // Whether net can be forgotten, delegating to Model.js.
  function canForgetNetwork(net) {
    return Model.canForgetNetwork(net)
  }

  // Whether net is connected and not an enterprise (802.1X) network, so it can be shared via QR.
  function canShareNetwork(net) {
    if (!net || !net.connected)
      return false
    return net.security !== WifiSecurityType.Wpa2Eap && net.security !== WifiSecurityType.WpaEap
  }

  // The Wi-Fi network object NetworkManager reports as connected, or null.
  function findConnectedNetwork() {
    var objects = networkObjects || []
    for (let i = 0; i < objects.length; i++) {
      if (objects[i] && objects[i].connected)
        return objects[i]
    }
    return null
  }

  // Rebuilds networks from the live WifiNetwork objects.
  function syncNetworks() {
    var nets = []
    var objects = networkObjects || []

    for (let i = 0; i < objects.length; i++) {
      let network = objects[i]
      if (!network)
        continue
      checkActionCompletion(network)
      let row = Model.wifiRow(network)
      if (row)
        nets.push(row)
    }
    networks = Model.sortWifiRows(nets)
    available = !!device
    scanning = false
  }

  // Whether security needs a passphrase, delegating to Model.js.
  function requiresCredentials(security) {
    return Model.requiresCredentials(security, WifiSecurityType.Open, WifiSecurityType.Owe)
  }

  // Whether SECURITY is 802.1X (WPA/WPA2-EAP), stock's isEnterprise.
  function isEnterpriseSecurity(security) {
    return security === WifiSecurityType.Wpa2Eap || security === WifiSecurityType.WpaEap
  }

  // Expands ssid's row into the inline passphrase prompt.
  function openPasswordPrompt(ssid) {
    if (passwordSsid !== ssid) {
      passwordText = ""
      identityText = ""
    }
    passwordSsid = ssid
  }

  // The live WifiNetwork object for ssid, or null.
  function networkForSsid(ssid) {
    var objects = networkObjects || []
    for (let i = 0; i < objects.length; i++) {
      if (objects[i] && objects[i].name === ssid)
        return objects[i]
    }
    return null
  }

  // Index into networks for ssid, or -1.
  function indexForSsid(ssid) {
    for (let i = 0; i < networks.length; i++) {
      if (networks[i] && networks[i].ssid === ssid)
        return i
    }
    return -1
  }

  // Starts a tracked Wi-Fi action (connect/disconnect/forget) with a timeout safety net.
  function runNetworkAction(kind, network, callback) {
    if (actionKind !== "" || !network)
      return
    var ssid = network.name || ""
    actionSsid = ssid
    actionKind = kind
    failureSsid = ""
    failureReason = ""
    callback(network)
    // Safety net: if onExited never fires (process death, signal handler
    // throws, etc.), clear the busy state so the row doesn't get stuck on
    // "Connecting…" / "Disconnecting…" forever.
    actionTimeout.restart()
  }

  // Clears in-flight action state once it completes.
  function clearNetworkAction() {
    actionTimeout.stop()
    if (actionKind === "connect")
      passwordSsid = ""
    failureSsid = ""
    failureReason = ""
    actionSsid = ""
    actionKind = ""
    refreshRequested()
  }

  // Records a failed action's reason so the row can show it.
  function failNetworkAction(network, reason) {
    if (!network || actionKind === "" || actionSsid !== (network.name || ""))
      return
    actionTimeout.stop()
    failureSsid = actionSsid
    failureReason = networkFailureReason(reason, requiresCredentials(network.security))
    actionSsid = ""
    actionKind = ""
    refreshRequested()
  }

  // Human-readable failure reason for a ConnectionFailReason, delegating to Model.js.
  function networkFailureReason(reason, needsCredentials) {
    return Model.networkFailureReason(reason, needsCredentials, connectionFailReasons)
  }

  // Whether a failure should reopen the passphrase prompt, delegating to Model.js.
  function shouldRepromptPassphrase(reason, needsCredentials) {
    return Model.shouldRepromptPassphrase(reason, needsCredentials, connectionFailReasons)
  }

  // Clears the in-flight action once network reflects its outcome.
  function checkActionCompletion(network) {
    if (!network || actionKind === "" || actionSsid !== (network.name || ""))
      return
    if (actionKind === "connect" && network.connected)
      clearNetworkAction()
    else if (actionKind === "disconnect" && !network.connected && !network.stateChanging)
      clearNetworkAction()
    else if (actionKind === "forget" && !network.known && !network.stateChanging)
      clearNetworkAction()
  }

  // Connects to ssid without a passphrase.
  function connectDirectly(ssid) {
    runNetworkAction("connect", networkForSsid(ssid), function (network) {
      network.connect()
    })
  }

  // Connects to ssid using a PSK passphrase.
  function connectWithPassphrase(ssid, passphrase) {
    runNetworkAction("connect", networkForSsid(ssid), function (network) {
      network.connectWithPsk(passphrase)
    })
  }

  // Connects to ssid using 802.1X identity/passphrase credentials.
  function connectEnterprise(ssid, identity, passphrase) {
    runNetworkAction("connect", networkForSsid(ssid), function (network) {
      enterpriseConnect.secret = passphrase
      enterpriseConnect.command = ["bash", "-c", Model.enterpriseConnectScript, "nmcli-eap", ssid, identity]
      enterpriseConnect.running = true
    })
  }

  // Disconnects network, or the currently connected network when network is null.
  function disconnect(network) {
    runNetworkAction("disconnect", network || connectedNetwork, function (net) {
      net.disconnect()
    })
  }

  // Disconnect from a row's SSID. Rows are primitive snapshots that can outlive
  // their WifiNetwork, and disconnect()'s null fallback targets whatever is
  // connected now, so a stale row must do nothing rather than hit an unrelated
  // network. Callers that mean "drop the current connection" call disconnect().
  function disconnectRow(ssid) {
    var network = networkForSsid(ssid)
    if (network)
      disconnect(network)
  }

  // Forgets net's saved connection.
  function forget(net) {
    runNetworkAction("forget", net ? networkForSsid(net.ssid) : null, function (network) {
      network.forget()
    })
  }

  // Connects the prompt's network with what was typed: stock's row
  // submitCredentials, moved to the root since the row is a pure view now.
  function submitCredentials() {
    var net = networks[indexForSsid(passwordSsid)]
    if (!net || passwordSsid === "" || busy || passwordText.length === 0)
      return
    if (!isEnterpriseSecurity(net.security)) {
      connectWithPassphrase(net.ssid, passwordText)
      return
    }
    if (identityText.length > 0)
      connectEnterprise(net.ssid, identityText, passwordText)
  }

  // A Wi-Fi row's status, stock's NetworkRow statusText / isBusy / isFailed
  // keyed by SSID.
  function statusFor(net) {
    var ssid = net ? net.ssid : ""
    var isBusy = actionKind !== "" && actionSsid === ssid
    var isFailed = failureReason !== "" && failureSsid === ssid
    var isPasswordOpen = passwordSsid !== "" && passwordSsid === ssid
    var text = ""
    if (!net || isPasswordOpen)
      text = ""
    else if (isBusy && actionKind === "connect")
      text = "Connecting…"
    else if (isBusy && actionKind === "disconnect")
      text = "Disconnecting…"
    else if (isBusy && actionKind === "forget")
      text = "Forgetting…"
    else if (isFailed)
      text = failureReason || "Failed"
    else if (net.connected)
      text = "Connected"
    return {
      text: text,
      failed: isFailed,
      busy: isBusy
    }
  }

  Timer {
    id: scanRestart
    interval: 100
    repeat: false
    onTriggered: {
      if (root.active && root.device) {
        root.setScannerEnabled(true)
        scanDone.start()
      }
    }
  }

  Timer {
    id: scanDone
    interval: 1500
    repeat: false
    onTriggered: root.syncNetworks()
  }

  // Creates and activates the 802.1X profile (see Model.enterpriseConnectScript).
  // The password goes over stdin, never argv.
  Process {
    id: enterpriseConnect
    property string secret: ""
    stdinEnabled: true
    onStarted: {
      write(secret + "\n")
      secret = ""
    }
  }

  Timer {
    id: actionTimeout
    // Must outlast NetworkManager's 25s supplicant timeout: a wrong saved
    // PSK fails with WifiAuthTimeout at ~25s, and that failure has to land
    // while the action is still tracked to show "Wrong password" and reopen
    // the passphrase prompt.
    interval: 30000
    repeat: false
    onTriggered: {
      if (!root.actionKind)
        return
      var reason
      if (root.actionKind === "connect")
        reason = "Timed out connecting"
      else if (root.actionKind === "disconnect")
        reason = "Timed out disconnecting"
      else
        reason = "Timed out forgetting"
      root.failureSsid = root.actionSsid
      root.failureReason = reason
      root.actionSsid = ""
      root.actionKind = ""
      root.refreshRequested()
    }
  }

  // Stock's per-row NetworkManager hooks, moved out of the stock row (the
  // Aranea rows are pure views): a failed connect from this panel reports
  // its reason and may reopen the prompt; state changes complete actions.
  Instantiator {
    model: root.networks
    delegate: Connections {
      required property var modelData
      target: root.networkForSsid(modelData.ssid)
      function onConnectionFailed(reason) {
        // Background auto-connect retries fire this too; only reprompt for
        // the connect started from this panel. Checked before
        // failNetworkAction, which clears the action state.
        var ours = root.actionKind === "connect" && root.actionSsid === (modelData.ssid || "")
        root.failNetworkAction(root.networkForSsid(modelData.ssid), reason)
        if (ours && root.shouldRepromptPassphrase(reason, root.requiresCredentials(modelData.security)))
          root.openPasswordPrompt(modelData.ssid)
      }
      function onConnectedChanged() {
        root.checkActionCompletion(root.networkForSsid(modelData.ssid))
      }
      function onKnownChanged() {
        root.checkActionCompletion(root.networkForSsid(modelData.ssid))
      }
      function onStateChangingChanged() {
        root.checkActionCompletion(root.networkForSsid(modelData.ssid))
      }
    }
  }

  // Stock's row failureTimer: "Wrong password" shows for 2 s on the open
  // prompt, then the fields come back (and the passphrase takes focus).
  Timer {
    interval: 2000
    running: root.failureReason !== "" && root.passwordSsid !== "" && root.failureSsid === root.passwordSsid
    onTriggered: {
      root.failureSsid = ""
      root.failureReason = ""
    }
  }
}
