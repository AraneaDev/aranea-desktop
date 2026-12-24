// The left, center and right modules, laid along a horizontal or vertical bar.
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons

Loader {
  id: sections

  // The bar (Bar.qml).
  required property var bar

  sourceComponent: bar.vertical ? verticalBar : horizontalBar

  Component {
    id: horizontalBar

    Item {
      anchors.fill: parent

      // Declared first so the side modules sit above it: gestures and the
      // center hover work on all empty bar space, as in the stock bar.
      BarCenterModules {
        bar: sections.bar
        anchors.fill: parent
      }

      BarModuleList {
        bar: sections.bar
        entries: sections.bar.layoutEntries("left")
        region: "left"
        fixedEdge: "start"
        anchors.left: parent.left
        anchors.leftMargin: Style.space(15)
        anchors.verticalCenter: parent.verticalCenter
      }

      BarModuleList {
        bar: sections.bar
        entries: sections.bar.layoutEntries("right")
        region: "right"
        fixedEdge: "end"
        anchors.right: parent.right
        anchors.rightMargin: Style.space(15)
        anchors.verticalCenter: parent.verticalCenter
      }
    }
  }

  Component {
    id: verticalBar

    Item {
      anchors.fill: parent

      BarCenterModules {
        bar: sections.bar
        anchors.fill: parent
      }

      BarModuleList {
        bar: sections.bar
        entries: sections.bar.layoutEntries("left")
        region: "left"
        fixedEdge: "start"
        anchors.top: parent.top
        anchors.topMargin: Style.space(8)
        anchors.horizontalCenter: parent.horizontalCenter
      }

      BarModuleList {
        bar: sections.bar
        entries: sections.bar.layoutEntries("right")
        region: "right"
        fixedEdge: "end"
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(8)
        anchors.horizontalCenter: parent.horizontalCenter
      }
    }
  }
}
