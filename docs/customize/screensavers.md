# Screensavers

With this page you pick a screensaver, preview it, and set when the screensaver
and the lock start. All nine are in the [gallery](../desktop/gallery.md#screensavers).

![Screensaver selection and idle timing](../../screenshots/settings-screensavers.webp)

## Choose screensavers and timing

Open **Settings → Screensavers**, or search for **screensaver**, **shuffle** or
**lock** in the command center. Select a card to draft a single scene, or enable
**Shuffle Aranea scenes**; shuffle excludes Omarchy. **Apply scene** saves the
selection, while **Discard** restores the current owner choice. Unavailable scenes
cannot be selected. **Preview** never saves either draft. Settings temporarily
hides while the preview fills the display. Move the pointer, click, or press a
key to dismiss it; the same picker returns with its drafts intact. Startup errors
also return to the picker. Automatic return is cancelled if the desktop locks,
you manually close or reopen Settings, or another screensaver session replaces
the preview. Launch acceptance is not a rendered-frame confirmation.

### Timing

Both timing deadlines count from last activity. Set whole minutes from 1 to 1440
or explicitly choose **Disabled**. When both are enabled, lock must be later than
the screensaver. **Apply timing** saves only timing; **Discard timing draft**
restores the configured values. Existing precise seconds stay unchanged until
that field is edited, including when the other duration is saved. Non-minute
values are shown exactly in **Configured**, with the minutes field left blank
until edited. The initial 15/20-minute user configuration is preserved until save.

**Timing saved** confirms persistence and a successful shell reload request;
**Configured** describes saved values, not independently verified running timers.
If reload or readback fails, the draft and diagnostic stay visible for correction.
Stay awake and screensaver-off indicators explain pauses without toggling them.
Automatic activation requires the installed, reachable Aranea session integration.
A full install manages that launcher; enable the **Session** integration in Settings
if it is inactive. Omarchy's idle service remains responsible for activation and
locking. Stay awake or screensaver-off can pause automatic activation.

### The nine scenes

The collection contains nine local Chromium/WebGL scenes. **Silk Journey**,
**Neon Weaver**, and **Spiderfall** feature the spider; **Kanji Drift**, **Silken Flow**,
**Neon Depths**, **Orbital Loom**, **Blackglass Foundry**, and **Crystal Bloom** do not.
Each has its own animated environment, procedural material detail, and occasional
transformations. The pointer stays hidden during loading, animation and errors;
input still dismisses the scene.
The owner uses one selected scene across active monitors. Shuffle chooses from
available scenes once per automatic session and avoids the previous scene when possible.
Missing renderer dependencies disable affected scenes; automatic launch can fall
back to Omarchy's packaged terminal saver without adding it to the picker.

**Silk Chamber** remains an experimental standalone video, outside the collection.
An old Silk Chamber or Omarchy selection resolves to Silk Journey without rewriting
saved preferences; **Apply scene** saves your next explicit choice.

### Read the status

Read selection, catalog availability, launcher reachability and configured timing
without launching a renderer:

```bash
scripts/aranea-screensaver status --json
scripts/aranea-screensaver list --json
```

Read only the owned session with `scripts/aranea-screensaver session --json`.
This returns `{"session": ...}` without reading preferences, the catalog, idle
timing, or launcher integration, so it remains available when configuration is invalid.

The session status also retains `lastCrash` after a browser-tab failure, including
the numeric error code and recovery action. See [screensaver crash troubleshooting](../troubleshooting/screensavers.md).

Saved selection lives in `~/.config/aranea/screensaver.json`, playback and HUD
options live in `~/.config/aranea/screensaver-options.json` (shuffle group,
battery-aware throttling, corner clock/media HUD, and optional `cava`-driven
audio reactivity), and timing stays in Omarchy's `shell.json`. See the
[session integration guide](../../integrations/session/README.md#automatic-screensavers-and-timing)
for launcher ownership, fallback and reload behavior.
