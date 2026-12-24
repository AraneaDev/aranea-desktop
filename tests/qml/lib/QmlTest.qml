// Minimal assertion helper for the offscreen QML behaviour tests
// (tests/qml-behaviour.test.sh reads the QMLTEST lines it prints).
import QtQuick

Item {
  id: t

  // Checks that failed so far.
  property int failures: 0

  // Reports NAME as passed when COND is true, failed otherwise.
  function check(cond, name) {
    if (cond) {
      console.log("QMLTEST PASS " + name)
    } else {
      failures += 1
      console.log("QMLTEST FAIL " + name)
    }
  }

  // Reports NAME as skipped, with the REASON it cannot run here (e.g. the
  // offscreen software scene graph has no shaders). Neither a pass nor a
  // failure; the runner counts and shows it.
  function skip(name, reason) {
    console.log("QMLTEST SKIP " + name + ": " + reason)
  }

  // JSON with object keys sorted. Since Qt 6.12 a var signal parameter
  // arrives as a converted map: keys sorted, nested arrays as sequence
  // objects that fail Array.isArray. Neither is part of any contract under
  // test, so both compare as plain JSON. Array order still counts.
  function canonical(value) {
    return JSON.stringify(value, function (key, v) {
      if (!v || typeof v !== "object" || Array.isArray(v))
        return v
      if (typeof v.length === "number" && Object.keys(v).every(function (k) {
        return /^\d+$/.test(k)
      }))
        return Array.prototype.slice.call(v)
      var sorted = {}
      Object.keys(v).sort().forEach(function (k) {
        sorted[k] = v[k]
      })
      return sorted
    })
  }

  // Compares two values as JSON and reports NAME, with both values on failure.
  function equal(actual, expected, name) {
    var a = canonical(actual)
    var e = canonical(expected)
    if (a === e) {
      console.log("QMLTEST PASS " + name)
    } else {
      failures += 1
      console.log("QMLTEST FAIL " + name + ": got " + a + ", expected " + e)
    }
  }

  // Runs FN after DELAY ms (file writes, timers, Qt.callLater work); an
  // exception fails the test and ends the run.
  function step(delay, fn) {
    var timer = Qt.createQmlObject('import QtQuick; Timer {}', t)
    timer.interval = delay
    timer.triggered.connect(function () {
      try {
        fn()
      } catch (e) {
        failures += 1
        console.log("QMLTEST FAIL exception: " + e)
        done()
      }
      timer.destroy()
    })
    timer.start()
  }

  // Polls COND every 50 ms and runs FN once it returns true (file loads,
  // processes, Qt.callLater work), however slow the machine. After TIMEOUT
  // ms without it (never less than 15 s: a loaded machine is slow, not
  // broken, and a passing wait ends at once) NAME fails and the run ends. An exception in FN fails
  // the test like in step().
  function waitFor(cond, timeout, name, fn) {
    var started = Date.now()
    timeout = Math.max(timeout, 15000)
    var timer = Qt.createQmlObject('import QtQuick; Timer { interval: 50; repeat: true }', t)
    timer.triggered.connect(function () {
      var ready = false
      try {
        ready = !!cond()
      } catch (e) {
        ready = false
      }
      if (!ready && Date.now() - started < timeout)
        return
      timer.stop()
      timer.destroy()
      if (!ready) {
        failures += 1
        console.log("QMLTEST FAIL " + name + " (timed out after " + timeout + " ms)")
        done()
        return
      }
      try {
        fn()
      } catch (e) {
        failures += 1
        console.log("QMLTEST FAIL exception: " + e)
        done()
      }
    })
    timer.start()
  }

  // Ends the test run; the runner stops quickshell when it sees this line.
  function done() {
    console.log("QMLTEST DONE " + failures)
  }

  // ROOT's data (every declared child, visual or not, e.g. Items,
  // Animations, Timers) plus its contentItem where that isn't already among
  // them: a Flickable's contentItem is one of its own data children, so
  // pushing it unconditionally would visit its subtree twice.
  function childrenOf(root) {
    var kids = []
    if (root.data)
      for (var i = 0; i < root.data.length; i++)
        kids.push(root.data[i])
    if (root.contentItem && kids.indexOf(root.contentItem) < 0)
      kids.unshift(root.contentItem)
    return kids
  }

  // Depth-first search over ROOT's data (every declared child, visual or
  // not, e.g. Items, Animations, Timers) and contentItem, where present,
  // for the first descendant whose objectName is NAME; null when none
  // matches.
  function findChild(root, name) {
    if (!root)
      return null
    var kids = childrenOf(root)
    for (var j = 0; j < kids.length; j++) {
      var kid = kids[j]
      if (!kid)
        continue
      if (kid.objectName === name)
        return kid
      var found = findChild(kid, name)
      if (found)
        return found
    }
    return null
  }

  // Depth-first search over ROOT's data (every declared child, visual or
  // not, e.g. Items, Animations, Timers) and contentItem, where present,
  // for every descendant whose objectName is NAME, in depth-first order.
  function findChildren(root, name) {
    var matches = []
    if (!root)
      return matches
    var kids = childrenOf(root)
    for (var j = 0; j < kids.length; j++) {
      var kid = kids[j]
      if (!kid)
        continue
      if (kid.objectName === name)
        matches.push(kid)
      matches = matches.concat(findChildren(kid, name))
    }
    return matches
  }
}
