# First look

After this page you can open the command center, find the controls on the bar,
and switch to Aranea from another theme.

## Open the command center

Click the spider on the left of the bar. The tiles at the top open **Files** and
**Terminal**. Below them are **Apps**, **Actions**, **Software**, **Settings**,
**Help** and **System**. Start typing to search all of them. Desktop preferences
are under **Settings → Aranea**.

![The command center open over the desktop](../../screenshots/menu.webp)

[The command center](../desktop/command-center.md) covers searching, favorites
and quick actions.

## Find the controls on the bar

The right side of the bar groups related controls:

| Control           | What you find                                           |
| ----------------- | ------------------------------------------------------- |
| Notifications     | Waiting notifications and Do not disturb.               |
| Network           | Network (`N`), VPN (`V`) and Bluetooth (`B`) pages.     |
| Audio             | Outputs, microphones, the volume of each app, and mute. |
| Health            | Resources and issues, in its own dropdown.              |
| Passwordless sudo | White when it is on, dimmed when it is off.             |

The letters work while the panel is open. A microphone badge appears while
something records, and the Health icon changes colour when something needs attention.

## Activate the theme again

Installing already activates Aranea. To come back from another theme:

```bash
omarchy theme set aranea
```

**Silken Vault** is the wallpaper unless your current background belongs to
Aranea. Choose another in **Settings → Aranea → Appearance**. An enabled
[schedule](../customize/wallpapers.md#set-a-daily-schedule) keeps choosing its own images.

## Use the boot splash

Omarchy draws the boot splash, the disk unlock prompt and the login screen
itself. The Omarchy logo stays, and the colours follow the active theme, so
with Aranea active they are Aranea's. There is nothing to switch on.

After an Omarchy update, Aranea writes its colours back in case the update
left the defaults. `scripts/aranea-boot-splash status` shows the colours the
splash uses:

```text
splash colours (/var/lib/omarchy/login/colors):
background=#08090b
foreground=#edf3f6
accent=#3bff9e
error=#ff5f56
aranea colours: yes
```

`scripts/aranea-boot-splash apply` writes them again while Aranea is the
active theme. A new splash shows from the next boot.

The login screen can also take Aranea's webs and cut corners. That changes a
system setting, so it is a separate step: see
[Aranea login screen](../../integrations/login/README.md).

## Where to go next

- [Aranea settings](../customize/settings.md) changes wallpapers, fonts and scaling.
- [Update and remove](update-and-remove.md) keeps Aranea current or takes it away.
