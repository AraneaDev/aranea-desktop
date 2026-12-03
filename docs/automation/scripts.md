# Script commands and output

After this page your own tool can run Aranea's scripts and tell whether they
worked. Installation, removal, and the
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
shape without changing the system:

```bash
scripts/install.sh --json --dry-run --yes --profile minimal
```

```json
{"schema":1,"event":"started","operation":"install","timestamp":"2026-12-03T17:14:24Z","data":{"profile":"minimal","source":"https://github.com/AraneaDev/aranea-desktop.git","dry_run":true,"assume_yes":true}}
{"schema":1,"event":"step","operation":"install","timestamp":"2026-12-03T17:14:24Z","status":"ok","id":"install-hooks","message":"would install theme hooks"}
{"schema":1,"event":"completed","operation":"install","timestamp":"2026-12-03T17:14:24Z","status":"ok","message":"dry-run completed"}
```

These are three of its nine lines.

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
`install-fonts`, `install-hooks`, `activate-theme`, `install-cursor`, `install-icons`, and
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

[Desktop state and panel routes](desktop-state.md) covers the helpers that print
one document.
