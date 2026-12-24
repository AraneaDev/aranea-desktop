// The center modules: around one that stays exactly centered (centerAnchor in
// shell.json), or centered as a group without it. The empty space takes the
// bar's own gestures.
pragma ComponentBehavior: Bound
import QtQuick
import "BarModel.js" as BarModel

Item {
  id: centerRoot

  // The bar (Bar.qml).
  required property var bar
  // The center entries, in order.
  property var entries: centerRoot.bar.layoutEntries("center")
  // Where the anchor sits among them, -1 without one.
  readonly property int anchorIndex: BarModel.entryIndex(entries, bar.centerAnchor)
  // Whether one of them stays exactly centered, with the others beside it.
  readonly property bool hasAnchor: anchorIndex !== -1
  // The centered entry, or null.
  readonly property var anchorEntry: hasAnchor ? entries[anchorIndex] : null

  Loader {
    anchors.fill: parent
    sourceComponent: centerRoot.bar.vertical ? verticalCenterModules : horizontalCenterModules
  }

  Component {
    id: horizontalCenterModules

    Item {
      anchors.fill: parent

      CenterGestureArea {
        bar: centerRoot.bar
        anchors.fill: parent
      }

      BarModuleList {
        id: unanchoredCenter
        bar: centerRoot.bar
        visible: !centerRoot.hasAnchor
        entries: centerRoot.entries
        region: "center"
        anchors.centerIn: parent
      }

      BarModuleList {
        bar: centerRoot.bar
        visible: centerRoot.hasAnchor
        entries: BarModel.entriesBefore(centerRoot.entries, centerRoot.bar.centerAnchor)
        region: "center"
        fixedEdge: "end"
        anchors.right: centerAnchorModule.left
        anchors.verticalCenter: centerAnchorModule.verticalCenter
      }

      BarModuleSlot {
        id: centerAnchorModule
        owner: centerRoot.bar
        visible: centerRoot.hasAnchor
        entry: centerRoot.anchorEntry
        region: "center"
        anchors.centerIn: parent
      }

      BarModuleList {
        bar: centerRoot.bar
        visible: centerRoot.hasAnchor
        entries: BarModel.entriesAfter(centerRoot.entries, centerRoot.bar.centerAnchor)
        region: "center"
        fixedEdge: "start"
        anchors.left: centerAnchorModule.right
        anchors.verticalCenter: centerAnchorModule.verticalCenter
      }
    }
  }

  Component {
    id: verticalCenterModules

    Item {
      anchors.fill: parent

      CenterGestureArea {
        bar: centerRoot.bar
        anchors.fill: parent
      }

      BarModuleList {
        id: unanchoredVerticalCenter
        bar: centerRoot.bar
        visible: !centerRoot.hasAnchor
        entries: centerRoot.entries
        region: "center"
        anchors.centerIn: parent
      }

      BarModuleList {
        bar: centerRoot.bar
        visible: centerRoot.hasAnchor
        entries: BarModel.entriesBefore(centerRoot.entries, centerRoot.bar.centerAnchor)
        region: "center"
        fixedEdge: "end"
        anchors.bottom: verticalCenterAnchorModule.top
        anchors.horizontalCenter: verticalCenterAnchorModule.horizontalCenter
      }

      BarModuleSlot {
        id: verticalCenterAnchorModule
        owner: centerRoot.bar
        visible: centerRoot.hasAnchor
        entry: centerRoot.anchorEntry
        region: "center"
        anchors.centerIn: parent
      }

      BarModuleList {
        bar: centerRoot.bar
        visible: centerRoot.hasAnchor
        entries: BarModel.entriesAfter(centerRoot.entries, centerRoot.bar.centerAnchor)
        region: "center"
        fixedEdge: "start"
        anchors.top: verticalCenterAnchorModule.bottom
        anchors.horizontalCenter: verticalCenterAnchorModule.horizontalCenter
      }
    }
  }
}
