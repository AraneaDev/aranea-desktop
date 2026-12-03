# First look

After this page you can open the command center, find the controls on the bar,
and switch to Aranea from another theme.

## Open the command center

Click the spider on the left of the bar. The tiles at the top open **Files** and
**Terminal**. Below them are **Apps**, **Actions**, **Software**, **Settings**,
**Help** and **System**. Start typing to search all of them. Desktop preferences
are under **Settings → Aranea**.

![The command center open over the desktop](../../screenshots/menu.png)

[The command center](../desktop/command-center.md) covers searching, favorites
and quick actions.

## Find the controls on the bar

The right side of the bar groups related controls:

| Control           | What you find                                           |
| ----------------- | ------------------------------------------------------- |
| Notifications     | Waiting notifications and Do not disturb.               |
| Agents            | Claude Code, Codex and Fireworks usage.                 |
| Network           | Network (`N`), VPN (`V`) and Bluetooth (`B`) pages.     |
| Audio             | Outputs, microphones, the volume of each app, and mute. |
| System            | Power (`P`), Display (`D`) and Health (`S`) pages.      |
| Passwordless sudo | White when it is on, dimmed when it is off.             |

The letters work while the panel is open. A microphone badge appears while
something records, and a Health shortcut appears when something needs attention.

## Activate the theme again

Installing already activates Aranea. To come back from another theme:

```bash
omarchy theme set aranea
```

**Silken Vault** is the wallpaper unless your current background belongs to
Aranea. Choose another in **Settings → Aranea → Appearance**. An enabled
[schedule](../customize/wallpapers.md#set-a-daily-schedule) keeps choosing its own images.

## Use the boot splash

The boot splash is optional and applied on its own:

```bash
omarchy plymouth set-by-theme aranea
```

Aranea remembers the choice and puts the splash back when an Omarchy update
resets it. `scripts/aranea-boot-splash status` shows what is remembered:

```text
remembered: on
current splash: aranea
```

`scripts/aranea-boot-splash off` returns to the default splash.

## Where to go next

- [Aranea settings](../customize/settings.md) changes wallpapers, fonts and scaling.
- [Update and remove](update-and-remove.md) keeps Aranea current or takes it away.
