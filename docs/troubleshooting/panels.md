# Panels, prompts and the bar

For a control you cannot find, or a panel that shows the wrong thing. Run the
[doctor](doctor.md) first.

## Find a control after bar consolidation

| Looking for…                                      | Open                                   |
| ------------------------------------------------- | -------------------------------------- |
| VPN / Bluetooth                                   | Network → VPN (`V`) / Bluetooth (`B`). |
| Brightness, night light, keyboard light, monitors | Display.                               |
| Resources or issues                               | Health.                                |
| Output or microphone controls                     | Audio.                                 |
| Wallpaper, fonts, scaling preferences             | Command center → Settings → Aranea.    |

Network has the linked-node icon. The microphone badge only appears during
active capture. Its absence is normal. If a tab is missing after an update,
repair plugins and restart the shell as in
[Hooks or plugins are stale](installation.md#hooks-or-plugins-are-stale).

## The bar or Network panel looks flat, not glassy

The Straylight bar, dropdowns, command menu, clipboard, settings, toasts and
OSD are glass over compositor blur (the polkit prompt sits over its own dark
scrim and is not blurred). Aranea turns that blur on when the theme is set and at boot. Check it with:

```bash
scripts/aranea-glass status
```

`glass: applied` means Hyprland reports blur on. `glass: off` means it does
not: run `scripts/aranea-glass apply`, or set the theme again. Without blur
the slabs are still dark enough to read; they just don't blur what's behind.

## Display is missing from the bar

A bar that switched to another theme and back under an earlier Aranea can come
back without Display. Setting the theme again repairs the bar and puts Display
back next to Power:

```bash
omarchy theme set aranea
```

## Use the native authentication prompt

To use Omarchy's native prompt instead of Aranea's authentication card, disable
the plugin and restart the shell so the native agent takes over:

```bash
omarchy plugin disable araneadev.polkit
omarchy restart shell
```

Run `scripts/aranea-doctor` to inspect which authentication prompt is enabled.

## The spider mark is missing

A blank menu, bar, or lock mark can mean the deployed plugins expect artwork
missing from the installed theme. The doctor's `branding` check identifies
missing files. [Update Aranea](../get-started/update-and-remove.md#update) with your preferred
profile, then run the doctor again. Repairing hooks alone cannot add
artwork absent from an older installed theme.

## Resolve a Health issue

1. Open **Health**, go to **Issues** and select the issue.
2. Read the diagnostics in the terminal that opens. Opening it alone performs
   no restart.
3. Choose an offered recovery action and confirm it. Successful recovery starts
   another Health check.
4. If the issue remains, reopen it and inspect the fresh output.

Disk actions inspect usage and open folders without deleting files. Active
service, disk, and reboot issues need resolution at their source.

A container without a restart policy leaves the list a day after it stopped.
An intentionally stopped container may still have a recorded nonzero exit. In
its resolver, `a` acknowledges that exact stop. A later stop or replacement
container is a new occurrence and can still appear. Exit code 137 or 143 alone
does not prove an out-of-memory kill.

Inspect or undo container acknowledgments:

```bash
scripts/aranea-health-ack status
scripts/aranea-health-ack forget container:NAME
```

See the [Health plugin](../../plugins/araneadev.health/README.md) for check details.

## Updates appear empty or stale

Open the update center to trigger a fresh check. It also checks at startup and
hourly. Repository checks use `checkupdates`; AUR checks use `yay` when present.
A successful check with no updates is empty. Missing tools, network failures,
or invalid output show **Check failed** and retain the last valid result.

Read source results without installing packages:

```bash
scripts/aranea-update-status
```

Inspect the `error` field and named package tool. Installation still uses
**Command center → Software → Update**, Omarchy's native updater. For source
handling and exclusions, see [Updates](../../plugins/araneadev.updates/README.md).
