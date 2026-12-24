# Aranea bar

`araneadev.bar` is the Aranea composition of the Omarchy status bar. Its
manifest exposes `Bar.qml` as the `bar` entry point and declares the plugin as
a clone of `omarchy.bar`.

## Responsibilities

- Compose the left, center, and right bar sections.
- Provide the Aranea token-backed bar surface and drag behavior.
- Load configured modules through the Omarchy bar contract.
- Keep module placement and visibility in `bar.layout` from
  `~/.config/omarchy/shell.json`.

The bar is a composition root. Shared visual contracts belong in
`../araneadev.shared/`; bar-specific layout and host integration stay here.

## Entry points and components

- `Bar.qml` holds the bar's state and the calls Omarchy's shell and widgets make.
- `BarWindow.qml` is one monitor's bar; `BarTooltipWindow.qml` and
  `TooltipBubble.qml` draw its tooltip.
- `BarSections.qml`, `BarCenterModules.qml` and `BarModuleList.qml` lay out the
  configured modules; `BarModuleSlot.qml` loads one of them.
- `BarPanelRouter.qml` finds the live widget for a plugin id and opens, closes
  and steps through panels.
- `BarPluginApis.qml` is the bar as plugins see it, one object each.
- `BarClicks.qml` decides which part of a widget a press lands on.
- `BarTooltip.qml` decides when the tooltip shows.
- `BarDrag.qml` moves widgets and the bar; `BarDragGhost.qml`,
  `BarDragOverlay.qml` and `BarMoveGhost.qml` show where they would land.
- `CenterGestureArea.qml` handles gestures on the bar's empty space.
- `CustomCommandModule.qml` renders user-defined command modules.
- `BarForegroundController.qml` picks a readable text colour over the wallpaper.
- `ScreenMoveRemap.qml` remaps the bar when its monitor moves in the layout
  (Omarchy 4.6 dropped its own copy).
- `BarModel.js` owns pure layout, move and configuration rules.

## Configuration

The everyday right-hand controls are Network, Audio, Health and
Notifications. Network contains Wi-Fi, VPN and Bluetooth; Audio contains output
and microphone controls, with a capture-only microphone badge; Health shows
resources and open issues in its own dropdown. Power, Display and Agents are
Omarchy's own widgets. The app tray stays behind its disclosure. Separate child
controls remain available when their owning panel is absent.

Connections uses a linked-node symbol for Network, VPN and Bluetooth, and its
tooltip names what it contains.

The host supplies `barConfig`. The supported layout shape is:

```json
{
  "bar": {
    "position": "top",
    "transparent": false,
    "centerAnchor": "araneadev.clock",
    "layout": {
      "left": [{ "id": "araneadev.menu" }],
      "center": [],
      "right": [{ "id": "araneadev.notifications" }]
    }
  }
}
```

The bar is a floating Straylight slab: cut corners, a mint outline, a lit top
edge (a side bar lights its inner side), inset from the screen edge (the inset
counts towards the space kept clear of windows). `transparent` chooses the
green glass slab (the default) or the solid green slab; either way the text uses the theme colour, because the slab is
always dark enough to read over the wallpaper.

Use the host commands for user configuration. Do not hard-code module order
or user paths in QML. Plugin availability and per-section visibility are
separate concerns.

## Plugin code reloads

The bar's persistent companion service watches the user plugin directory and requests a native
Quickshell configuration reload when plugin files change. This refreshes QML and
JavaScript imports while keeping the shell process. It survives stock Omarchy temporarily unmounting the bar during a rescan.
The adapter ships with Aranea;
packaged Omarchy files are unchanged.

Reloads wait until Aranea's lock and polkit services are ready and idle. Only
boolean activity flags are shared. Git metadata and hidden staging files are
ignored. Separate preview/test shells do not start the watcher.

For an explicit reload, run `omarchy-shell aranea.reload reload`; it returns
`queued` or `deferred`. `omarchy-shell aranea.reload status` reports pending state.
The normal installer restarts the shell once when deploying updated plugin files,
which also activates this adapter on the first install.

## Validation

The `bar-*` tests under `tests/qml/` and `tests/js/` cover the parts;
`tests/native-rendering.test.sh` runs the real windows in a private compositor.
Run:

```bash
tests/qml-behaviour.test.sh bar-components bar-surface-components bar-drag
tests/native-rendering.test.sh bar
tests/run plugin-state
tests/plugin-reload.test.sh
tests/plugin-reload-host.test.sh
```
