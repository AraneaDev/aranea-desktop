# Motion

Use this to turn animations off or on. Turn it off and the panels, the bar and the
wallpaper change without moving.

Use the Motion toggle in Appearance, or:

```bash
scripts/aranea-motion status
scripts/aranea-motion set on
scripts/aranea-motion set off
```

Motion is independent of wallpaper selection and scheduling.

`scripts/aranea-motion status` answers `motion: on` or `motion: off`. The desktop
also holds still when the shell starts with `ARANEA_REDUCED_MOTION=1`.
