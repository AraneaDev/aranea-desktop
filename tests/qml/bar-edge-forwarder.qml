// The inset strip between the screen edge and the floating bar slab still
// reaches the bar: a press or wheel there goes to the widget at the same
// place along the bar (Fitts's edge target), and nothing happens where no
// widget is.
import QtQuick
import QtTest
import Quickshell
import "lib"
import "plugins/araneadev.bar" as BarComponents

ShellRoot {
  QmlTest {
    id: t
  }
  TestCase {
    id: pointer
    when: false
  }
  // Buttons the fake widget was pressed with.
  property var presses: []
  // Wheel deltas the fake widget received.
  property var wheels: []
  FloatingWindow {
    visible: true
    implicitWidth: 400
    implicitHeight: 40
    Item {
      id: windowRoot
      anchors.fill: parent
      BarComponents.EdgeForwarder {
        id: forwarder
        anchors.fill: parent
        contentItem: content
        targetRect: Qt.rect(6, 6, 388, 34)
      }
      Item {
        id: content
        x: 6
        y: 6
        width: 388
        height: 34
        Row {
          x: 40
          height: parent.height
          Item {
            id: widget
            signal pressed(int button)
            signal wheelMoved(int delta)
            width: 40
            height: 34
            onPressed: function (button) {
              presses = presses.concat([button])
            }
            onWheelMoved: function (delta) {
              wheels = wheels.concat([delta])
            }
          }
        }
      }
    }
  }
  Component.onCompleted: t.step(200, function () {
    pointer.mouseClick(windowRoot, 66, 2, Qt.LeftButton)
    t.equal(presses, [Qt.LeftButton], "a press in the edge strip reaches the widget below it")
    pointer.mouseWheel(windowRoot, 66, 2, 0, -120)
    t.equal(wheels, [-120], "a wheel in the edge strip reaches the widget below it")
    pointer.mouseClick(windowRoot, 300, 2, Qt.LeftButton)
    t.equal(presses.length, 1, "the strip does nothing where no widget is")
    t.done()
  })
}
