// Actual upstream idle service: Aranea's screensaver launcher keeps or cancels its lock timer.
import QtQuick
import Quickshell
import Quickshell.Io
import "lib"
import "upstream-idle" as Idle

ShellRoot {
  QmlTest {
    id: t
  }
  QtObject {
    id: host
    property var idleConfig: ({
        screensaver: 1,
        lock: 2
      })
  }
  Idle.Service {
    id: idle
    shell: host
  }
  Process {
    id: readEffects
    command: ["cat", Quickshell.env("ARANEA_TEST_SANDBOX") + "/idle-effects"]
    stdout: StdioCollector {
      onStreamFinished: {
        t.check(text.indexOf("omarchy-launch-screensaver") >= 0, "upstream launch dispatch reached the fake external boundary")
        t.equal(text.split("omarchy-system-lock").length - 1, 1, "only the armed cycle dispatches one real Process lock action")
        t.done()
      }
    }
  }
  // Observe upstream public status without accessing or replacing its timers.
  function state() {
    return JSON.parse(idle.statusJson())
  }
  // The fixture idle monitor inside the upstream service.
  function monitor() {
    return t.childrenOf(idle).filter(function (child) {
      return child && child.respectInhibitors !== undefined && child.isIdle !== undefined
    })[0]
  }
  // Since Omarchy 4.6 the service no longer follows screensaver windows: it
  // reads the launcher process exiting as the screensaver closing, and only
  // while the user is active. Aranea's launcher hands off to its own owner and
  // exits at once, so that exit must leave an idle cycle armed.
  Component.onCompleted: t.waitFor(function () {
    return idle.idleEnabled && !!monitor()
  }, 2000, "upstream service loaded sandbox stay-awake state", function () {
    monitor().isIdle = true
    t.check(state().inIdleCycle && state().screensaverStarted && state().timers.lock, "going idle launches the screensaver and arms the lock")
    t.waitFor(function () {
      return !state().processes.screensaver
    }, 2000, "the launcher hands off and exits", function () {
      t.check(state().inIdleCycle && state().timers.lock, "a launcher exit while idle keeps the cycle armed")
      t.waitFor(function () {
        return !state().inIdleCycle && !state().timers.lock
      }, 3000, "the lock deadline ends the armed cycle", function () {
        host.idleConfig = ({
            screensaver: 1,
            lock: 10
          })
        monitor().isIdle = false
        t.step(300, function () {
          monitor().isIdle = true
          t.check(state().inIdleCycle, "a new idle period starts a new cycle")
          t.step(500, function () {
            monitor().isIdle = false
            t.check(state().inIdleCycle, "activity inside the launch grace keeps the cycle armed")
            t.waitFor(function () {
              return !state().inIdleCycle && !state().timers.lock
            }, 4000, "a user still active once the grace ends cancels the cycle", function () {
              readEffects.running = true
            })
          })
        })
      })
    })
  })
}
