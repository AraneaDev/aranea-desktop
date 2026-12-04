# Aranea workspaces

`araneadev.workspaces` is the compact workspace bar widget. Its manifest
exposes `BarWidget.qml` and places the widget in the left bar section by
default.

## Responsibilities

- Normalize Hyprland workspace and toplevel data.
- Show active, occupied, urgent, special, and standard workspaces.
- Focus a workspace, cycle visible workspaces, and open the overview panel.
- Keep the bar indicator compact while exposing meaningful workspace labels in
  the overview.

On the bar each workspace is a slanted Straylight tab (`WorkspaceTab.qml`)
with its number in mono: the focused tab is lit mint and its edge slides to
the next focused tab, an urgent tab is amber, a tab with windows has a faint
fill, and an empty tab is dim. `WorkspaceModel.tabState` picks the state.

`BarWidget.qml` is the bar entry point. `WorkspacePanelHost.qml` owns panel
hosting and `WorkspacePanel.qml` owns the overview composition, in the
Filament look: an `Aranea.DropdownHeader` and one `Aranea.NodeDeviceRow` per
workspace, keyed by workspace id.

## Logic boundaries

- `WorkspaceModel.js` owns normalization, visibility, labels, and navigation
  targets.
- QML owns compositor interaction and visual composition.
- Shared components own only reusable visual contracts.

## Validation

Run `tests/qml-behaviour.test.sh workspaces-widget workspaces-keyed panel-heights`
and the workspace JS suite.
