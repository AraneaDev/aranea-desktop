// NetworkManager's devices, saved profiles and VPNs, polled while the panel is
// open, plus forgetting a saved profile. The host supplies polling and turns
// this into rows.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "NetworkLogic.js" as NetworkLogic
import "../araneadev.shared/VpnApps.js" as VpnApps
import "../araneadev.shared" as Aranea

Item {
  id: root
  visible: false

  // Read every 4 s, and once on open, while the panel is open.
  property bool pollingEnabled: false

  // NetworkManager devices from the extras poll (NetworkLogic.parseDevices).
  property var devices: []
  // NetworkManager connection profiles from the extras poll
  // (NetworkLogic.parseConnections).
  property var connections: []
  // Interface name -> IPv4 address from the extras poll (NetworkLogic.parseAddrs).
  property var addresses: ({})
  // The same extras poll's `ip -j -4 -br addr` links, parsed for own-app VPN
  // detection (NetworkLogic.parseLinks, VpnApps.appState/appInterface).
  property var links: []
  // The parsed own-app VPN config: {apps, profiles} (VpnApps.parseAppsConfig).
  // Network only reads apps' name/label/detect for the status line; VPN
  // control (profiles, connect/disconnect) lives in araneadev.vpn.
  property var vpnAppsConfig: ({
      apps: [],
      profiles: {}
    })
  // The last apps-file error warned about, so each distinct one warns once.
  property string vpnAppsError: ""
  // Saved Wi-Fi profile uuid -> SSID, read on open and after a saved forget.
  property var ssidByUuid: ({})
  // Whether the next extras result should be followed by an SSID lookup.
  property bool ssidLookupPending: false
  // The Saved profile a forget is running for, until the next extras read
  // that started after it finished; "" otherwise.
  property string forgettingUuid: ""
  // The Saved profile whose last forget failed, for savedForgetFailedTimer's
  // 4 s ("Couldn't forget"), or "".
  property string forgetFailedUuid: ""
  // Whether another extras read was asked for while one ran.
  property bool extrasDirty: false

  // Applies the own-app VPN config file's text, or null when it's missing
  // (no apps). A file with any error is ignored as a whole
  // (VpnApps.appsToApply) and warns once per distinct error, as
  // araneadev.vpn does, so both panels read the same file the same way.
  function applyVpnAppsText(text) {
    var parsed = text === null ? null : VpnApps.parseAppsConfig(text)
    var error = parsed ? parsed.error : ""
    if (error !== "" && error !== vpnAppsError)
      console.warn("aranea network: ignoring " + Aranea.RuntimePaths.vpnAppsPath + ": " + error)
    vpnAppsError = error
    vpnAppsConfig = VpnApps.appsToApply(parsed)
  }

  // Starts the extras poll (devices, profiles, addresses), or marks it
  // dirty when one is running so it reads again afterwards.
  function runExtras() {
    if (extrasProc.running) {
      extrasDirty = true
    } else {
      // A read starting now covers every request so far.
      extrasDirty = false
      extrasProc.running = true
    }
  }

  // Applies the extras poll's output. Anything unparsable leaves empty
  // values; unchanged values aren't reassigned, so a quiet poll rebuilds
  // nothing.
  function updateExtras(raw) {
    var nextDevices = []
    var nextConnections = []
    var nextAddresses = {}
    var nextLinks = []
    try {
      let parts = NetworkLogic.splitSections(raw)
      nextDevices = NetworkLogic.parseDevices(parts[0])
      nextConnections = NetworkLogic.parseConnections(parts[1])
      nextAddresses = NetworkLogic.parseAddrs(parts[2])
      nextLinks = NetworkLogic.parseLinks(parts[2])
    } catch (e) {
      nextDevices = []
      nextConnections = []
      nextAddresses = {}
      nextLinks = []
    }
    if (JSON.stringify(nextDevices) !== JSON.stringify(devices))
      devices = nextDevices
    if (JSON.stringify(nextConnections) !== JSON.stringify(connections))
      connections = nextConnections
    if (JSON.stringify(nextAddresses) !== JSON.stringify(addresses))
      addresses = nextAddresses
    if (JSON.stringify(nextLinks) !== JSON.stringify(links))
      links = nextLinks
    // A read that ran while a forget landed may predate it: read again,
    // and settle the forget and the SSID lookup only on a fresh read.
    var follow = NetworkLogic.extrasFollowUp(extrasDirty, savedForgetProc.running)
    extrasDirty = false
    if (follow.settle) {
      forgettingUuid = ""
      if (ssidLookupPending) {
        ssidLookupPending = false
        runSsidLookup()
      }
    }
    if (follow.rerun)
      extrasRerun.restart()
  }

  // Reads each saved Wi-Fi profile's SSID (its name can differ from it).
  function runSsidLookup() {
    if (ssidProc.running)
      return
    var uuids = []
    for (let i = 0; i < connections.length; i++) {
      let c = connections[i]
      if (c && c.type === "802-11-wireless" && c.uuid)
        uuids.push(c.uuid)
    }
    if (uuids.length === 0) {
      ssidByUuid = ({})
      return
    }
    // One line per uuid even when nmcli fails (an empty SSID, which
    // parseSsids skips), so a failure never glues two profiles together.
    ssidProc.command = ["bash", "-c", "for u; do printf '%s\\t%s\\n' \"$u\" \"$(nmcli -g 802-11-wireless.ssid connection show uuid \"$u\" 2>/dev/null)\"; done", "_"].concat(uuids)
    ssidProc.running = true
  }

  // Asks the next read to look the saved networks' SSIDs up again.
  function readSsids() {
    ssidLookupPending = true
  }

  // Deletes the saved Wi-Fi profile UUID, one at a time; it counts as being
  // forgotten until the next read settles it.
  function forget(uuid) {
    if (!uuid || savedForgetProc.running || forgettingUuid === uuid)
      return
    savedForgetFailedTimer.stop()
    forgetFailedUuid = ""
    forgettingUuid = uuid
    savedForgetProc.command = ["nmcli", "connection", "delete", "uuid", uuid]
    savedForgetProc.running = true
  }

  // Devices, connection profiles and IPv4 addresses in one shot, for the
  // Interfaces, VPN and Saved sections. Prints nothing without nmcli. A
  // request that arrived after the output was applied (a forget finishing
  // before the exit) only marked it dirty: the exit reads again.
  // qmllint disable signal-handler-parameters
  Process {
    id: extrasProc
    command: ["bash", "-c", "command -v nmcli >/dev/null 2>&1 || exit 0; nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device; echo ---; nmcli -t -f NAME,UUID,TYPE,DEVICE,ACTIVE,TIMESTAMP,STATE connection show; echo ---; ip -j -4 -br addr"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateExtras(text)
    }
    onExited: {
      if (NetworkLogic.extrasExitFollowUp(root.extrasDirty))
        extrasRerun.restart()
    }
  }
  // qmllint enable signal-handler-parameters

  // Re-reads the extras once the read that was running when another was
  // asked for has finished (see updateExtras).
  Timer {
    id: extrasRerun
    interval: 50
    onTriggered: {
      if (extrasProc.running)
        restart()
      else
        root.runExtras()
    }
  }

  // Polls extrasProc every 4 s while open (and once on open).
  Timer {
    interval: 4000
    repeat: true
    triggeredOnStart: true
    running: root.pollingEnabled
    onTriggered: root.runExtras()
  }

  // Each saved Wi-Fi profile's SSID, as "uuid<TAB>ssid" lines.
  Process {
    id: ssidProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.ssidByUuid = NetworkLogic.parseSsids(text)
    }
  }

  // The optional own-app VPN config file, read only for the status line
  // (the panel's vpnLine); a missing file reads as no apps. The directory is
  // watched too, since a FileView can't watch a file that doesn't exist yet
  // (araneadev.vpn does the same).
  FileView {
    id: vpnAppsFile
    path: Aranea.RuntimePaths.vpnAppsPath
    watchChanges: true
    printErrors: false
    onLoaded: root.applyVpnAppsText(vpnAppsFile.text())
    onLoadFailed: root.applyVpnAppsText(null)
    onFileChanged: vpnAppsFile.reload()
  }

  FileView {
    path: Aranea.RuntimePaths.araneaConfigRoot
    watchChanges: true
    printErrors: false
    onFileChanged: vpnAppsFile.reload()
  }

  // Deletes a saved Wi-Fi profile, then re-reads profiles and SSIDs; a read
  // already running is followed by a fresh one (runExtras, extrasDirty). A
  // failed delete reads "Couldn't forget" on its row for 4 s.
  // qmllint disable signal-handler-parameters
  Process {
    id: savedForgetProc
    onExited: function (exitCode) {
      if (exitCode !== 0) {
        root.forgetFailedUuid = root.forgettingUuid
        root.forgettingUuid = ""
        savedForgetFailedTimer.restart()
      }
      root.ssidLookupPending = true
      root.runExtras()
    }
  }
  // qmllint enable signal-handler-parameters

  // Clears a Saved forget failure after 4 s.
  Timer {
    id: savedForgetFailedTimer
    interval: 4000
    onTriggered: root.forgetFailedUuid = ""
  }
}
