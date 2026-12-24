# Display scale

With these steps you set the scale of the focused monitor, and know whether it
stays after you log out.

Open Settings → Display, review the focused monitor, enter a decimal scale from `1` to `4`,
and choose **Apply**. Presets such as `2.5` and `2.667` only fill the draft.
**Discard** returns to the currently observed scale.

The requested scale and effective scale can differ slightly: Omarchy adjusts
fractions to fit clean logical pixels. Settings reports whether the result was
saved or applies only to this session. Standard generic Omarchy monitor
configuration supports saving; custom monitor rules may allow only a session
change. If focus changes or the result cannot be confirmed, review the current
monitor and error before applying again.

For a direct request:

```bash
scripts/aranea-settings set display-scale 2.667 --json
```

This uses Omarchy's existing scaling helper. Brightness, night light, and other monitor controls are in the
Display panel on the bar. See the [settings helper](../automation/desktop-state.md) for machine
readback and automation details.

![Display scaling](../../screenshots/settings-scaling.webp)
