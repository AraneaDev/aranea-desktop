// A run of module slots in one bar section, in a row or a column.
pragma ComponentBehavior: Bound
import QtQuick

Loader {
  id: moduleListRoot

  // The bar (Bar.qml).
  required property var bar
  // The entries to show, in order.
  property var entries: []
  // The bar section they belong to.
  property string region: ""
  // The edge its modules stay fixed to while they grow: the bar ends for the
  // outer sections, and the anchor's side for the lists beside it. Widgets
  // that reveal more (Omarchy's indicators and tray) grow away from it.
  property string fixedEdge: "center"

  visible: entries.length > 0
  // A hidden list must not build its modules. The center section declares
  // both an anchored and an unanchored arrangement and shows whichever
  // fits, so leaving the other one loaded mounts every center module
  // twice: two IPC handlers registered for the same target, two clocks
  // ticking, two of every timer and fetch behind them.
  active: visible && entries.length > 0
  sourceComponent: moduleListRoot.bar.vertical ? verticalModuleList : horizontalModuleList
  width: item ? item.implicitWidth : 0
  height: item ? item.implicitHeight : 0

  Component {
    id: horizontalModuleList

    Row {
      spacing: 0

      Repeater {
        model: moduleListRoot.entries

        BarModuleSlot {
          required property var modelData
          owner: moduleListRoot.bar
          entry: modelData
          region: moduleListRoot.region
          fixedEdge: moduleListRoot.fixedEdge
        }
      }
    }
  }

  Component {
    id: verticalModuleList

    Column {
      spacing: 0

      Repeater {
        model: moduleListRoot.entries

        BarModuleSlot {
          required property var modelData
          owner: moduleListRoot.bar
          entry: modelData
          region: moduleListRoot.region
          fixedEdge: moduleListRoot.fixedEdge
        }
      }
    }
  }
}
