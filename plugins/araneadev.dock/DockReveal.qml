// When an auto-hidden dock is out. It waits off screen until the pointer
// reaches its edge, and stays while the pointer, a menu or a drag still needs
// it. As it comes, the dock stays out on an empty workspace, where it is the
// way to start something, and hides once there is a window. A maximized window
// hides it whatever the setting, so it can still be called up.
import QtQuick

Item {
  id: reveal

  // When the dock is out: always, first-app, hidden or off.
  required property string visibility
  // Whether the workspace has a window.
  required property bool occupied
  // Whether a window is maximized.
  required property bool maximized
  // Whether the pointer is on the dock or its edge.
  required property bool hovered
  // Whether a menu or a drag needs the dock.
  required property bool busy

  // Whether the dock hides on its own now.
  readonly property bool autohide: reveal.visibility === "hidden" || reveal.maximized || (reveal.visibility === "first-app" && reveal.occupied)
  // Whether the pointer called it up.
  property bool revealed: false
  // Whether it stays out a moment, so a dock that just moved is seen to have
  // arrived rather than vanishing as it lands.
  property bool held: false
  // Whether it is hidden behind its edge.
  readonly property bool tucked: reveal.autohide && !(reveal.revealed || reveal.busy || reveal.held)

  // Keeps the dock out for a moment.
  function hold(): void {
    reveal.held = true
    holdTimer.restart()
  }

  onAutohideChanged: reveal.revealed = false
  onHoveredChanged: reveal.leave()
  onBusyChanged: reveal.leave()

  // Hides the dock shortly, unless something needs it by then.
  function leave(): void {
    if (reveal.autohide && !reveal.hovered && !reveal.busy)
      hideTimer.restart()
  }

  Timer {
    id: hideTimer
    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: if (!reveal.hovered && !reveal.busy && !reveal.held)
      reveal.revealed = false
  }

  Timer {
    id: holdTimer
    interval: 1000
    onTriggered: {
      reveal.held = false
      reveal.leave()
    }
  }
}
