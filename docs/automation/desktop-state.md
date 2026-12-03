# Desktop state and panel routes

With this page your tool reads what the desktop is doing, opens a panel, and saves
a wallpaper schedule.

## Read the state

Wallpaper status/catalog and package checks use JSON documents rather than the
lifecycle JSONL stream:

```bash
scripts/aranea-wallpaper list --json
scripts/aranea-wallpaper status --json
scripts/aranea-update-status
scripts/aranea-settings status --json
```

Wallpaper catalog entries include stable `id`, human `label`, absolute `path`,
and `available`. Signal Shrine has ID `signal-shrine`; labels such as Neural Deck
and Ghost in the Wire keep legacy IDs `cockpit` and `monochrome`. Refer to
[Wallpapers](../customize/wallpapers.md#choose-one-from-a-terminal) for the map of all thirty.
Status reports the observed active wallpaper, rather than a last requested choice.
Package checks report `updates`, `rebootRequired`, and an optional `error`, with a
nonzero exit on an unavailable source. They never install packages.

## Open a panel

The live shell retains native IPC entry points for consolidated tabs:

```bash
omarchy-shell omarchy.network show
omarchy-shell aranea.vpn show
omarchy-shell omarchy.bluetooth show
omarchy-shell omarchy.power showPage display
omarchy-shell omarchy.power showPage health
omarchy-shell omarchy.agents selection
omarchy-shell omarchy.agents select codex
```

VPN/Bluetooth open their Network page while hosted, and standalone controls
otherwise. `showPage` returns `ok`, `invalid`, or `unavailable`. Agents `selection`
returns preferred/active provider IDs; `select` persists an available Usage
provider, returning `unavailable` if undiscovered or `refused` during an inert
capture/showcase. These routes open panels or select display preferences; they do
not connect a VPN, toggle Bluetooth, or resolve a Health issue.
Their return strings are native IPC responses, not lifecycle JSONL events.

## Save a wallpaper schedule

Settings status exposes sorted `state.schedule.entries` objects with `time` and
`wallpaper` fields. Save one or more unique local `HH:MM` times with available
catalog IDs:

```bash
scripts/aranea-settings configure schedule --entries '[{"time":"07:00","wallpaper":"day"},{"time":"20:00","wallpaper":"signal-shrine"}]' --json
```

The Settings adapter delegates to `aranea-wallpaper schedule configure --entries`.
The legacy `configure schedule DAWN DAY DUSK NIGHT --json` interface remains
supported. Saving entries and enabling the schedule are separate operations.
