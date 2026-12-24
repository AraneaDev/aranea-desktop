// The dock's windows: one dock and one move preview for every monitor.
// Created by Dock.qml; tests draw DockSurface directly.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Item {
  id: screens

  // The dock's state (Dock.qml).
  required property var dock

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DockWindow {
        required property var modelData

        screen: modelData
        dock: screens.dock
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DockMovePreview {
        required property var modelData

        screen: modelData
        showOn: modelData
        dock: screens.dock
      }
    }
  }
}
