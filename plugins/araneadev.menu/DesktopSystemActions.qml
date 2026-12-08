// Persistent owner for system quick-actions (night light, keep awake, power
// profiles, VPN, motion, Straylight glass, and screensaver). Closing search
// releases observations without cancelling accepted commands.
import QtQuick
import Quickshell.Io
import "../araneadev.shared" as Aranea
import "../araneadev.shared/NmcliTerse.js" as NmcliTerse

Item {
  id: owner
  // Whether search wants fresh observations.
  property bool active: false
  // Disable host observations when fixtures supply their own snapshots.
  property bool observationsEnabled: true
  // Inert capture mode refuses reads and mutations.
  property bool showcaseActive: false
  // Installed motion script path; never assembled from search input.
  property string motionPath: Aranea.RuntimePaths.themeRoot + "/scripts/aranea-motion"
  // Installed Straylight glass script path; never assembled from search input.
  property string glassPath: Aranea.RuntimePaths.themeRoot + "/scripts/aranea-glass"
  // Observed capability snapshots.
  property var systemState: ({
      nightlight: {
        available: false
      },
      stayawake: {
        available: false
      },
      power: {
        available: false
      },
      vpn: {
        available: false
      },
      motion: {
        available: false
      },
      glass: {
        available: false
      },
      screensaver: {
        available: false
      }
    })
  // Whether a read batch is currently in flight.
  property bool readInFlight: false
  // Argument-array process boundary shared by reads and mutations.
  property var runner: function (argv, done) {
    var process = processFactory.createObject(owner, {
      command: argv,
      completion: done
    }) as CommandProcess
    process.startRequested = true
    process.running = true
  }
  // Notifies DesktopActionController when system state updates.
  signal snapshotChanged
  // Reports a request outcome once with its generation identity.
  signal completed(string family, string requestId, bool succeeded, string message)

  component CommandProcess: Process {
    id: process
    property var completion
    property bool startRequested: false
    property bool startedSuccessfully: false
    property bool finished: false
    function finish(code, stdout, stderr) {
      if (finished)
        return
      finished = true
      completion(code, stdout, stderr)
      process.destroy()
    }
    onStarted: startedSuccessfully = true
    onRunningChanged: if (startRequested && !running && !startedSuccessfully)
      finish(-1, "", "Could not start command")
    stdout: StdioCollector {
      id: output
    }
    stderr: StdioCollector {
      id: diagnostics
    }
    // qmllint disable signal-handler-parameters
    onExited: function (code) {
      finish(code, output.text, diagnostics.text)
    }
    // qmllint enable signal-handler-parameters
  }

  // Factory retained for the injectable system-command boundary.
  property Component processFactory: Component {
    CommandProcess {}
  }

  onSystemStateChanged: snapshotChanged()
  onActiveChanged: {
    if (active && observationsEnabled && !showcaseActive)
      refresh()
  }

  // Returns the latest observed system capabilities.
  function snapshot(): var {
    return systemState
  }

  // Parses nightlight JSON into a snapshot object.
  function parseNightlight(text): var {
    try {
      let parsed = JSON.parse(String(text || ""))
      if (parsed && typeof parsed === "object" && typeof parsed.enabled === "boolean") {
        let temp = typeof parsed.temperature === "number" && isFinite(parsed.temperature) ? parsed.temperature : null
        return {
          available: true,
          enabled: parsed.enabled,
          caption: parsed.enabled && temp !== null ? temp + " K" : "Off"
        }
      }
    } catch (e) {}
    return {
      available: false
    }
  }

  // Parses `omarchy-shell idle status` JSON.
  function parseStayAwake(text): var {
    try {
      let parsed = JSON.parse(String(text || ""))
      if (parsed && typeof parsed === "object" && typeof parsed.stayAwake === "boolean") {
        return {
          available: true,
          enabled: parsed.stayAwake,
          appInhibited: parsed.appInhibited === true
        }
      }
    } catch (e) {}
    return {
      available: false
    }
  }

  // Parses `omarchy-powerprofiles-list --active-state`.
  function parsePowerProfiles(text): var {
    var lines = String(text || "").split("\n")
    var profiles = []
    var active = ""
    for (let i = 0; i < lines.length; i++) {
      let line = lines[i].trim()
      if (!line)
        continue
      let parts = line.split(/\s+/)
      let name = parts[0]
      if (!name)
        continue
      profiles.push(name)
      if (parts[1] === "active" || parts[1] === "*")
        active = name
    }
    return profiles.length > 0 ? {
      available: true,
      profiles: profiles,
      active: active
    } : {
      available: false
    }
  }

  // Parses `nmcli -t -f NAME,TYPE,DEVICE connection show` for VPN profiles.
  function parseVpnProfiles(text): var {
    var lines = String(text || "").split("\n")
    var profiles = []
    for (let i = 0; i < lines.length; i++) {
      let cols = NmcliTerse.splitTerse(lines[i])
      if (!cols || cols.length < 3)
        continue
      let name = String(cols[0] || "").trim()
      let kind = String(cols[1] || "").trim().toLowerCase()
      let dev = String(cols[2] || "").trim()
      if (!name || (kind !== "vpn" && kind !== "wireguard"))
        continue
      profiles.push({
        name: name,
        connected: dev !== "" && dev !== "--"
      })
    }
    return profiles.length > 0 ? {
      available: true,
      profiles: profiles
    } : {
      available: false
    }
  }

  // Runs one parallel read pass over all supported system capabilities.
  function refresh(): void {
    if (readInFlight || !observationsEnabled || showcaseActive)
      return
    readInFlight = true
    var next = {
      nightlight: {
        available: false
      },
      stayawake: {
        available: false
      },
      power: {
        available: false
      },
      vpn: {
        available: false
      },
      motion: {
        available: false
      },
      glass: {
        available: false
      },
      screensaver: {
        available: false
      }
    }
    var remaining = 7
    function finishOne() {
      remaining -= 1
      if (remaining === 0) {
        readInFlight = false
        systemState = next
      }
    }
    runner(["omarchy-toggle-nightlight", "--status"], function (code, stdout) {
      if (code === 0)
        next.nightlight = parseNightlight(stdout)
      finishOne()
    })
    runner(["omarchy-shell", "idle", "status"], function (code, stdout) {
      if (code === 0)
        next.stayawake = parseStayAwake(stdout)
      finishOne()
    })
    runner(["omarchy-powerprofiles-list", "--active-state"], function (code, stdout) {
      if (code === 0)
        next.power = parsePowerProfiles(stdout)
      finishOne()
    })
    runner(["nmcli", "-t", "-f", "NAME,TYPE,DEVICE", "connection", "show"], function (code, stdout) {
      if (code === 0)
        next.vpn = parseVpnProfiles(stdout)
      finishOne()
    })
    runner([motionPath, "status"], function (code, stdout) {
      if (code === 0) {
        let text = String(stdout || "")
        next.motion = {
          available: true,
          enabled: text.indexOf("motion: on") >= 0
        }
      }
      finishOne()
    })
    runner([glassPath, "status"], function (code, stdout) {
      if (code === 0) {
        let text = String(stdout || "")
        next.glass = {
          available: true,
          applied: text.indexOf("glass: applied") >= 0
        }
      }
      finishOne()
    })
    runner(["sh", "-c", "command -v omarchy-launch-screensaver >/dev/null 2>&1"], function (code) {
      next.screensaver = {
        available: code === 0
      }
      finishOne()
    })
  }

  // Dispatches one validated system action and confirms on process exit.
  function request(family: string, actionId: string, requestId: string): bool {
    if (showcaseActive || !requestId)
      return false
    var argv = null
    var failMessage = "Could not complete action"
    if (family === "nightlight") {
      argv = ["omarchy-toggle-nightlight"]
      failMessage = "Could not toggle Night Light"
    } else if (family === "stayawake") {
      let enableKeepAwake = !(systemState.stayawake && systemState.stayawake.enabled === true)
      argv = ["omarchy-shell", "idle", enableKeepAwake ? "disable" : "enable"]
      failMessage = "Could not toggle Keep Awake"
    } else if (family === "power") {
      let profile = actionId.slice(6)
      if (!profile)
        return false
      argv = ["omarchy-powerprofiles-set", "ac", profile]
      failMessage = "Could not change power profile"
    } else if (family === "vpn") {
      let vpnName = actionId.slice(4)
      if (!vpnName)
        return false
      let profiles = systemState.vpn && Array.isArray(systemState.vpn.profiles) ? systemState.vpn.profiles : []
      let found = null
      for (let i = 0; i < profiles.length; i++) {
        if (profiles[i] && profiles[i].name === vpnName) {
          found = profiles[i]
          break
        }
      }
      if (!found)
        return false
      argv = ["nmcli", "connection", found.connected ? "down" : "up", "id", vpnName]
      failMessage = "Could not change VPN connection"
    } else if (family === "motion") {
      let nextMotion = !(systemState.motion && systemState.motion.enabled === true)
      argv = [motionPath, nextMotion ? "on" : "off"]
      failMessage = "Could not change desktop animations"
    } else if (family === "glass") {
      argv = [glassPath, "apply"]
      failMessage = "Could not apply Straylight glass"
    } else if (family === "screensaver") {
      argv = ["omarchy-launch-screensaver"]
      failMessage = "Could not start screensaver"
    }
    if (!argv)
      return false
    runner(argv, function (code) {
      owner.completed(family, requestId, code === 0, code === 0 ? "" : failMessage)
      owner.refresh()
    })
    return true
  }
}
