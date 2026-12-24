// Brings a window to the front of the workspace the user is on. A minimized
// one first comes back to that workspace, without animating in.
import QtQuick
import Quickshell.Hyprland

Item {
  id: focuser

  // Runs a Hyprland dispatcher.
  required property var dispatch
  // The workspace in front of the user, or -1.
  property int workspaceId: Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace ? Hyprland.focusedMonitor.activeWorkspace.id : -1
  // Windows restored without animation, whose setting is still to be undone.
  property var unanimated: []

  // Focuses a window and raises it when it floats.
  function bringForward(window): void {
    var address = String(window.address || "").trim()
    if (address && address.indexOf("0x") !== 0)
      address = "0x" + address
    if (!/^0x[0-9a-f]+$/i.test(address)) {
      window.toplevel.activate()
      return
    }
    if (window.minimized && !focuser.restore(address))
      return
    focuser.dispatch("hl.dsp.focus({ window = \"address:" + address + "\" })")
    // Raising a tiled window also changes the order cycle_next walks.
    focuser.dispatch(`function()
      local window = hl.get_window("address:${address}")
      if window and window.floating then
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = window }))
      end
    end`)
  }

  // Moves a minimized window back; false when there is no workspace to move to.
  function restore(address: string): bool {
    if (!(focuser.workspaceId >= 1))
      return false
    focuser.setUnanimated(address, "1")
    focuser.dispatch("hl.dsp.window.move({ workspace = \"" + focuser.workspaceId + "\", window = \"address:" + address + "\" })")
    if (focuser.unanimated.indexOf(address) < 0)
      focuser.unanimated = focuser.unanimated.concat([address])
    animateAgain.restart()
    return true
  }

  // Turns a window's animations off ("1") or back to normal ("unset").
  function setUnanimated(address: string, value: string): void {
    focuser.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"" + value + "\", window = \"address:" + address + "\" })")
  }

  // Gives every restored window its animations back.
  function flush(): void {
    animateAgain.stop()
    var addresses = focuser.unanimated
    focuser.unanimated = []
    addresses.forEach(function (address) {
      focuser.setUnanimated(address, "unset")
    })
  }

  Timer {
    id: animateAgain
    interval: 400
    onTriggered: focuser.flush()
  }

  // A dock that goes within that time leaves no window without animations.
  Component.onDestruction: focuser.flush()
}
