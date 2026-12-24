# Aranea dock

`araneadev.dock` replaces Omarchy's app dock (`omarchy.dock`). It behaves the same
and reads the same settings; the shelf, menus and marks are Aranea's, and the apps
button opens Aranea's app grid.

## Behaviour

- Pinned and running apps, minimized windows, click modes, reordering by drag,
  dragging the dock to another edge, hiding and per-workspace layouts all work as
  in Omarchy's dock. `omarchy dock` and the `dock` block in `shell.json` still
  configure it.
- A dot marks a running app, a line the active one, a hollow dot one that is
  minimized, and a pulsing dot one that is starting.
- Right-click an app for its actions, or the spider for the dock's settings.
- `omarchy.dock refresh` and `omarchy.dock apps` answer as before. Aranea's app grid
  (`araneadev.menu`) takes the `apps` call; the dock answers it only while the grid
  is not loaded, and then opens the menu.
- With **Clear** as background there is no shelf, only icons.
- An app is added with **Keep in dock** in the app grid. Dragging one from the grid
  onto the dock is the one thing Omarchy's dock does that this one does not.

## How it reaches the rest

The host gives a plugin neither `shell.json` nor its app library:

- `DockConfig.qml` reads the user's and Omarchy's `shell.json` itself.
- The app grid answers `araneadev.apps` with `open`, `close`, `toggle`, `launch` and
  `icon`. The dock asks through `IpcRegistry`, so either plugin may load first.
- The layer is still called `omarchy-dock`, which `omarchy-dock sync-glass` blurs.

## Files

- `Dock.qml`: the service. `DockScreens.qml` and `DockWindow.qml` put a window on
  every monitor; `DockSurface.qml` is what it draws.
- `DockApps.qml`, `DockLaunches.qml`, `DockFocus.qml`, `DockLayouts.qml`: apps and
  pins, starting apps, bringing windows forward, workspace layouts.
- `DockShelf.qml`, `DockStrip.qml`, `DockSlot.qml`, `DockAppsSlot.qml`,
  `DockAppSlot.qml`, `DockAppIcon.qml`, `DockMark.qml`: the shelf and its icons.
- `DockMenus.qml`, `DockMenuCard.qml`, `DockMenuRow.qml`: the right-click menus.
- `DockReveal.qml`, `DockDrag.qml`, `DockMover.qml`, `DockMovePreview.qml`: hiding,
  reordering and moving to another edge.
- `DockLogic.js`, `DockItems.js`: the pure geometry and list logic.
