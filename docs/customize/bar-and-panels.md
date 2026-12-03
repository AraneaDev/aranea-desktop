# Bar and panel groups

The right side of the bar groups controls into Notifications, Agents, Network, Audio, and
System, with a tray disclosure and a conditional Health shortcut.

| Panel   | Keyboard tabs                        | Other controls                                 |
| ------- | ------------------------------------ | ---------------------------------------------- |
| Network | `N` Network, `V` VPN, `B` Bluetooth. | `T` toggles Bluetooth power while hosted here. |
| System  | `P` Power, `D` Display, `S` Health.  | Available even without a battery.              |
| Audio   | Panel hints                          | Outputs, microphones, and per-app streams.     |

Standalone child controls remain available when their host panel is absent.
Use the [doctor](../troubleshooting/installation.md#hooks-or-plugins-are-stale) to repair stale
plugin deployment after an update.

## Choose the Agents provider

Selecting a provider in **Agents** saves the selection across shell
restarts. The installed shell also exposes:

```bash
omarchy-shell omarchy.agents selection
omarchy-shell omarchy.agents select codex
```
