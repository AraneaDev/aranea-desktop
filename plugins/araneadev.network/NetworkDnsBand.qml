// The DNS provider and the Wi-Fi band: what is in force, what was asked for,
// and the one command at a time that changes either. The host supplies
// polling, decides when the band applies, and owns the "Custom" terminal.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.Commons
import "Model.js" as Model
import "NetworkLogic.js" as NetworkLogic

Item {
  id: root
  visible: false

  // Read the band every 4 s while the panel is open.
  property bool pollingEnabled: false

  // The DNS provider currently in effect, as reported by omarchy-dns.
  property string dnsProvider: ""
  // The DNS provider a change is in flight for, until actionProc exits.
  // Shown chosen at once (selectedDnsProvider) rather than waiting for
  // omarchy-dns to finish (the slow-command pill pattern).
  property string pendingDnsProvider: ""
  // The latest DNS provider requested while actionProc was already running
  // (a DNS change or a band pin), run the moment it exits instead of being
  // dropped (the last click wins); "" when nothing is queued. See
  // setDns/runDnsCommand and actionProc.onExited.
  property string queuedDnsProvider: ""
  // Which action actionProc is currently running, "dns" or "band", so its
  // onExited knows which pending state to settle -- needed once a queued
  // DNS pick can land while pendingDnsProvider already holds a value that
  // isn't what just ran. "" when actionProc isn't running.
  property string actionProcKind: ""
  // The key the DNS pills show chosen: pendingDnsProvider once set, else
  // dnsProvider (NetworkLogic.selectedDnsProvider).
  readonly property string selectedDnsProvider: NetworkLogic.selectedDnsProvider(pendingDnsProvider, dnsProvider)
  // Wi-Fi band state from `omarchy-network-band`. `bandCurrent` is the band
  // the radio is actually on; `bandSelected` is the pinned choice ("auto" when
  // nothing is pinned), and the two differ whenever Auto is in effect.
  property string bandCurrent: ""
  // The pinned band choice, or "auto" when nothing is pinned.
  property string bandSelected: "auto"
  // Bands the current AP/radio can use, from omarchy-network-band.
  property var bandAvailable: []
  // The band a pin change is in flight for, until actionProc exits.
  property string pendingBand: ""
  // While a change is in flight, show the state that was asked for rather than
  // the one still in force, so the row answers the click immediately instead of
  // after the reconnect. actionProc puts it back if the change failed.
  readonly property string bandEffective: pendingBand !== "" ? pendingBand : bandSelected
  // Whether a specific band (not Automatic) is currently pinned.
  readonly property bool bandPinned: bandEffective !== "auto"
  // Whether a band pin change is in flight.
  readonly property bool bandBusy: pendingBand !== ""

  // A band change ended, done or refused: the host should read everything
  // again, since the panel stays open through the reconnect.
  signal refreshRequested

  // Reads the DNS provider and the band again.
  function refresh() {
    if (!dnsProc.running) {
      dnsProc.command = ["bash", "-c", root.dnsCommand("")]
      dnsProc.running = true
    }
    if (!bandProc.running) {
      bandProc.command = ["omarchy-network-band"]
      bandProc.running = true
    }
  }

  // Sets the DNS provider. The pick shows chosen and busy at once
  // (selectedDnsProvider, pendingDnsProvider). One that lands while
  // actionProc is busy with an earlier pick or a band pin is queued, the
  // latest replacing any earlier one, and runs the moment that exits: the
  // last click wins (actionProc.onExited).
  function setDns(provider) {
    root.pendingDnsProvider = provider
    if (actionProc.running) {
      root.queuedDnsProvider = provider
      return
    }
    runDnsCommand(provider)
  }

  // Applies the DNS provider reported by omarchy-dns.
  function updateDns(raw) {
    var value = String(raw || "").trim()
    dnsProvider = value || "DHCP"
  }

  // Applies a freshly parsed `omarchy-network-band` sample.
  function updateBand(raw) {
    var status = Model.parseBandStatus(raw)

    // Mid-reconnect there is no connected station, so the command reports
    // nothing. Publishing that would empty the option list and unmount the
    // section on every toggle -- same guard as updateDetails.
    if (bandBusy && status.available.length === 0)
      return
    bandCurrent = status.band
    bandSelected = status.selected
    bandAvailable = status.available
  }

  // Pinning a band reassociates, but the panel deliberately stays open: the
  // reconnect is the thing you want to watch, and the details rows above
  // report it as it happens.
  function setBand(band) {
    if (!band || actionProc.running)
      return
    root.pendingBand = band
    root.actionProcKind = "band"
    actionProc.command = ["omarchy-network-band", band]
    actionProc.running = true
  }

  // Switching Automatic off has to commit to something, so it pins whatever
  // band the radio already landed on -- the reading the pills are showing.
  function toggleBandAuto() {
    if (bandSelected !== "auto") {
      setBand("auto")
      return
    }
    if (bandCurrent === "")
      return
    setBand(bandCurrent)
  }

  // Shell command to query or set the DNS provider.
  function dnsCommand(provider) {
    var command = "omarchy-dns"
    if (provider)
      command += " " + Util.shellQuote(provider)
    return command
  }

  // Starts the omarchy-dns command that sets PROVIDER.
  function runDnsCommand(provider) {
    root.actionProcKind = "dns"
    actionProc.command = ["bash", "-c", root.dnsCommand(provider)]
    actionProc.running = true
  }

  Process {
    id: dnsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateDns(text)
    }
  }

  Process {
    id: bandProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateBand(text)
    }
  }

  // Slower than detailsPoll on purpose: this shells out to nmcli several times,
  // and band availability only moves when a scan turns up a new BSSID.
  Timer {
    id: bandPoll
    interval: 4000
    repeat: true
    running: root.pollingEnabled
    onTriggered: {
      if (bandProc.running)
        return
      bandProc.command = ["omarchy-network-band"]
      bandProc.running = true
    }
  }

  // Action runner for DNS provider changes. Wi-Fi actions use the
  // Quickshell.Networking NetworkManager backend directly.
  // qmllint disable signal-handler-parameters
  Process {
    id: actionProc
    stdout: StdioCollector {
      id: actionStdout
      waitForEnd: true
    }
    stderr: StdioCollector {
      id: actionStderr
      waitForEnd: true
    }
    onExited: function (exitCode) {
      // actionProcKind says which of pendingDnsProvider/pendingBand this run
      // was actually for: once a DNS pick can queue, pendingDnsProvider may
      // already hold a newer, not-yet-run pick while a band pin is what just
      // exited, and the reverse (a queued pick isn't settled by the run it
      // queued behind -- see below).
      var kind = root.actionProcKind
      root.actionProcKind = ""
      if (kind === "band") {
        // A refused or reverted pin leaves bandSelected alone, so the pills
        // keep showing what is actually in force rather than what was asked.
        if (exitCode === 0)
          root.bandSelected = root.pendingBand
        root.pendingBand = ""
        // The panel stayed open through the reconnect, so pull fresh state now
        // instead of leaving stale readings until the next poll tick.
        root.refreshRequested()
      } else if (kind === "dns" && root.queuedDnsProvider === "") {
        if (exitCode === 0)
          root.dnsProvider = root.pendingDnsProvider
        root.pendingDnsProvider = ""
      }
      // A DNS pick queued while this ran (dns or band) runs now, last click
      // wins. When the run that just exited was itself a superseded DNS
      // pick (kind === "dns" with something queued), its result is skipped
      // above rather than wrongly applied to the newer pick's
      // pendingDnsProvider.
      if (root.queuedDnsProvider !== "") {
        let next = root.queuedDnsProvider
        root.queuedDnsProvider = ""
        root.runDnsCommand(next)
      }
    }
  }
  // qmllint enable signal-handler-parameters
}
