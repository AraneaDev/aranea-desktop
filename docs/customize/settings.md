# Aranea settings

**Command center → Settings → Aranea** holds the everyday preferences. After this
page you know which page changes what, which changes need **Apply**, and how to
change the fonts. The `scripts/` commands on these pages run from a checkout.

![Aranea settings](../../screenshots/settings.webp)

## Pages and when they take effect

| Destination   | Change                                          | When it takes effect                                                   |
| ------------- | ----------------------------------------------- | ---------------------------------------------------------------------- |
| Appearance    | Wallpaper.                                      | **Apply** commits the draft; **Discard** restores the observed choice. |
| Appearance    | Interface and monospace fonts.                  | **Apply** commits the draft; reset also requires Apply.                |
| Appearance    | Motion.                                         | Immediately.                                                           |
| Display       | Desktop scale.                                  | **Apply** commits the draft.                                           |
| Schedule      | Daily wallpaper entries.                        | **Save schedule** commits the draft.                                   |
| Schedule      | Enable or disable the saved schedule.           | Immediately.                                                           |
| Integrations  | Activate or deactivate a supported integration. | Immediately, after the operation completes.                            |
| Screensavers  | Scene or shuffle; idle and lock deadlines.      | **Apply scene** and **Apply timing** save independently.               |
| Notifications | Manual Do not disturb.                          | Immediately.                                                           |

Navigating between pages keeps your drafts and scroll positions. Unavailable
controls show an error and **Retry** without disabling unrelated preferences.
Closing the window does not cancel an accepted integration installation.

## Choose fonts

In Appearance, search **Interface font** and **Monospace font**, inspect the
samples, then choose **Apply**. **Reset to defaults** changes the draft and also
requires Apply. Defaults are **Inter** and **JetBrains Mono**. Icons keep their
dedicated font.

Aranea bundles Inter, Inter Display, Inter Variable, IBM Plex Sans, Source Sans
3, JetBrains Mono, and JetBrains Mono NL. The installer and theme activation
install these locally under `~/.local/share/fonts/aranea/`; saved choices are
preserved. You can also run `scripts/install-fonts` from the checkout. Bundled
fonts remain installed after removal for other documents and applications.

Preferences are stored in `~/.config/aranea/fonts.json`. They update Aranea's
interface and technical text; the interface family also updates GTK and
GTK-backed Qt desktop fonts. Reopen running Qt applications if needed. Terminal
font preferences remain under the terminal's own configuration.

## Notifications and quiet hours

Notifications offers manual Do not disturb and shows the configured quiet-hours
window. Quiet hours is read-only here; `ARANEA_QUIET_HOURS` is supplied through
the notification service's environment, using a window such as `22:00-07:00`.

## Check that it worked

The window shows the settings it reads back. The same readback from a terminal:

```bash
scripts/aranea-settings status --json
```

Each setting names its current value. A control that cannot be read shows an error
and **Retry** in the window.
