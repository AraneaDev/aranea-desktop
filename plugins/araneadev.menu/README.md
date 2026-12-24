# Aranea menu

`araneadev.menu` is the command menu and its bar launcher. The manifest exposes
`Menu.qml` as `menu` and `BarWidget.qml` as `bar-widget`.

## Responsibilities

- Load and merge the shipped menu model with user overrides.
- Resolve routes, aliases, parent paths, and visible descendants.
- Batch guard checks so rows share command and package readers.
- Search apps, menu commands, windows, workspaces, settings destinations and quick actions
  while preserving favorites and recents.
- Compose the menu window, card chrome, root tiles, result list, and app
  library.

`Menu.qml` is the composition root and the menu's core: it owns items,
display, selection, navigation, routes, and keys, and wires up the
child components below. `MenuWindow.qml` owns the window contract.
`MenuSurface.qml` draws the same production card in the window and inert previews.
`MenuModel.js` remains a stable QML-compatible facade while focused
modules own history, search, and tree traversal.

## Components

- `MenuStyle.qml` owns colors, fonts, metrics, branding paths, the root
  tiles, and the root context band (workspace and clock).
- `MenuSources.qml` loads and watches the JSONC menu sources (Omarchy's
  default menu file and the user's extension) and merges them.
- `MenuAppHistory.qml` persists favourites and recent app ids to
  `menu.json` in the Aranea state directory, builds the generated Apps
  rows, and drives the uninstall prompt.
- `MenuProviders.qml` runs the bash providers that fill submenus such as
  Fonts and Power Profile on demand, one process at a time.
- `MenuGuards.qml` batches `when:` (visibility) and `checked:` (check
  mark) bash guard evaluation into one process per (re)load.
- `MenuDmenu.qml` serves dmenu-style select/input requests: it holds the
  request, turns options into rows, and writes the answer.
- `AppGrid.qml` is the grid of every app, with `AppGridWindow.qml`,
  `AppGridCell.qml`, `AppGridMenu.qml` (right-click) and the pure
  `AppGridLogic.js`. It answers `omarchy.dock apps` (Super+Alt+Space and the
  menu's Apps row) in place of Omarchy's grid by putting its handler first in
  `IpcRegistry`, and passes `refresh` on to the dock. It also
  answers `araneadev.apps`, through which Aranea's dock (`araneadev.dock`)
  opens it, launches apps and finds icons. Dragging an app from the grid to
  the dock is replaced by "Keep in dock". `Menu.qml`
  performs the launches and uninstalls.
- `MenuLayout.js` is the pure layout math for the menu card: running
  row-list heights, the space the card can give its rows, the fold that
  ends mid-row when the rows do not fit, the scroll position that keeps the
  cursor row visible with a peek of its neighbor (`revealContentY`), and
  the screen dimension to lay the card out against before the layer
  surface reports its own size (`screenExtent`).

## Desktop search

Typing at the root searches applications, commands, open windows, workspaces,
settings sections and desktop quick actions. Results carry App, Command, Window,
Workspace, Setting or Action labels. Use `app:`, `command:`, `window:`,
`workspace:`, `setting:` or `action:` to restrict
results; unknown prefixes are ordinary text. Matching uses name and alias
substrings and whole words in descriptions. The list shows up to 50 matches;
“Refine your search” appears at the cap.

Submenu searches stay scoped. “Search everywhere” or Ctrl+F returns to root
with the query intact. Empty root tiles, Favorites, Recent, dmenu and input
answers retain their existing behavior.

Query edits select the top match. Background updates preserve the selected
identity; if it disappears, the outline clears and Enter does nothing until
an arrow, click or query edit selects a target. Activation checks the current
source again. A closed window shows “Window is no longer open” and retains the
menu. Missing compositor data removes live results while apps, commands and
settings stay usable. Settings results open a section; query text stays display data.

Quick actions toggle manual Do not disturb, choose an available audio output, or
apply an installed wallpaper. Current outputs and wallpapers are labelled. Quiet
hours and wallpaper schedules remain enabled independently of these choices.
Unavailable capabilities are omitted. Actions keep the menu open and show Pending
until the owning service confirms the change. A timeout or failure stays beside
that action; Enter retries it. Tab focuses Open audio controls or Open Appearance
when a failed selected action offers recovery, and Escape returns to the row.

`DesktopSearchSources.qml` reuses app, menu, guard, manifest and history inputs.
Only its live compositor refresh is local, active while the menu is open and
coalesced by 100 ms. `DesktopSearchLogic.js` supplies pure ranking and typed
identity resolution. Apps and commands return to the menu's existing launch,
history and navigation handlers; accepted argument-array submissions close the
menu, while failures show notices.

`DesktopActionController.qml` owns persistent requests and keyed feedback. The
notification service confirms manual DND, the keep-loaded audio service confirms
the exact output identity, and `DesktopWallpaperActions.qml` tracks the wallpaper
process and independently reads back its active manifest ID. Closing the menu
stops observation subscriptions but preserves pending confirmations.

## Logic boundaries

- `MenuModel.js` is a stable QML-compatible facade generated by
  `tools/js-facade-generator.mjs` from its sibling modules:
  `MenuPresentation.js` (display labels and row projections),
  `MenuSearch.js` (matching and ranking), `MenuTree.js` (routes,
  ancestry, visibility, and breadcrumbs), `MenuAppRows.js` (merging app
  rows into the item tree), `MenuItemParsing.js` (parsing JSONC entries
  and swapping provider rows), and `MenuGuardScript.js` (building the
  batched guard script).
- QML owns focus, navigation, and user interaction.
- The keyboard cursor and hover are separate. The cursor is the row
  Enter acts on: the top row on open and after each keystroke, so
  type-then-Enter launches the top match. It shows as the mint outline
  whenever Enter has a target: from open, after typing and after a click
  into a submenu (on its first row); never on the empty state. Only the
  keyboard moves it, and the first Down goes straight to the second row. Hover draws the menu's
  selected fill (fill only, no border, as the pickers') on the row under the pointer, and root
  tiles their tint,
  only after a real pointer move (PointerMoveGate); hover never moves the
  cursor, and the fill clears when the rows change or scroll under the
  pointer. Row and tile clicks act on the clicked item, keyed by item or
  tile id and settled (`ClickSettle`): a release on a row that holds
  another item is refused, and so is a click within 300 ms of the rows
  changing, scrolling or appearing under a still pointer. A right click
  only pins or unpins an app row; it no longer activates other rows.

Shared keyboard and panel behavior comes from `araneadev.shared`.

## Validation

Run `tests/qml-behaviour.test.sh menu menu-root menu-style menu-sources
menu-guards app-grid menu-app-history menu-providers menu-dmenu menu-components
menu-window-components menu-pointer menu-desktop-search menu-desktop-guards desktop-search-sources menu-quick-actions desktop-actions desktop-wallpaper-actions desktop-wallpaper-watch` and the menu JS suites.

Capture the actual production card without contacting the desktop:

```bash
scripts/capture-screenshots --surface menu-search-mixed --output screenshots
scripts/capture-screenshots --surface menu-search-no-match --output screenshots
scripts/capture-screenshots --surface menu-search-no-compositor --output screenshots
scripts/capture-screenshots --surface menu-search-vanished --output screenshots
scripts/capture-screenshots --surface menu-search-actions --output screenshots
scripts/capture-screenshots --surface menu-search-action-error --output screenshots
```

These use `tools/render-menu-preview` with inert fixture sources and refused
dispatch. Captures share `MenuSurface.qml` with the real layer window.
