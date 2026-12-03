# Automation

Aranea's scripts can be driven by other tools. Installation, removal, and the
doctor print JSON events; the desktop helpers print one JSON document each.

| Interface                    | Output                                    |
| ---------------------------- | ----------------------------------------- |
| Install, uninstall, doctor   | Schema-1 JSONL lifecycle events           |
| Wallpaper, updates, Settings | One JSON document, specific to the helper |
| `omarchy-shell` routes       | Native IPC strings or documents           |

## Commands

```bash
scripts/install.sh --json --yes --profile full
scripts/uninstall.sh --json --yes --scope integration
scripts/uninstall.sh --json --yes --scope complete --replacement-theme Omarchy
scripts/aranea-doctor --json
scripts/aranea-doctor --json --fix
```

`--dry-run` is supported by install and uninstall. It emits the same event
shape without changing the system.

## Protocol contract

For install, uninstall, and doctor, every non-empty stdout line is one JSON
object with `schema: 1`, `event`,
`operation`, and UTC `timestamp`. Event types are:

- `started`: operation and selected options in `data`;
- `step`: stable `id` and lifecycle `status`;
- `prompt`: an input is required for safe continuation;
- `recovery`: an actionable recovery instruction;
- `completed`: final status and summary.

Use `id`, `status`, and `code` for decisions. `message` is for display and
should not be parsed as a contract.

Install step IDs include `validate`, `persist-profile`, `install-theme`,
`install-hooks`, `activate-theme`, `install-cursor`, `install-icons`, and
`install-terminal`. Uninstall IDs include `remove-hooks`, `remove-plugins`,
`remove-timer`, `restore-managed-files`, `restore-settings`, `remove-state`,
and `remove-theme`. Doctor step IDs are its check IDs, such as `theme`,
`hooks`, `branding`, `icons`, `plugins`, `runtime`, and `health`.

## Exit codes

| Code | Meaning                                                         |
| ---- | --------------------------------------------------------------- |
| `0`  | Completed; doctor may still report a warning in its final event |
| `1`  | Operation failure                                               |
| `2`  | Invalid usage                                                   |
| `3`  | Cancelled or missing required decision                          |
| `4`  | Missing dependency, normally `jq`                               |

Treat the process exit code as authoritative and use the final event for the
explanation.

## Example

```bash
set -o pipefail
events_file="$(mktemp)"
if scripts/install.sh --json --yes --profile minimal >"$events_file"; then
  jq -s 'last | select(.event == "completed")' "$events_file"
else
  jq -c 'select(.event == "recovery" or .event == "completed")' "$events_file"
  exit 1
fi
rm -f "$events_file"
```

Do not invoke complete removal without making the replacement-theme decision
explicit. Prefer `--dry-run` before a destructive action and preserve recovery
events in logs.

## Desktop state and panel routes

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
[Configuration](customize/wallpapers.md#choose-one-from-a-terminal) for the map of all thirty.
Status reports the observed active wallpaper, rather than a last requested choice.
Package checks report `updates`, `rebootRequired`, and an optional `error`, with a
nonzero exit on an unavailable source. They never install packages.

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

### Daily wallpaper schedule

Settings status exposes sorted `state.schedule.entries` objects with `time` and
`wallpaper` fields. Save one or more unique local `HH:MM` times with available
catalog IDs:

```bash
scripts/aranea-settings configure schedule --entries '[{"time":"07:00","wallpaper":"day"},{"time":"20:00","wallpaper":"signal-shrine"}]' --json
```

The Settings adapter delegates to `aranea-wallpaper schedule configure --entries`.
The legacy `configure schedule DAWN DAY DUSK NIGHT --json` interface remains
supported. Saving entries and enabling the schedule are separate operations.
