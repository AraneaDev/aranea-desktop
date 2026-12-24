// Real command/poll lifetime: never overlap a slow read or cancel it on close.
// qmltest: serial (timer and poll timing fail on a loaded machine)
import QtQuick
import Quickshell
import "lib"
import "plugins/araneadev.network" as Network

ShellRoot {
  QmlTest {
    id: t
  }
  NetworkFixture {
    id: fixture
  }
  Network.NetworkTelemetry {
    id: telemetry
  }
  // One link's portal is kept from a current read only.
  function portalChecks() {
    fixture.configure({
      delay: 0,
      response: "iface\twlan0\nportal_iface\twlan0"
    }, function () {
      telemetry.refresh()
      t.waitFor(function () {
        return telemetry.portalIface === "wlan0"
      }, 2000, "a details read reports the link with a portal", function () {
        telemetry.invalidatePortal()
        t.waitFor(function () {
          return telemetry.portalIface === ""
        }, 1000, "a link change forgets the portal", function () {
          telemetry.updateDetails("iface\twlan0\nportal_iface\twlan0")
          t.equal(telemetry.portalIface, "", "a read from before the link change cannot restore it")
          t.done()
        })
      })
    })
  }
  Component.onCompleted: fixture.configure({
    delay: 3,
    started: 0,
    finished: 0,
    response: "iface\twlan0\nrx_bytes\t100\ntx_bytes\t50\ninternet_ping_ms\t12"
  }, function () {
    telemetry.connectivity = "limited"
    telemetry.updateDetails("iface\twlan0\ninternet_ping_ms\t")
    t.check(!telemetry.hasInternetPing, "limited Internet probe is unreadable")
    t.equal(telemetry.internetPingSamples, [null], "restricted telemetry retains latency history")
    telemetry.resetMeasurements()
    telemetry.connectivity = "unknown"
    telemetry.refresh()
    telemetry.refresh()
    telemetry.pollingEnabled = true
    t.waitFor(function () {
      return fixture.state.started === 1
    }, 1500, "explicit refresh starts the real details command", function () {
      t.step(1700, function () {
        t.equal(fixture.state.started, 1, "refresh and poll cannot overlap an in-flight details read")
        t.equal(fixture.state.finished, 0, "details read is still pending when polling is disabled")
        telemetry.pollingEnabled = false
        telemetry.resetMeasurements()
        telemetry.resetLinkHistory()
        t.waitFor(function () {
          // Only this read carries traffic counters.
          return telemetry.info.rx_bytes === "100" && fixture.state.finished === 1
        }, 2000, "in-flight read survives polling being disabled", function () {
          t.equal(telemetry.internetPingLatency, 12, "late closed result still updates ping measurements")
          t.equal(telemetry.linkHistory, [], "late closed result cannot refill graph history")
          t.step(1700, function () {
            t.equal(fixture.state.started, 1, "disabled polling does not launch another command")
            fixture.configure({
              delay: 0,
              response: "iface\teth0\nrx_bytes\t9000\ntx_bytes\t4000\ninternet_ping_ms\t24"
            }, function () {
              telemetry.pollingEnabled = true
              t.waitFor(function () {
                return telemetry.info.iface === "eth0"
              }, 2500, "reenabling polling reads the next connection", function () {
                telemetry.pollingEnabled = false
                t.equal(telemetry.downloadRate, 0, "polled interface switch starts rate calculation from zero")
                t.equal(telemetry.internetPingSamples, [24], "polled interface switch resets ping history")
                t.equal(telemetry.linkHistory, [
                  {
                    iface: "eth0",
                    rx: 0,
                    tx: 0
                  }
                ], "polled result records the updated interface and rates")
                portalChecks()
              })
            })
          })
        })
      })
    })
  })
}
