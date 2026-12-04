// Puts the Straylight blur back after Hyprland reloads its config. A reload
// (a config edit, an Omarchy toggle, a monitor or font change) drops the
// runtime layer rule scripts/aranea-glass adds, so the bar would go flat for
// the rest of the session. This bar only runs under the Aranea theme, so it
// re-applies without checking which theme is set. Reloads come in bursts;
// one apply follows the last.
import QtQuick
import Quickshell.Hyprland
import "../araneadev.shared" as Aranea

Item {
  id: keeper

  // Runs a shell command; the bar passes its run().
  property var runner: null
  // Quiet time after the last reload before applying.
  property int debounceMs: 400
  // The command that applies the glass.
  readonly property string applyCommand: "'" + Aranea.RuntimePaths.themeRoot + "/scripts/aranea-glass' apply >/dev/null 2>&1"

  // Starts the debounce for a Hyprland event named NAME.
  function handleEvent(name) {
    if (name === "configreloaded")
      applyTimer.restart()
  }

  Timer {
    id: applyTimer
    interval: keeper.debounceMs
    onTriggered: if (typeof keeper.runner === "function")
      keeper.runner(keeper.applyCommand)
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      keeper.handleEvent(event.name)
    }
  }
}
