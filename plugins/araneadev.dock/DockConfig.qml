// The dock's settings, read from shell.json. The host gives a plugin that
// replaces the dock no access to them, so this reads the same two files as the
// host does; `omarchy-dock` writes them.
import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea
import "DockItems.js" as Items
import "DockLogic.js" as Logic

QtObject {
  id: config

  // The user's shell.json; tests point it elsewhere.
  property string userPath: Aranea.RuntimePaths.home + "/.config/omarchy/shell.json"
  // Omarchy's own shell.json, for a user who has none.
  property string defaultsPath: Aranea.RuntimePaths.omarchyPath + "/config/omarchy/shell.json"

  // Both dock settings, parsed again on every change to either file.
  readonly property var settings: Logic.dockSettings(userFile.text, defaultsFile.text)
  // The edge the dock sits on: top, bottom, left or right.
  readonly property string position: Logic.normalizePosition(settings.dock.position)
  // Whether it runs down a side of the screen.
  readonly property bool vertical: Logic.isVertical(position)
  // When it is out: always, first-app, hidden or off.
  readonly property string visibility: Logic.normalizeVisibility(settings.dock.visibility, settings.dock.autohide)
  // Whether it stands on its shelf: auto, glassy or none.
  readonly property string background: Logic.normalizeBackground(settings.dock)
  // The saved pins, as desktop ids in dock order.
  readonly property var pins: Items.pinnedIds(settings.dock, settings.defaults)

  // Watches the user's file.
  readonly property WatchedFile userFile: WatchedFile {
    path: config.userPath
  }
  // Watches the default one.
  readonly property WatchedFile defaultsFile: WatchedFile {
    path: config.defaultsPath
  }
}
