# Wallpapers and schedule

With this page you pick one of the thirty wallpapers, or let the desktop change
them through the day. They are all in the [gallery](../desktop/gallery.md#wallpapers).

## Choose a wallpaper

In Appearance, choose **Choose wallpaper**, select a thumbnail, then **Apply**.
Selection alone does not change the desktop. **Discard** restores the observed
wallpaper. Silken Vault is the default on a fresh application; an enabled
schedule continues to choose its images.

Every image is 3840×2160, except **Orbital Relay** at 3840×1280. Sources, prompts
and export details are in [Artwork](../../backgrounds/ARTWORK.md).

## Choose one from a terminal

The displayed titles and the stable IDs differ:

| Title                  | Stable ID             |
| ---------------------- | --------------------- |
| Signal Shrine          | `signal-shrine`       |
| Aranea Core            | `aranea-core`         |
| Neural Deck            | `cockpit`             |
| Rain City              | `day`                 |
| Silent Vault           | `night`               |
| First Departure        | `dawn`                |
| Dead Frequency         | `dusk`                |
| Black Signal           | `sparse`              |
| Undercity              | `dense`               |
| Ghost in the Wire      | `monochrome`          |
| Violet Pursuit         | `violet-pursuit`      |
| Deep Current           | `deep-current`        |
| Orbital Relay          | `ultrawide`           |
| Canopy Circuit         | `canopy-circuit`      |
| Polar Freight          | `polar-freight`       |
| Lunar Weaver           | `lunar-weaver`        |
| Abyssal Sanctum        | `abyssal-sanctum`     |
| Ghost Weaver           | `ghost-weaver`        |
| Skyline Sentinel       | `skyline-sentinel`    |
| Frostbound Nexus       | `frostbound-nexus`    |
| Prism Weaver           | `prism-weaver`        |
| Forge of Silk          | `forge-of-silk`       |
| Basalt Covenant        | `basalt-covenant`     |
| Silken Vault (default) | `silken-vault`        |
| Orbital Sigil          | `orbital-sigil`       |
| Echo Basin             | `echo-basin`          |
| Glass Tide             | `glass-tide`          |
| Vector Garden          | `vector-garden`       |
| Midnight Switchyard    | `midnight-switchyard` |
| Quiet Singularity      | `quiet-singularity`   |

List or select them with:

```bash
scripts/aranea-wallpaper list
scripts/aranea-wallpaper set silken-vault
```

## Set a daily schedule

1. Open **Settings → Aranea → Schedule**.
2. Edit each row's local 24-hour time (`HH:MM`) and wallpaper.
3. Use **Add entry** or remove rows as needed. Keep at least one row and use
   unique times. An image can appear more than once.
4. Choose **Save schedule**, then enable the schedule if it is off.

Saving sorts entries by time and preserves the enable setting. Draft edits
leave the running schedule unchanged. **Discard** reloads saved entries.
The most recent transition determines the image: before today's first time,
the last entry from the previous day applies.

For example, Rain City at 07:00 and Signal Shrine at 21:00 keeps Signal Shrine
through the night until 07:00:

```bash
scripts/aranea-wallpaper schedule configure --entries '[{"time":"07:00","wallpaper":"day"},{"time":"21:00","wallpaper":"signal-shrine"}]'
scripts/aranea-wallpaper schedule on
scripts/aranea-wallpaper schedule status
scripts/aranea-wallpaper schedule off
```

Existing four-phase schedules load automatically. The legacy command remains
supported: `scripts/aranea-wallpaper schedule configure 06:00 08:00 18:00 20:00`
sets dawn/day/dusk/night transitions. New saves use version 2 JSON in
`~/.config/aranea/wallpaper-schedule.conf`.

![Wallpaper schedule](../../screenshots/settings-schedule.png)

## Check that it worked

`scripts/aranea-wallpaper schedule status` shows whether the schedule is on and
lists its entries:

```text
wallpaper schedule: off
phases: 06:00 08:00 18:00 20:00
06:00 dawn
08:00 day
18:00 dusk
20:00 night
```
