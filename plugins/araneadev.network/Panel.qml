// Aranea Network (araneadev.network, cloned from omarchy.network): the bar
// Wi-Fi/Ethernet icon and its dropdown. Stock logic (connection details,
// throughput/ping polling, Wi-Fi scanning and actions, DNS and band
// selection, the cursor model and IPC), plus the extras (link history,
// interfaces, saved profiles, a VPN status line); the Aranea view,
// NetworkDropdown replaces the stock view; the VPN page hosts araneadev.vpn's
// existing controller and pure view inside this same popup.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model
import "NetworkLogic.js" as NetworkLogic
import "../araneadev.shared/ShowcaseLogic.js" as Showcase
import "../araneadev.shared/StraylightLogic.js" as Straylight
import "../araneadev.shared/CursorLogic.js" as CursorLogic
import "../araneadev.shared/VpnApps.js" as VpnApps
import "../araneadev.shared" as Aranea

Panel {
  id: root
  moduleName: "omarchy.network"
  ipcTarget: "omarchy.network"
  // manageIpc: false so this panel can own the single IpcHandler the target
  // permits — needed for the toggleNetwork method below.
  manageIpc: false

  // VPN shares this panel's window, while its existing controller owns tunnels.
  property string activePage: "network"
  // Existing VPN state and actions, dynamically loaded from its plugin.
  readonly property var vpnController: vpnRuntime.item
  // True only for a usable, selected VPN page.
  readonly property bool vpnPageActive: activePage === "vpn" && vpnController !== null
  // Bluetooth uses its original discovery and device-action controller.
  readonly property var bluetoothController: bluetoothRuntime.item
  // True only for a usable, selected Bluetooth page.
  readonly property bool bluetoothPageActive: activePage === "bluetooth" && bluetoothController !== null
  // Start discovery only on the selected Bluetooth page; close settles it.
  function syncBluetoothPage() {
    if (!root.bluetoothController)
      return
    if (root.opened && root.activePage === "bluetooth")
      root.bluetoothController.controller.show()
    else
      root.bluetoothController.controller.hide()
  }
  // Keep VPN sampling and credential lifecycle aligned with the visible page.
  function syncVpnPage() {
    if (!root.vpnController)
      return
    if (root.opened && root.activePage === "vpn")
      root.vpnController.controller.show()
    else
      root.vpnController.controller.hide()
  }
  // Select a page, discarding unsubmitted Wi-Fi input and stale pointer samples.
  function selectPage(page) {
    if (page === "vpn" && !root.vpnController)
      return
    if (page === "bluetooth" && !root.bluetoothController)
      return
    root.activePage = page === "vpn" || page === "bluetooth" ? page : "network"
    root.keyboardCursor = false
    wireless.cancelPasswordPrompt()
    dropdown.disarmPointer()
    if (root.vpnController)
      root.vpnController.disarmPointer()
    if (root.bluetoothController)
      root.bluetoothController.disarmPointer()
  }
  onActivePageChanged: {
    root.syncVpnPage()
    root.syncBluetoothPage()
  }

  // Dynamic loading keeps Network usable when the optional VPN plugin is absent.
  Loader {
    id: vpnRuntime
    visible: false
    Component.onCompleted: setSource(Qt.resolvedUrl("../araneadev.vpn/Panel.qml"), {
      embedded: true,
      embeddingHost: root
    })
    readonly property var loadedItem: item
    onLoaded: {
      loadedItem.bar = Qt.binding(function () {
        return root.bar
      })
      loadedItem.hostedDropdown = Qt.binding(function () {
        return vpnPage.item
      })
      root.syncVpnPage()
    }
  }

  // Optional Bluetooth plugin follows the same controller/view split as VPN.
  Loader {
    id: bluetoothRuntime
    visible: false
    Component.onCompleted: setSource(Qt.resolvedUrl("../araneadev.bluetooth/Panel.qml"), {
      embedded: true,
      embeddingHost: root
    })
    readonly property var loadedItem: item
    onLoaded: {
      loadedItem.bar = Qt.binding(function () {
        return root.bar
      })
      loadedItem.hostedDropdown = Qt.binding(function () {
        return bluetoothPage.item
      })
      root.syncBluetoothPage()
    }
  }

  // Centralized close so callers can't forget to drop the passphrase prompt.
  function close() {
    root.controller.hide()
    wireless.cancelPasswordPrompt()
  }

  // Live connection details from `ip` / /sys / iw.
  property alias info: telemetry.info

  // Throughput tracking. Rates are computed as deltas between successive
  // `omarchy-network-status --verbose` samples (~1.5s apart via detailsPoll).
  // We hold "prev" alongside a timestamp so the first sample after open or
  // after an interface switch doesn't manufacture a spike.
  property alias prevRxBytes: telemetry.prevRxBytes
  // Bytes sent as of the last sample.
  property alias prevTxBytes: telemetry.prevTxBytes
  // Wall-clock time of the last sample, in seconds.
  property alias prevSampleTime: telemetry.prevSampleTime
  // Interface the last sample was taken on; a change resets the rate calc.
  property alias prevIface: telemetry.prevIface
  // Download rate in bytes/sec, derived from the last two samples.
  property alias downloadRate: telemetry.downloadRate
  // Upload rate in bytes/sec, derived from the last two samples.
  property alias uploadRate: telemetry.uploadRate
  // Interface the ping history was sampled on; a change resets the window.
  property alias pingIface: telemetry.pingIface
  // Recent router ping samples, newest last, windowed to pingHistoryWindow.
  property alias routerPingSamples: telemetry.routerPingSamples
  // Recent internet ping samples, newest last, windowed to pingHistoryWindow.
  property alias internetPingSamples: telemetry.internetPingSamples
  // Rolling average router ping latency in ms, or -1 before enough samples.
  property alias routerPingLatency: telemetry.routerPingLatency
  // Rolling average internet ping latency in ms, or -1 before enough samples.
  property alias internetPingLatency: telemetry.internetPingLatency
  // Percentage of the recent internet ping samples that were lost.
  property alias internetPingPacketLoss: telemetry.internetPingPacketLoss
  // How many ping samples routerPingSamples/internetPingSamples retain.
  readonly property int pingHistoryWindow: telemetry.pingHistoryWindow
  // How many of the most recent samples the rolling average is taken over.
  readonly property int pingAverageWindow: telemetry.pingAverageWindow
  // Whether there is at least one internet ping sample to report on.
  readonly property bool hasInternetPing: telemetry.hasInternetPing
  // Every stat row stays mounted whether or not there is data behind it, so a
  // sample arriving late never reflows the grid. This says whether the numbers
  // are real yet or the row should read "--".
  readonly property bool hasTransferStats: telemetry.hasTransferStats
  // Index into connectionPhrases for the rotating status phrase.
  property int connectionPhraseIndex: 0
  // Phrases that rotate through the header caption while connected.
  readonly property var connectionPhrases: ["Wiring bits", "Handling packets", "Sorting frames", "Hauling bytes", "Routing crumbs", "Counting collisions", "Bending light",]
  // The current rotating status phrase, derived from connectionPhraseIndex.
  readonly property string connectionPhrase: connectionPhrases[connectionPhraseIndex % connectionPhrases.length]
  // Whether the active Quickshell.Networking backend is NetworkManager.
  readonly property bool networkManagerAvailable: Networking.backend === NetworkBackendType.NetworkManager
  // NM owns connectivity checks; never infer a portal from untrusted headers.
  readonly property bool connectivityChecksEnabled: networkManagerAvailable && Networking.canCheckConnectivity && Networking.connectivityCheckEnabled
  // Normalized reachability for sign-in and Internet probe presentation.
  readonly property string connectivity: Model.connectivityState(kind, Networking.connectivity, {
    Portal: NetworkConnectivity.Portal,
    Limited: NetworkConnectivity.Limited,
    Full: NetworkConnectivity.Full,
    None: NetworkConnectivity.None
  }, connectivityChecksEnabled, telemetry.portalIface)
  // Whether NetworkManager reports full Internet access, which ends a portal.
  readonly property bool nativeFull: Networking.connectivity === NetworkConnectivity.Full
  onNativeFullChanged: telemetry.invalidatePortal()
  onConnectivityChecksEnabledChanged: telemetry.invalidatePortal()
  // Names of the connected links; a portal belongs to one set of links only.
  readonly property string connectedLinksKey: networkDevices.filter(function (device) {
    return device && device.connected && device.name
  }).map(function (device) {
    return device.name
  }).sort().join(",")
  onConnectedLinksKeyChanged: telemetry.invalidatePortal()
  // A fixed helper opens the browser only after an explicit sign-in action.
  readonly property bool hasCaptivePortal: connectivity === "portal"

  // Launch sign-in only on an explicit action while a portal is present.
  function openCaptivePortal() {
    if (root.hasCaptivePortal)
      Quickshell.execDetached(["omarchy-network-captive-portal", Model.captivePortalUrl])
  }

  // All network devices NetworkManager reports, or [] before it's ready.
  property var networkDevices: Networking.devices ? Networking.devices.values : []
  // The Wi-Fi device to drive, preferring one that's actually connected.
  readonly property var wifiDevice: NetworkLogic.preferredDevice(networkDevices, DeviceType.Wifi)
  // The networks in range, as rows (NetworkWifi.networks).
  property alias wifiNetworks: wireless.networks
  // The SSID the passphrase prompt is open for, or "".
  property alias passwordSsid: wireless.passwordSsid
  // The passphrase typed into the prompt.
  property alias passwordText: wireless.passwordText
  // The passphrase prompt, as the view draws it.
  property alias promptView: wireless.promptView
  // SSID -> {text, failed, busy} for every Wi-Fi row.
  property alias wifiStatusView: wireless.statusView
  // What dnsBand has in force or in flight.
  property alias dnsProvider: dnsBand.dnsProvider
  // The DNS provider being set, or "".
  property alias pendingDnsProvider: dnsBand.pendingDnsProvider
  // The DNS provider shown chosen.
  property alias selectedDnsProvider: dnsBand.selectedDnsProvider
  // The bands to choose from.
  property alias bandAvailable: dnsBand.bandAvailable
  // The band being pinned, or "".
  property alias pendingBand: dnsBand.pendingBand

  // Index into `wifiNetworks` for keyboard navigation. -1 = no selection.
  property int selectedIndex: -1
  // Whether the forget/action affordance on the selected row has keyboard focus.
  property bool wifiActionFocused: false
  // Whether keyboard/mouse navigation has placed a cursor anywhere yet.
  property bool cursorActive: false

  // Keyboard focus zone for the panel. j/k crosses row boundaries:
  // header actions ⇄ band ⇄ DNS row ⇄ Wi-Fi networks. h/l move
  // within header actions, band pills, or DNS providers.
  property string focusSection: "dns"  // "header" | "band" | "dns" | "wifi"
  // Index into the header action row (QR / speed test / Wi-Fi toggle) for keyboard nav.
  property int headerIndex: 0
  // Whether there's a connected Wi-Fi network to disconnect from.
  readonly property bool canDisconnect: !!wireless.connectedNetwork
  // Kept for stock parity; the disconnect action lives on the row, not the header.
  readonly property bool headerHasDisconnect: false
  // Whether the connected Wi-Fi network can be shared via QR code.
  readonly property bool canShareWifi: info.type === "wifi" && wireless.canShareNetwork(wireless.connectedNetwork)
  // The hero switch is the Wi-Fi radio, so it only exists when there is a
  // radio to switch. On a wired box it would otherwise sit there reading
  // "off" beside a perfectly live Ethernet connection.
  readonly property bool canToggleWifi: networkManagerAvailable && wireless.available
  // Header action slot for the QR button, or -1 when it isn't shown.
  readonly property int qrHeaderIndex: canShareWifi ? 0 : -1
  // Header action slot for the speed test button, or -1 when it isn't shown.
  readonly property int speedHeaderIndex: canRunSpeedTest ? (canShareWifi ? 1 : 0) : -1
  // Header action slot for the Wi-Fi power switch, or -1 when it isn't shown.
  readonly property int toggleHeaderIndex: canToggleWifi ? (canShareWifi ? 1 : 0) + (canRunSpeedTest ? 1 : 0) : -1
  // Sign-in follows the existing header controls in keyboard order.
  readonly property int portalHeaderIndex: hasCaptivePortal ? (canShareWifi ? 1 : 0) + (canRunSpeedTest ? 1 : 0) + (canToggleWifi ? 1 : 0) : -1
  // How many header actions are currently shown.
  readonly property int headerActionCount: (canShareWifi ? 1 : 0) + (canRunSpeedTest ? 1 : 0) + (canToggleWifi ? 1 : 0) + (hasCaptivePortal ? 1 : 0)
  // Whether the keyboard cursor is on the QR header action.
  readonly property bool qrHeaderHasCursor: cursorActive && focusSection === "header" && headerIndex === qrHeaderIndex
  // Whether the keyboard cursor is on the speed test header action.
  readonly property bool speedHeaderHasCursor: cursorActive && focusSection === "header" && headerIndex === speedHeaderIndex
  // Whether the keyboard cursor is on the Wi-Fi power header action.
  readonly property bool toggleHeaderHasCursor: cursorActive && focusSection === "header" && headerIndex === toggleHeaderIndex
  // Tooltip text for the Wi-Fi power switch.
  readonly property string toggleHint: Networking.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
  // The selectable DNS provider options, in display order.
  readonly property var dnsProviders: ["DHCP", "Cloudflare", "Google", "Custom"]
  // Index into dnsProviders for keyboard nav.
  property int dnsIndex: 0
  // ["2.4", "5", ...], or empty when there is nothing to choose between.
  // Wi-Fi only: on Ethernet the band of a secondary radio is not what the
  // panel is describing.
  // `bandBusy` keeps the section mounted across the reconnect a band change
  // causes: `kind` stops being "wifi" for a second or two in the middle of it,
  // and without this the whole segment would vanish and rebuild itself.
  // Worth showing when there is a real choice, or when a pin is in force even
  // though only one band answers right now -- otherwise the Automatic switch
  // vanishes and the pin becomes unclearable from the panel.
  readonly property bool canSelectBand: (kind === "wifi" || dnsBand.bandBusy) && (dnsBand.bandAvailable.length > 1 || dnsBand.bandPinned)
  // Under Automatic there is nothing to pick, so the pills collapse away and
  // the header states the live band instead.
  readonly property bool bandPillsVisible: canSelectBand && dnsBand.bandPinned
  // Header text for the band section: the live band, or the pinned one.
  readonly property string bandSectionTitle: Model.bandSectionTitle(dnsBand.bandEffective, dnsBand.bandCurrent)
  // The speed test needs an interface to test, so its hero action only
  // appears once there is one.
  readonly property bool canRunSpeedTest: !!info.iface
  // Index into bandAvailable for keyboard nav within the band pills.
  property int bandIndex: 0
  // The band section has up to two cursor rows: the Automatic switch on the
  // header line, then the pills. Same shape as wifiActionFocused.
  property bool bandAutoFocused: true

  onHeaderActionCountChanged: clampHeaderIndex()

  // Availability shifts as scans land, so the option list can shrink out from
  // under the cursor. Clamp the index and evacuate the section before it
  // disappears, or the panel is left highlighting nothing.
  onBandAvailableChanged: {
    if (bandIndex > dnsBand.bandAvailable.length - 1)
      bandIndex = Math.max(0, dnsBand.bandAvailable.length - 1)
  }

  onCanSelectBandChanged: {
    if (!canSelectBand && focusSection === "band") {
      focusSection = "dns"
      bandAutoFocused = true
    }
  }

  // Collapsing the pills out from under the cursor would leave it pointing at
  // nothing, so send it up to the switch that is still on screen.
  onBandPillsVisibleChanged: {
    if (!bandPillsVisible)
      bandAutoFocused = true
  }

  // Keeps headerIndex within [0, headerActionCount - 1].
  function clampHeaderIndex() {
    var max = Math.max(0, headerActionCount - 1)
    if (headerIndex > max)
      headerIndex = max
    if (headerIndex < 0)
      headerIndex = 0
  }

  // Moves the header cursor by delta, clamped to the available actions.
  function selectHeaderByDelta(delta) {
    headerIndex = Math.max(0, Math.min(headerActionCount - 1, headerIndex + delta))
  }

  // Turns the Wi-Fi radio on or off via NetworkManager.
  function toggleNetwork() {
    if (!networkManagerAvailable)
      return
    Networking.wifiEnabled = !Networking.wifiEnabled
    Qt.callLater(function () {
      root.refresh(true)
    })
  }

  IpcHandler {
    target: "omarchy.network"

    function open() {
      root.open()
    }
    function close() {
      root.close()
    }
    function show() {
      root.open()
    }
    function hide() {
      root.close()
    }
    function toggle() {
      root.toggle()
    }
    function toggleNetwork() {
      root.toggleNetwork()
    }
    // Compat routes for configs that summon the centered cards through the
    // network target; both cards are their own plugins now.
    function showQr() {
      root.summonWifiQr(true)
    }
    function speedTest() {
      root.summonSpeedTest()
    }
    // Screenshot stand-ins (scripts/capture-screenshots): NAMESJSON, a JSON
    // array of strings, relabels the Wi-Fi, Saved and interface rows, the
    // VPN status line and the header until the dropdown closes; while it is closed the
    // answer is "closed" and nothing is set. Display only.
    function showcase(namesJson: string): string {
      var call = Showcase.showcaseCall(root.opened, namesJson)
      if (call.names !== null)
        root.showcaseNames = call.names
      return call.answer
    }
  }

  // Stand-in names for README screenshots (the showcase IPC method); empty
  // outside a capture, and cleared whenever the dropdown closes.
  property var showcaseNames: []

  // Runs whichever header action is under the keyboard cursor.
  function activateHeader() {
    if (headerIndex === qrHeaderIndex)
      summonWifiQr()
    else if (headerIndex === speedHeaderIndex)
      summonSpeedTest()
    else if (headerIndex === toggleHeaderIndex)
      toggleNetwork()
    else if (headerIndex === portalHeaderIndex)
      openCaptivePortal()
  }

  // Moves the keyboard cursor to a header action, from a mouse hover.
  function setHeaderCursor(index) {
    cursorActive = true
    focusSection = "header"
    headerIndex = index
  }

  // Moves the DNS provider cursor by delta, clamped to dnsProviders.
  function selectDnsByDelta(delta) {
    dnsIndex = Math.max(0, Math.min(dnsProviders.length - 1, dnsIndex + delta))
  }

  // Applies the DNS provider under the keyboard cursor.
  function activateDns() {
    if (dnsIndex < 0 || dnsIndex >= dnsProviders.length)
      return
    setDns(dnsProviders[dnsIndex])
  }

  // Moves the band pill cursor by delta, clamped to bandAvailable.
  function selectBandByDelta(delta) {
    bandIndex = Math.max(0, Math.min(dnsBand.bandAvailable.length - 1, bandIndex + delta))
  }

  // Applies the band pill or toggles Automatic, whichever is under the cursor.
  function activateBand() {
    if (bandAutoFocused) {
      dnsBand.toggleBandAuto()
      return
    }
    if (bandIndex < 0 || bandIndex >= dnsBand.bandAvailable.length)
      return
    dnsBand.setBand(dnsBand.bandAvailable[bandIndex])
  }

  // Park the cursor on the pinned band, so opening the panel highlights the
  // pill the user would expect. Under Automatic there are no pills, so the
  // cursor belongs on the switch.
  function syncBandIndex() {
    var idx = dnsBand.bandAvailable.indexOf(dnsBand.bandSelected)
    bandIndex = idx >= 0 ? idx : 0
    bandAutoFocused = !bandPillsVisible
  }

  // Display label for a band value, delegating to Model.js.
  function bandLabel(band) {
    return Model.bandLabel(band)
  }

  // Tooltip text for a band value, delegating to Model.js.
  function bandTooltip(band) {
    return Model.bandTooltip(band)
  }

  // Single cursor model: exactly one highlighted spot across the whole
  // panel, located via `focusSection` + (`headerIndex` | `dnsIndex` |
  // `selectedIndex`). Keyboard nav and clicks mutate this state at the
  // root; hover only draws the controls' own fill and never moves it.
  //
  // hoverFill and selectedFill fed stock's own rows and pills. The Aranea
  // view doesn't use them; they stay as stock wrote them so
  // tools/upstream-drift can line this file up with stock's.
  // qmllint disable missing-property
  readonly property color hoverFill: bar ? Style.hoverFillFor(bar.foreground, Commons.Color.accent) : "transparent"
  // Fill color for the row/pill the keyboard or mouse selection currently sits on.
  readonly property color selectedFill: bar ? Style.selectedFillFor(bar.foreground, Commons.Color.accent) : "transparent"
  // qmllint enable missing-property

  // KeyboardPanel primes layer-shell focus whenever the panel opens. That's
  // what makes the SUPER+CTRL+W keybind land here with navigation ready.
  onOpenedChanged: {
    root.syncBluetoothPage()
    wireless.active = opened
    if (opened) {
      refresh(true)
      selectedIndex = wireless.networks.length > 0 ? 0 : -1
      wifiActionFocused = false
      focusSection = wireless.networks.length > 0 ? "wifi" : "dns"
      let idx = dnsProviders.indexOf(dnsProvider)
      dnsIndex = idx >= 0 ? idx : 0
      syncBandIndex()
      cursorActive = false
    } else {
      // Reset throughput tracking so the next open doesn't compute a fake
      // rate from a sample taken minutes ago.
      telemetry.resetMeasurements()
      wireless.stopScan()
    }
  }

  // Keep selectedIndex valid as scans refresh the network list.
  // If the list empties (station gone, e.g. wifi off), bounce the cursor
  // back to the DNS row so the panel doesn't end up with no cursor at all.
  onWifiNetworksChanged: {
    if (wireless.networks.length === 0) {
      selectedIndex = -1
      wifiActionFocused = false
      if (focusSection === "wifi")
        focusSection = "dns"
    } else if (wireless.passwordSsid !== "") {
      let passwordIndex = wireless.indexForSsid(wireless.passwordSsid)
      if (passwordIndex >= 0) {
        selectedIndex = passwordIndex
        focusSection = "wifi"
      }
    } else if (selectedIndex >= wireless.networks.length) {
      selectedIndex = wireless.networks.length - 1
    } else if (selectedIndex < 0 && opened) {
      selectedIndex = 0
    }

    if (selectedIndex < 0 || selectedIndex >= wireless.networks.length || !wireless.canForgetNetwork(wireless.networks[selectedIndex])) {
      wifiActionFocused = false
    }
  }

  // Moves focus onto/off of the selected row's forget action.
  function selectWifiActionByDelta(delta) {
    if (selectedIndex < 0 || selectedIndex >= wireless.networks.length)
      return
    if (!wireless.canForgetNetwork(wireless.networks[selectedIndex])) {
      wifiActionFocused = false
      return
    }
    if (delta > 0)
      wifiActionFocused = true
    else if (delta < 0)
      wifiActionFocused = false
  }

  // Enter/Space on the highlighted row: forgets on its forget button,
  // otherwise what a click does (NetworkWifi.activate).
  function activateSelected() {
    if (wireless.busy || selectedIndex < 0 || selectedIndex >= wireless.networks.length)
      return
    var net = wireless.networks[selectedIndex]
    if (!net)
      return
    if (wifiActionFocused && wireless.canForgetNetwork(net)) {
      wireless.forget(net)
      return
    }
    wireless.activate(net)
  }

  // Bar pill state, derived from the native NetworkManager service so the
  // icon reflects connection changes without polling. Wired is preferred
  // when both are up, matching the default-route device.
  readonly property var wiredDevice: NetworkLogic.preferredDevice(networkDevices, DeviceType.Wired)
  // The bar icon's connection kind: "ethernet" | "wifi" | "disconnected".
  readonly property string kind: {
    if (wiredDevice && wiredDevice.connected)
      return "ethernet"
    if (wireless.connectedNetwork)
      return "wifi"
    return "disconnected"
  }
  // Connected Wi-Fi signal strength as a percentage, or -1 when not on Wi-Fi.
  readonly property int signalStrength: wireless.connectedNetwork ? Math.round((wireless.connectedNetwork.signalStrength || 0) * 100) : -1

  // Copies value to the clipboard via wl-copy.
  function copyToClipboard(value) {
    if (!value || !root.bar)
      return
    Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(value) + " | wl-copy"])
  }

  // The bar glyph for the current connection kind/signal, from Model.js.
  readonly property string icon: Model.connectionIcon(kind, signalStrength)

  // The share card is its own panel plugin (omarchy.wifiqr) so a replacement
  // design can take it over; summon() routes to whichever implementation is
  // enabled. The panel's own button pins the interface it is showing. The
  // IPC route forces self-detection instead: details polling stops while the
  // panel is closed, so its cached interface can be stale.
  function summonWifiQr(forceDetect) {
    controller.hide()
    wireless.cancelPasswordPrompt()
    var payload = {}
    if (!forceDetect && info.type === "wifi" && info.iface) {
      payload.iface = info.iface
      if (info.ssid)
        payload.ssid = info.ssid
    }
    // qmllint disable missing-property
    bar.shell.summon("omarchy.wifiqr", JSON.stringify(payload))
    // qmllint enable missing-property
  }

  // Re-polls connection details, DNS and band, and optionally kicks off a Wi-Fi scan.
  function refresh(scanWifi) {
    if (scanWifi === undefined)
      scanWifi = false
    telemetry.refresh()
    dnsBand.refresh()
    wireless.refresh(scanWifi)
  }

  // Formats a link speed (Mbps) for the header detail, delegating to Model.js.
  function formatHeaderSpeed(mbps) {
    return Model.formatHeaderSpeed(mbps)
  }

  // Formats a Wi-Fi frequency (MHz) for the header detail, delegating to Model.js.
  function formatHeaderFreq(mhz) {
    return Model.formatHeaderFreq(mhz)
  }

  // The parenthetical header detail text (e.g. "2.5gbit"), delegating to Model.js.
  function headerDetail() {
    return Model.headerDetail(info)
  }

  // Applies a parsed command sample through the persistent telemetry owner.
  function updateDetails(raw) {
    telemetry.updateDetails(raw)
  }

  // Retain the public sample helpers used by the host and capture consumers.
  function updateThroughput(next) {
    telemetry.updateThroughput(next)
  }

  // Recomputes rolling ping latency/loss from the latest sample.
  function updatePingLatency(next) {
    telemetry.updatePingLatency(next)
  }

  // Formats a byte count for display, delegating to Model.js.
  function formatBytes(bytes) {
    return Model.formatBytes(bytes)
  }

  // Formats a bytes/sec rate for display, delegating to Model.js.
  function formatRate(bytesPerSec) {
    return Model.formatRate(bytesPerSec)
  }

  // Formats a ping latency for display, delegating to Model.js.
  function formatPingLatency(ms) {
    return Model.formatPingLatency(ms, hasInternetPing)
  }

  // Formats a packet-loss percentage for display, delegating to Model.js.
  function formatPacketLoss(percent) {
    return Model.formatPacketLoss(percent, hasInternetPing)
  }

  // Section header text ("Connected"/"Known"/"Available") for a row index, delegating to Model.js.
  function wifiSectionTitle(index) {
    return Model.wifiSectionTitle(wireless.networks, index)
  }

  // Signal-strength glyph for a row, delegating to Model.js.
  function wifiIconFor(strength) {
    return Model.wifiIconFor(strength)
  }

  // The speed test is its own panel plugin (omarchy.speedtest) so a
  // replacement design can take it over; summon() routes to whichever
  // implementation is enabled. The payload names the connection when this
  // panel knows it; the plugin looks it up itself otherwise.
  function summonSpeedTest() {
    controller.hide()
    wireless.cancelPasswordPrompt()
    // Release the scanner now rather than with the close, so no fresh scan
    // starts after the speed test aborts the one in flight.
    wireless.stopScan()
    var connection = ""
    if (info.type === "wifi")
      connection = info.ssid || "Wi-Fi"
    else if (info.type === "ethernet")
      connection = "Ethernet"
    // qmllint disable missing-property
    bar.shell.summon("omarchy.speedtest", connection ? JSON.stringify({
      connection: connection
    }) : "{}")
    // qmllint enable missing-property
  }

  // Both the status line and legacy VPN IPC enter the internal VPN page.
  function openVpnDropdown() {
    root.selectPage("vpn")
    root.open()
  }

  // Legacy Bluetooth IPC enters the internal Bluetooth page.
  function openBluetoothDropdown() {
    root.selectPage("bluetooth")
    root.open()
  }

  // Sets the DNS provider, or opens a terminal for a custom one. Unlike
  // stock, a provider pick leaves the dropdown open: the pill shows chosen
  // and pulses busy at once (selectedDnsProvider / pendingDnsProvider) so
  // the change can be watched land
  // instead of the dropdown closing before omarchy-dns even runs. A pick
  // that lands while actionProc is already busy (running this or a band
  // pin) is queued, the latest replacing any earlier one, and runs the
  // moment the current one exits -- the last click wins (actionProc.onExited).
  // Custom still closes immediately, as stock did: it hands off to a
  // terminal rather than running a command here, so there's nothing to watch.
  function setDns(provider) {
    if (!root.bar || !provider)
      return
    if (provider === "Custom") {
      let launcher = "omarchy-launch-floating-terminal-with-presentation"
      // qmllint disable missing-property
      root.bar.run(launcher + " " + Util.shellQuote(dnsBand.dnsCommand(provider)))
      // qmllint enable missing-property
      root.close()
      return
    }

    dnsBand.setDns(provider)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Component.onCompleted: refresh()

  NetworkTelemetry {
    id: telemetry
    pollingEnabled: root.opened
    connectivity: root.connectivity
    bandBusy: dnsBand.bandBusy
  }

  // active is set by onOpenedChanged, before it refreshes or stops the scan.
  NetworkWifi {
    id: wireless
    device: root.wifiDevice
    onRefreshRequested: root.refresh()
    // When the passphrase prompt closes (Esc / Cancel / success) restore
    // focus to the keyCatcher so j/k/Enter resume working without a click.
    // The KeyboardPanel's focusTarget covers initial popup-open; this handles
    // the inline-editor case where focus was handed off to a child.
    onPasswordSsidChanged: {
      if (passwordSsid === "" && root.opened)
        Qt.callLater(function () {
          if (root.keyCatcher)
            root.keyCatcher.forceActiveFocus()
        })
    }
  }

  NetworkDnsBand {
    id: dnsBand
    pollingEnabled: root.opened
    onRefreshRequested: root.refresh()
  }

  NetworkProfiles {
    id: profiles
    pollingEnabled: root.opened
  }

  Timer {
    id: connectionPhraseTimer
    interval: 2800
    running: root.opened && (root.info.type === "ethernet" || (root.info.type === "wifi" && root.canDisconnect))
    repeat: true
    onTriggered: connectionPhraseSwap.restart()
  }

  SequentialAnimation {
    id: connectionPhraseSwap
    PropertyAnimation {
      target: root
      property: "captionOpacity"
      to: 0.0
      duration: Aranea.DesignTokens.motionEnabled ? Aranea.DesignTokens.feedbackDuration : 0
      easing.type: Easing.OutQuad
    }
    ScriptAction {
      script: root.connectionPhraseIndex = (root.connectionPhraseIndex + 1) % root.connectionPhrases.length
    }
    PropertyAnimation {
      target: root
      property: "captionOpacity"
      to: 1.0
      duration: Aranea.DesignTokens.motionEnabled ? Aranea.DesignTokens.feedbackDuration : 0
      easing.type: Easing.InQuad
    }
  }

  Connections {
    target: root
    function onInfoChanged() {
      if (!(root.info.type === "ethernet" || (root.info.type === "wifi" && root.canDisconnect))) {
        connectionPhraseSwap.stop()
        root.captionOpacity = 1.0
      }
    }
  }

  BarIconButton {
    id: button
    objectName: "barButton"
    // The Wi-Fi signal percentage beside the glyph, nothing when wired or
    // offline; a vertical bar keeps the glyph alone.
    readonly property string readoutText: root.kind === "wifi" ? Straylight.readout("signal", root.signalStrength, false) : ""
    anchors.fill: parent
    bar: root.bar
    labelText: vertical ? "" : readoutText
    text: root.icon
    dimmed: root.kind === "disconnected"
    tooltipText: "Connections · Network / VPN / Bluetooth" + (root.kind === "wifi" ? " · Wi-Fi " + root.signalStrength + "%" : root.kind === "ethernet" ? " · Ethernet" : " · Offline")
    iconComponent: Component {
      Aranea.BarGroupIcon {
        ink: button.foreground
      }
    }

    Rectangle {
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      width: Style.space(4)
      height: width
      radius: width / 2
      color: Aranea.DesignTokens.accent
      visible: root.vpnController !== null && root.vpnController.connectedRows.length > 0
    }

    onPressed: function (b) {
      if (root.opened)
        root.close()
      else
        // open() is enough: onOpenedChanged runs refresh(true), which defers the
        // PHY scan past the first frame. The bare refresh() that used to follow
        // took the no-scan branch and set scannerEnabled synchronously, undoing
        // that deferral and stalling the open on NetworkManager's AP flood.
        root.open()
    }
  }

  // ---------- Aranea additions: the extras, the view and the keyboard ----------

  // Stock's name for the item that takes keyboard focus back when the
  // passphrase prompt closes (onPasswordSsidChanged); here it's the frame's
  // key catcher.
  readonly property Item keyCatcher: panel.focusTarget
  // True while the keyboard drives the cursor; any pointer action clears it.
  // The view outlines the cursor only then, so the mouse never shows one.
  property bool keyboardCursor: false
  // The cursor's row in the Saved section.
  property int savedIndex: 0
  // Whether the cursor sits on the Saved row's forget button.
  property bool savedActionFocused: false
  // The SSID of the Wi-Fi row the cursor was deliberately put on (a move,
  // click, open or keyboard reveal; never a hover), so the cursor follows that
  // network when a scan re-sorts the list. Never adopted from a clamp: when
  // the network is gone it's "" and keyboard actions refuse until the user
  // picks a row (CursorLogic.followCursor).
  property string wifiCursorSsid: ""
  // The uuid of the Saved row the cursor was put on (see wifiCursorSsid).
  property string savedCursorKey: ""
  // The header action ("qr", "speed" or "toggle") the cursor was put on, so
  // an action appearing or vanishing never slides another under it.
  property string headerCursorKey: ""
  // The band control the cursor was put on: a pill's band, or "auto" for
  // the Automatic switch (see headerCursorKey).
  property string bandCursorKey: ""
  // The section the user last deliberately put the cursor in (a move,
  // click, a keyboard reveal, or "wifi" from open's row-0 placement; never
  // a hover). An automatic move (a section emptying or hiding under the
  // cursor) changes focusSection but not this, so keyboard actions there
  // refuse until the user picks a row.
  property string cursorChosenSection: ""

  // Wi-Fi rows as {key} for the NetworkLogic cursor rules.
  function wifiKeyRows() {
    return wireless.networks.map(function (n) {
      return {
        key: n ? n.ssid : ""
      }
    })
  }

  // The shown header actions as {key}, in headerIndex order.
  function headerKeyRows() {
    var rows = []
    if (canShareWifi)
      rows.push({
        key: "qr"
      })
    if (canRunSpeedTest)
      rows.push({
        key: "speed"
      })
    if (canToggleWifi)
      rows.push({
        key: "toggle"
      })
    if (hasCaptivePortal)
      rows.push({
        key: "portal"
      })
    return rows
  }

  // The band pills as {key}, in bandIndex order.
  function bandKeyRows() {
    return dnsBand.bandAvailable.map(function (b) {
      return {
        key: b
      }
    })
  }

  // SECTION's rows as {key}, or [] for a section without keyed rows.
  function sectionKeyRows(section) {
    if (section === "header")
      return headerKeyRows()
    if (section === "band")
      return bandKeyRows()
    if (section === "wifi")
      return wifiKeyRows()
    if (section === "saved")
      return savedRows
    return []
  }

  // The key SECTION's cursor was put on.
  function sectionKey(section) {
    if (section === "header")
      return headerCursorKey
    if (section === "band")
      return bandCursorKey
    if (section === "wifi")
      return wifiCursorSsid
    if (section === "saved")
      return savedCursorKey
    return ""
  }

  // Records KEY as the row SECTION's cursor was put on.
  function setSectionKey(section, key) {
    if (section === "header")
      headerCursorKey = key
    else if (section === "band")
      bandCursorKey = key
    else if (section === "wifi")
      wifiCursorSsid = key
    else if (section === "saved")
      savedCursorKey = key
  }

  // Puts SECTION's cursor key on whatever row (or band control) it now
  // shows and records SECTION as chosen: only for deliberate placements (a
  // move or click).
  function chooseCursorRow(section) {
    cursorChosenSection = section
    if (section === "band" && bandAutoFocused) {
      bandCursorKey = "auto"
      return
    }
    var row = sectionKeyRows(section)[cursorIndexIn(section)]
    setSectionKey(section, row && typeof row.key === "string" ? row.key : "")
  }

  // Shows the keyboard cursor where it is and makes that its choice: the
  // outline marks Enter's target, so the revealed section and row
  // (NetworkLogic.revealTarget) are what the next Enter acts on. Nothing
  // else changes.
  function revealCursor() {
    cursorActive = true
    keyboardCursor = true
    var next = NetworkLogic.revealTarget(cursorTarget(focusSection))
    cursorChosenSection = next.chosen
    if (!next.fixed)
      setSectionKey(focusSection, next.key)
  }

  // Whether the keyboard may act on the cursor in SECTION: it's the section
  // the user chose, and the cursor still sits on the row (or band control)
  // they chose and can see (NetworkLogic.keyTargetConfirmed). DNS's pills
  // never move. Keyboard actions refuse otherwise, so a re-sort, a vanished
  // row or an automatic move never retargets a key press.
  function cursorRowConfirmed(section) {
    return NetworkLogic.keyTargetConfirmed(cursorTarget(section))
  }

  // The cursor's target in SECTION for NetworkLogic.keyTargetConfirmed and
  // pressOutcome: the section, the one last chosen, whether its controls
  // never move (DNS), and its rows, key and index.
  function cursorTarget(section) {
    var auto = section === "band" && bandAutoFocused
    return {
      section: section,
      chosen: cursorChosenSection,
      fixed: section === "dns",
      rows: auto ? [
        {
          key: "auto"
        }
      ] : sectionKeyRows(section),
      key: sectionKey(section),
      index: auto ? 0 : cursorIndexIn(section)
    }
  }
  // The header caption's opacity, which connectionPhraseSwap fades between
  // phrases. Passed to the view on its own, outside networkView, so the fade
  // never rebuilds the view object.
  property real captionOpacity: 1
  // Throughput samples for the Link graph, oldest first: [{iface, rx, tx}].
  // Cleared on close; pushSample restarts it on an interface change.
  property alias linkHistory: telemetry.linkHistory
  // Row arrays kept by CursorLogic.keepRows, so an unchanged refresh hands
  // the view the same array and its Repeaters keep their delegates.
  property var rowCache: ({})

  // Records a Link graph sample through the persistent telemetry owner.
  function recordLinkSample() {
    telemetry.recordLinkSample()
  }

  // A Wi-Fi row's click (NetworkWifi.activate). Rows are disabled while an
  // action runs.
  function wifiPrimary(index) {
    var net = wireless.networks[index]
    if (!net || wireless.busy)
      return
    cursorActive = true
    focusSection = "wifi"
    selectedIndex = index
    wifiActionFocused = false
    chooseCursorRow("wifi")
    wireless.activate(net)
  }

  // Forgets Wi-Fi row INDEX when it's forgettable and nothing is running.
  function wifiForget(index) {
    var net = wireless.networks[index]
    if (!net || wireless.busy || !wireless.canForgetNetwork(net))
      return
    wireless.forget(net)
  }

  // Forgets the saved Wi-Fi profile on Saved row INDEX.
  function forgetSaved(index) {
    var row = savedRows[index]
    if (row)
      profiles.forget(row.key)
  }

  // The view's interface rows (shown with two or more links).
  // With showcase names they take the names after the Wi-Fi and Saved
  // rows' (the offsets are read only then, so they never rebuild it).
  readonly property var interfaceRows: CursorLogic.keepRows(rowCache, "interfaces", Showcase.showcaseLabels(NetworkLogic.interfaceRows(profiles.devices, profiles.addresses), showcaseNames, "Network", showcaseNames.length > 0 ? wireless.networks.length + savedRows.length : 0))
  // The view's Saved rows: saved Wi-Fi profiles not in the current scan;
  // showcase names after the Wi-Fi rows'.
  readonly property var savedRows: CursorLogic.keepRows(rowCache, "saved", Showcase.showcaseLabels(NetworkLogic.savedRows(profiles.connections, profiles.ssidByUuid, wireless.networks.map(function (n) {
    return n.ssid
  }), Date.now() / 1000), showcaseNames, "Network", wireless.networks.length))
  // The view's Wi-Fi rows, from stock's wifiNetworks. Their own binding,
  // apart from networkView, so status, rates and the phrase never rebuild
  // them; a scan that changed nothing hands back the same array. Showcase
  // names relabel them in display order.
  readonly property var wifiViewRows: CursorLogic.keepRows(rowCache, "wifi", Showcase.showcaseLabels(wireless.networks.map(function (net, i) {
    return {
      key: net.ssid,
      label: net.ssid,
      glyph: wifiIconFor(net.signal),
      title: wifiSectionTitle(i),
      secured: wireless.requiresCredentials(net.security),
      known: !!net.known,
      connected: !!net.connected,
      forgettable: wireless.canForgetNetwork(net),
      enterprise: wireless.isEnterpriseSecurity(net.security)
    }
  }), showcaseNames, "Network"))

  // Own-app VPN entries from the apps file (vpnAppsFile), for the status
  // line only: VPN control itself lives in araneadev.vpn.
  readonly property var vpnApps: profiles.vpnAppsConfig.apps || []
  // The names of VPNs currently up (VpnApps.upNames): activated
  // NetworkManager VPN/WireGuard connections from the extras poll, then
  // own-app entries, by name, whose detect.interface matches an up,
  // addressed link in profiles.links (no process polling here, so a
  // process-only or dual-detect app never shows as connected from Network).
  readonly property var vpnUpNames: VpnApps.upNames(profiles.connections, vpnApps, profiles.links)
  // The VPN status line shown under the header, hidden ("") with nothing
  // up. With showcase names, the VPNs take stand-ins after the Wi-Fi,
  // Saved and interface rows' ("VPN N" past the list), never a real name.
  readonly property string vpnLine: VpnApps.statusLine(showcaseNames.length > 0 ? Showcase.showcaseLabels(vpnUpNames.map(function (name) {
    return {
      label: name
    }
  }), showcaseNames, "VPN", wireless.networks.length + savedRows.length + interfaceRows.length).map(function (row) {
    return row.label
  }) : vpnUpNames)

  // The header title, as stock's heroSsid: "SSID (detail)", "Ethernet
  // (detail)", the interface, or "Disconnected" / "No connection". With
  // showcase names, the connected row's stand-in replaces the SSID.
  readonly property string heroTitle: {
    var title
    if (info.type === "wifi" && showcaseNames.length > 0)
      title = Showcase.connectedLabel(wifiViewRows) || "Wi-Fi"
    else if (info.type === "wifi")
      title = info.ssid || "Wi-Fi"
    else if (info.type === "ethernet")
      title = "Ethernet"
    else
      title = info.iface || (kind === "disconnected" ? "Disconnected" : "No connection")
    var detail = headerDetail()
    return detail !== "" ? title + " (" + detail + ")" : title
  }
  // The header caption, as stock's heroMeta: the rotating phrase while
  // connected, "NOT CONNECTED", or nothing.
  readonly property string heroCaption: {
    if (info.type === "wifi") {
      if (canDisconnect)
        return connectionPhrase.toUpperCase()
      if (kind === "disconnected")
        return "NOT CONNECTED"
      return ""
    }
    if (info.type === "ethernet")
      return connectionPhrase.toUpperCase()
    if (kind === "disconnected")
      return "NOT CONNECTED"
    return ""
  }
  // Tooltips for the DNS pills, as stock's.
  readonly property var dnsTooltips: ({
      DHCP: "Use DNS from DHCP",
      Cloudflare: "Set DNS to Cloudflare",
      Google: "Set DNS to Google",
      Custom: "Set custom DNS servers"
    })

  // The DNS pill rows: one per provider, keyed by its name. Carries no
  // selected flag, so which one is chosen never changes this array and
  // CursorLogic.keepRows keeps handing back the same one: the Repeater's
  // delegates survive a selection change exactly as the Wi-Fi/Saved/
  // interface rows survive an unrelated refresh. Which pill shows chosen
  // comes from selectedDnsProvider instead (networkView reads it
  // separately), so a selection change alone never rebuilds the rows.
  readonly property var dnsRows: CursorLogic.keepRows(rowCache, "dns", dnsProviders.map(function (p) {
    return {
      key: p,
      label: p,
      tooltip: dnsTooltips[p] || ""
    }
  }))
  // The band pill rows: one per available band, keyed by its name. No
  // selected flag either, for the same reason as dnsRows; bandEffective is
  // the view's separate selected key.
  readonly property var bandRows: CursorLogic.keepRows(rowCache, "band", dnsBand.bandAvailable.map(function (b) {
    return {
      key: b,
      label: bandLabel(b),
      tooltip: bandTooltip(b)
    }
  }))

  // The cursor's index within its section.
  function cursorIndexIn(section) {
    if (section === "header")
      return headerIndex
    if (section === "band")
      return bandIndex
    if (section === "dns")
      return dnsIndex
    if (section === "wifi")
      return selectedIndex
    if (section === "saved")
      return savedIndex
    return -1
  }

  // Everything the Aranea view draws (NetworkDropdown.view). Rates, the
  // graph, status, VPN state and the prompt are separate properties.
  // band.options and dns.options carry no selected flag (bandRows/dnsRows):
  // which one is chosen is band.selectedBand / dns.selectedProvider instead,
  // so a selection change alone never rebuilds the pills. dns.pendingProvider is a
  // pick not yet confirmed by actionProc exiting; "" for none; the pill
  // with that key pulses busy.
  readonly property var networkView: ({
      header: {
        glyph: icon,
        title: heroTitle,
        caption: heroCaption,
        uplink: NetworkLogic.uplinkLabel(kind),
        canPortal: hasCaptivePortal,
        canQr: canShareWifi,
        canSpeed: canRunSpeedTest,
        canToggle: canToggleWifi,
        wifiOn: Networking.wifiEnabled,
        toggleHint: toggleHint,
        scanning: wireless.scanning && wireless.available
      },
      interfaces: interfaceRows,
      vpnLine: vpnLine,
      band: {
        visible: canSelectBand,
        title: bandSectionTitle,
        auto: !dnsBand.bandPinned,
        currentLabel: bandLabel(dnsBand.bandCurrent),
        pillsVisible: bandPillsVisible,
        busy: dnsBand.bandBusy,
        options: bandRows,
        selectedBand: dnsBand.bandEffective
      },
      dns: {
        options: dnsRows,
        selectedProvider: selectedDnsProvider,
        pendingProvider: pendingDnsProvider
      },
      wifi: {
        available: wireless.available,
        scanning: wireless.scanning,
        // Stock's rows were disabled while a Wi-Fi action runs.
        disabled: wireless.busy,
        rows: wireless.available ? wifiViewRows : []
      },
      saved: savedRows,
      cursor: {
        active: cursorActive && keyboardCursor,
        section: focusSection,
        index: cursorIndexIn(focusSection),
        action: focusSection === "wifi" ? wifiActionFocused : focusSection === "saved" ? savedActionFocused : false,
        bandAuto: bandAutoFocused
      },
      emptyText: networkManagerAvailable ? "" : "NetworkManager isn't running"
    })

  // The Link stats, formatted as stock's grid formats them
  // (NetworkLinkSection.stats).
  readonly property var statsView: ({
      visible: !!info.iface,
      receiving: hasTransferStats ? formatRate(downloadRate) : "--",
      sending: hasTransferStats ? formatRate(uploadRate) : "--",
      ping: formatPingLatency(internetPingLatency),
      loss: formatPacketLoss(internetPingPacketLoss),
      lossy: hasInternetPing && internetPingPacketLoss > 0,
      downloaded: hasTransferStats ? formatBytes(parseFloat(info.rx_bytes || "0")) : "--",
      uploaded: hasTransferStats ? formatBytes(parseFloat(info.tx_bytes || "0")) : "--",
      ip: info.ip || "--",
      gateway: info.gateway || "--"
    })

  // uuid -> {busy, failed, text} for the Saved rows
  // (NetworkDropdown.savedStatus, NetworkLogic.savedStatusMap).
  readonly property var savedStatusView: NetworkLogic.savedStatusMap(profiles.forgettingUuid, profiles.forgetFailedUuid)

  // Scrolls the keyboard cursor's row into the view's Wi-Fi/Saved scroll
  // area. Pointer moves leave the scroll position alone.
  function ensureCursorVisible() {
    if (!opened || !cursorActive || !keyboardCursor)
      return
    dropdown.ensureVisible(focusSection, cursorIndexIn(focusSection))
  }

  // Moves the cursor one row up (DY < 0) or down through header, band,
  // DNS, Wi-Fi and Saved, skipping whatever isn't on screen.
  function moveVerticalBy(dy) {
    var next = NetworkLogic.moveVertical({
      section: focusSection,
      index: cursorIndexIn(focusSection),
      bandAuto: bandAutoFocused
    }, dy, {
      header: headerActionCount,
      band: canSelectBand,
      bandPills: bandPillsVisible,
      wifi: wireless.networks.length,
      saved: savedRows.length
    })
    if (next.section === "header" && focusSection !== "header")
      headerIndex = 0
    else if (next.section === "wifi")
      selectedIndex = next.index
    else if (next.section === "saved")
      savedIndex = next.index
    bandAutoFocused = next.bandAuto
    wifiActionFocused = false
    savedActionFocused = false
    focusSection = next.section
    // A keyboard move is a deliberate choice of the row it lands on.
    chooseCursorRow(next.section)
  }

  // Moves the cursor sideways within its section, with stock's helpers. A
  // pick in the header, band pills or DNS is a deliberate choice of what it
  // lands on (NetworkLogic.sidewaysChooses).
  function moveHorizontalBy(dx) {
    var section = focusSection
    var bandAuto = bandAutoFocused
    if (section === "header")
      selectHeaderByDelta(dx)
    else if (section === "band") {
      if (!bandAuto)
        selectBandByDelta(dx)
    } else if (section === "dns")
      selectDnsByDelta(dx)
    else if (section === "wifi")
      selectWifiActionByDelta(dx)
    else if (section === "saved" && savedIndex < savedRows.length)
      savedActionFocused = dx > 0
    if (NetworkLogic.sidewaysChooses(section, bandAuto))
      chooseCursorRow(section)
  }

  // Enter: activates whatever the cursor sits on, refusing a row that isn't
  // the one the user chose and can see. On Saved, Enter only moves onto the
  // forget action; on a Wi-Fi forget action it forgets, never anything else
  // (NetworkLogic.enterDecision).
  function activateCursor() {
    if (!cursorRowConfirmed(focusSection))
      return
    if (focusSection === "wifi") {
      let wifiDecision = NetworkLogic.enterDecision("wifi", wifiActionFocused, wireless.canForgetNetwork(wireless.networks[selectedIndex]))
      if (wifiDecision === "forget")
        wifiForget(selectedIndex)
      else if (wifiDecision === "activate")
        activateSelected()
      else
        wifiActionFocused = false
    } else if (focusSection === "saved") {
      if (NetworkLogic.enterDecision("saved", savedActionFocused, true) === "forget")
        forgetSaved(savedIndex)
      else
        savedActionFocused = true
    } else if (focusSection === "header")
      activateHeader()
    else if (focusSection === "band")
      activateBand()
    else if (focusSection === "dns")
      activateDns()
  }

  // 'x': forgets the cursor's Wi-Fi row (when forgettable) or Saved row,
  // refusing a row the user didn't choose.
  function deleteCursor() {
    if (!cursorRowConfirmed(focusSection))
      return
    if (focusSection === "wifi")
      wifiForget(selectedIndex)
    else if (focusSection === "saved")
      forgetSaved(savedIndex)
  }

  // Whether a pointer action ARG ({index, key}) still names the row it was
  // reported for in ROWS (CursorLogic.rowKeyMatches).
  function pointerRowMatches(rows, arg) {
    return !!arg && CursorLogic.rowKeyMatches(rows, arg.index, arg.key)
  }

  // Carries out one NetworkDropdown action. Pointer actions hand the cursor
  // back from the keyboard; the prompt's own actions (typing, Enter, Esc)
  // are keyboard input and leave it alone. A hover is only the control's
  // own fill: it never moves the cursor or hides the outline.
  function handleAction(name, arg) {
    if (name === "hover")
      return
    var promptKey = name === "promptSubmit" || name === "promptCancel" || name === "passphraseEdited" || name === "identityEdited"
    if (!promptKey)
      keyboardCursor = false
    if (name === "portal")
      openCaptivePortal()
    else if (name === "qr")
      summonWifiQr()
    else if (name === "speed")
      summonSpeedTest()
    else if (name === "toggleWifi")
      toggleNetwork()
    else if (name === "copy")
      copyToClipboard(arg.value)
    else if (name === "openVpn")
      openVpnDropdown()
    else if (name === "bandAuto")
      dnsBand.toggleBandAuto()
    else if (name === "band")
      dnsBand.setBand(arg.key)
    else if (name === "dns")
      setDns(arg.key)
    else if (name === "wifiPrimary") {
      if (pointerRowMatches(wifiKeyRows(), arg))
        wifiPrimary(arg.index)
    } else if (name === "wifiForget") {
      if (pointerRowMatches(wifiKeyRows(), arg))
        wifiForget(arg.index)
    } else if (name === "savedForget") {
      if (pointerRowMatches(savedRows, arg))
        forgetSaved(arg.index)
    } else if (name === "promptSubmit" || name === "promptConnect")
      wireless.submitCredentials()
    else if (name === "promptCancel")
      wireless.cancelPasswordPrompt()
    else if (name === "passphraseEdited") {
      if (wireless.passwordSsid !== "" && arg.text !== wireless.passwordText)
        wireless.passwordText = arg.text
    } else if (name === "identityEdited") {
      if (wireless.passwordSsid !== "" && arg.text !== wireless.identityText)
        wireless.identityText = arg.text
    }
  }

  // Additions to stock's open handler: a fresh open starts with the mouse's
  // (outline-free) cursor and asks for the saved SSIDs; a close drops the
  // Link history. When rows change, every keyed cursor follows the
  // network, profile, action or band it was put on
  // (CursorLogic.followCursor); when that's gone, the index is clamped
  // but the key dropped, so keyboard actions refuse rather than hit the
  // row that slid into its place.
  Connections {
    target: root
    function onOpenedChanged() {
      if (!root.opened)
        root.activePage = "network"
      root.syncVpnPage()
      root.keyboardCursor = false
      root.savedActionFocused = false
      // Stand-in names never carry over into an open or past a close.
      root.showcaseNames = []
      if (root.opened) {
        profiles.readSsids()
        // Stock's open handler puts the Wi-Fi cursor on row 0, a deliberate
        // placement, so that row is chosen (NetworkLogic.openChoice); with
        // no Wi-Fi rows nothing is until the user moves, clicks or reveals
        // the outline (which chooses what it shows). Saved starts on its first row
        // too, followed until the user picks; the header and band take
        // theirs on a move or click.
        let open = NetworkLogic.openChoice(root.wifiKeyRows())
        root.cursorChosenSection = open.chosen
        root.wifiCursorSsid = open.key
        root.savedIndex = 0
        root.savedCursorKey = root.savedRows.length > 0 ? root.savedRows[0].key : ""
        root.bandCursorKey = ""
        root.headerCursorKey = ""
      } else {
        telemetry.resetLinkHistory()
      }
    }
    function onWifiNetworksChanged() {
      if (wireless.networks.length === 0) {
        // The list emptied under the chosen Wi-Fi row (stock bounces the
        // cursor to DNS): the outline hides until the next key.
        if (root.cursorChosenSection === "wifi")
          root.keyboardCursor = false
        root.wifiCursorSsid = ""
        return
      }
      // An open prompt pins its own row, as stock's handler does. A lost
      // row under the outline hides it (CursorLogic.followShown).
      var key = wireless.passwordSsid !== "" ? wireless.passwordSsid : root.wifiCursorSsid
      var next = CursorLogic.followShown(root.wifiKeyRows(), key, root.selectedIndex, root.keyboardCursor)
      root.selectedIndex = next.index
      root.wifiCursorSsid = next.key
      if (root.focusSection === "wifi")
        root.keyboardCursor = next.keyboard
      // A lost row, or one that can no longer be forgotten, drops the
      // forget focus, so Enter can't turn into a disconnect.
      if (!next.confirmed || !wireless.canForgetNetwork(wireless.networks[next.index]))
        root.wifiActionFocused = false
    }
    function onSavedRowsChanged() {
      var next = CursorLogic.followShown(root.savedRows, root.savedCursorKey, root.savedIndex, root.keyboardCursor)
      root.savedIndex = Math.max(0, next.index)
      root.savedCursorKey = next.key
      if (!next.confirmed)
        root.savedActionFocused = false
      if (root.focusSection === "saved")
        root.keyboardCursor = next.keyboard
      if (root.focusSection === "saved" && root.savedRows.length === 0) {
        // An automatic move: the outline hides until the next key.
        let fallback = NetworkLogic.savedEmptyFallback(wireless.networks.length)
        root.keyboardCursor = false
        root.focusSection = fallback.section
        if (fallback.section === "wifi") {
          root.selectedIndex = fallback.index
          root.wifiCursorSsid = fallback.key
          root.wifiActionFocused = false
        }
      }
    }
    function onBandAvailableChanged() {
      if (root.bandCursorKey === "auto")
        return
      var next = CursorLogic.followShown(root.bandKeyRows(), root.bandCursorKey, root.bandIndex, root.keyboardCursor)
      if (next.index >= 0)
        root.bandIndex = next.index
      root.bandCursorKey = next.key
      if (root.focusSection === "band")
        root.keyboardCursor = next.keyboard
    }
    function onHasCaptivePortalChanged() {
      root.followHeaderCursor()
    }
    function onCanShareWifiChanged() {
      root.followHeaderCursor()
    }
    function onCanSelectBandChanged() {
      // The band section hiding under the chosen band control (stock
      // bounces the cursor to DNS): the outline hides until the next key.
      if (!root.canSelectBand && root.cursorChosenSection === "band")
        root.keyboardCursor = false
    }
    function onCanRunSpeedTestChanged() {
      root.followHeaderCursor()
    }
    function onCanToggleWifiChanged() {
      root.followHeaderCursor()
    }
  }

  // Keeps the header cursor on the action it was put on as actions appear
  // and vanish (stock only clamps the index); a lost action under the
  // outline hides it (CursorLogic.followShown).
  function followHeaderCursor() {
    var next = CursorLogic.followShown(headerKeyRows(), headerCursorKey, headerIndex, keyboardCursor)
    if (next.index >= 0)
      headerIndex = next.index
    headerCursorKey = next.key
    if (focusSection === "header")
      keyboardCursor = next.keyboard
  }

  // The Aranea view in the shared keyboard frame. The view pins the header
  // through DNS and scrolls Wi-Fi and Saved itself, so the frame only sizes
  // to it.
  Aranea.KeyboardPanelFrame {
    id: panel
    refined: true
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(panelContentObject.implicitHeight)
    // Freeze the cursor model while the inline passphrase prompt is open;
    // its fields own input until Esc or Enter.
    blocked: root.vpnPageActive ? root.vpnController.promptKey !== "" && !root.vpnController.promptBusy : !root.bluetoothPageActive && wireless.passwordSsid !== ""
    onCloseRequested: root.close()
    onTabRequested: function (direction) {
      if (root.bluetoothPageActive)
        root.bluetoothController.disarmPointer()
      if (root.vpnPageActive)
        root.vpnController.disarmPointer()
      dropdown.disarmPointer()
      root.keyboardCursor = true
      root.switchPanel(direction)
    }
    onMoveRequested: function (dx, dy) {
      if (root.bluetoothPageActive) {
        root.bluetoothController.navigateKeyboard(dx, dy)
        return
      }
      if (root.vpnPageActive) {
        root.vpnController.navigateKeyboard(dx, dy)
        return
      }
      dropdown.disarmPointer()
      // The first key after opening or after mouse use only reveals the
      // cursor where it is; stock lets an upward first press move as well.
      var revealing = !root.cursorActive || !root.keyboardCursor
      if (revealing)
        root.revealCursor()
      if (!revealing || dy < 0) {
        if (dy !== 0)
          root.moveVerticalBy(dy)
        if (dx !== 0)
          root.moveHorizontalBy(dx)
      }
      Qt.callLater(root.ensureCursorVisible)
    }
    // Enter and x act only on a cursor the keyboard is showing; on a hidden
    // one (a fresh open, or after pointer use) they only reveal it, as
    // arrows do, and the revealed row is Enter's next target. A row that
    // changed under a shown outline is refused (NetworkLogic.pressOutcome).
    onActivateRequested: {
      if (root.bluetoothPageActive) {
        root.bluetoothController.activateKeyboard()
        return
      }
      if (root.vpnPageActive) {
        root.vpnController.activateKeyboard()
        return
      }
      dropdown.disarmPointer()
      var outcome = NetworkLogic.pressOutcome(root.cursorTarget(root.focusSection), root.cursorActive, root.keyboardCursor)
      if (outcome === "act")
        root.activateCursor()
      else if (outcome !== "refuse")
        root.revealCursor()
      Qt.callLater(root.ensureCursorVisible)
    }
    onDeleteRequested: {
      if (root.bluetoothPageActive) {
        root.bluetoothController.deleteKeyboard()
        return
      }
      if (root.vpnPageActive) {
        root.vpnController.disarmPointer()
        root.vpnController.keyboardCursor = true
        return
      }
      dropdown.disarmPointer()
      var outcome = NetworkLogic.pressOutcome(root.cursorTarget(root.focusSection), root.cursorActive, root.keyboardCursor)
      if (outcome === "act")
        root.deleteCursor()
      else if (outcome !== "refuse")
        root.revealCursor()
      Qt.callLater(root.ensureCursorVisible)
    }
    onTextKey: function (t) {
      if (t === "b" || t === "B") {
        root.selectPage("bluetooth")
        return
      }
      if (t === "v" || t === "V") {
        root.selectPage("vpn")
        return
      }
      if (t === "n" || t === "N") {
        root.selectPage("network")
        return
      }
      if (root.vpnPageActive) {
        root.vpnController.disarmPointer()
        root.vpnController.keyboardCursor = true
        return
      }
      if (root.bluetoothPageActive) {
        root.bluetoothController.disarmPointer()
        root.bluetoothController.keyboardCursor = true
        if (t === "t" || t === "T")
          root.bluetoothController.toggleBluetooth()
        return
      }
      dropdown.disarmPointer()
      if (t === "r" || t === "R") {
        root.keyboardCursor = true
        root.refresh()
      } else if (t === "w" || t === "W") {
        root.keyboardCursor = true
        root.toggleNetwork()
      }
    }

    Item {
      anchors.fill: parent
      clip: true

      Column {
        id: panelContentObject
        width: parent.width
        spacing: Style.space(14)
        NetworkTabs {
          width: parent.width
          page: root.activePage
          vpnAvailable: root.vpnController !== null
          bluetoothAvailable: root.bluetoothController !== null
          connectedCount: root.vpnController ? root.vpnController.shownConnected.length : 0
          onPageRequested: function (page) {
            root.selectPage(page)
          }
        }
        NetworkDropdown {
          id: dropdown
          visible: !root.vpnPageActive && !root.bluetoothPageActive
          width: parent.width
          captionOpacity: root.captionOpacity
          view: root.networkView
          stats: root.statsView
          graph: root.linkHistory
          wifiStatus: wireless.statusView
          savedStatus: root.savedStatusView
          prompt: wireless.promptView
          onAction: function (name, arg) {
            root.handleAction(name, arg)
          }
        }
        Loader {
          id: vpnPage
          width: parent.width
          active: root.vpnController !== null
          visible: root.vpnPageActive
          source: Qt.resolvedUrl("../araneadev.vpn/VpnDropdown.qml")
          readonly property var loadedItem: item
          onLoaded: {
            loadedItem.view = Qt.binding(function () {
              return root.vpnController ? root.vpnController.vpnView : ({})
            })
            loadedItem.status = Qt.binding(function () {
              return root.vpnController ? root.vpnController.statusView : ({})
            })
            loadedItem.sessions = Qt.binding(function () {
              return root.vpnController ? root.vpnController.sessionsView : ({})
            })
            loadedItem.graphs = Qt.binding(function () {
              return root.vpnController && !root.vpnController.fixture ? root.vpnController.graphs : ({})
            })
            loadedItem.prompt = Qt.binding(function () {
              return root.vpnController ? root.vpnController.promptView : ({})
            })
            loadedItem.showcaseNames = Qt.binding(function () {
              return root.vpnController ? root.vpnController.showcaseNames : []
            })
          }
        }
        Connections {
          target: vpnPage.item
          function onAction(name, arg) {
            if (root.vpnController)
              root.vpnController.handleAction(name, arg)
          }
        }
        Loader {
          id: bluetoothPage
          width: parent.width
          active: root.bluetoothController !== null
          visible: root.bluetoothPageActive
          source: Qt.resolvedUrl("../araneadev.bluetooth/BluetoothDropdown.qml")
          readonly property var loadedItem: item
          onLoaded: {
            loadedItem.view = Qt.binding(function () {
              return root.bluetoothController ? root.bluetoothController.bluetoothView : ({})
            })
            loadedItem.captionOpacity = Qt.binding(function () {
              return root.bluetoothController ? root.bluetoothController.captionOpacity : 1
            })
            loadedItem.maxScrollHeight = Style.space(400)
            loadedItem.powerShortcut = "t"
          }
        }
        Connections {
          target: bluetoothPage.item
          function onAction(name, arg) {
            if (root.bluetoothController)
              root.bluetoothController.handleAction(name, arg)
          }
        }
        Text {
          width: parent.width
          visible: root.vpnController !== null || root.bluetoothController !== null
          text: "n network" + (root.vpnController ? " · v VPN" : "") + (root.bluetoothController ? " · b Bluetooth" : "")
          color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
          // Host font tokens are dynamic QObject properties.
          // qmllint disable missing-property
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: Style.font.bodySmall
          // qmllint enable missing-property
        }
      }
    }
  }
}
