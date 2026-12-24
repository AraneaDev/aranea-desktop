// Stand-in for Quickshell.Bluetooth: a powered adapter that scans nothing and
// a device list the test sets. It never reaches BlueZ.
pragma Singleton
import QtQuick

QtObject {
  // The adapter the panel reads and asks to scan.
  readonly property QtObject defaultAdapter: QtObject {
    property bool enabled: true
    property bool discovering: false
  }
  // Same shape as Quickshell's object model: the devices in `values`.
  readonly property QtObject devices: QtObject {
    property var values: []
  }
}
