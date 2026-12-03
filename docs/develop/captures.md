# Captures and previews

After this page the showcase screenshots are retaken, or you have a preview that
touches nothing on your desktop.

## Showcase captures

The public batch produces 49 surface PNGs and a 34-frame hero GIF. It mixes live
shell captures with production QML rendered in isolated hosts; lock and boot
previews never lock or reboot the active machine.

First switch to an intentionally empty workspace 2, then run:

```bash
scripts/capture-screenshots --all --output screenshots
```

The script refuses a batch started on another workspace, pins workspace 2, and
rechecks it before screen grabs. It parks and restores the real notification
inbox, restarts the shell, and returns to workspace 1. Notifications arriving
while the inbox is parked are discarded on successful restoration.

Captures preserve the real selected Usage provider. The Agents fixture displays
Codex without saving that preference. To intentionally change the real bar ring
before capturing, use `omarchy-shell omarchy.agents select codex`; that choice
persists across restarts.

Network hosts VPN and Bluetooth captures; System hosts Display and Health.
Health waits for live CPU history. Calendar, World Clock and Weather are captured
as separate pages of the popup below the time. All screenshot backgrounds use
Silken Vault. A batch selects it once at the start, keeps it across shell
restarts, and restores the saved background once at the end. An active wallpaper
timer is paused during the batch and resumed afterwards; its configuration stays
unchanged. Workspaces and lock previews use the same
image. Settings previews use Silken Vault, and
`settings-schedule` shows the daily time/image editor. `settings-screensavers`
uses the production picker with inert catalog assets, Silk Journey/single and
900/1200-second timing. It follows Schedule in both the batch and hero; capture
never starts a renderer or saves scene/timing preferences. Nearby device names,
audio labels, provider details, and notification contents are staged for the
showcase. Audio transport and agent refresh/selection are refused while their
showcase fixtures are active. Wi-Fi QR codes are excluded.

The Apps capture closes the native app grid before the next view. Favorites,
Recent and OSD captures also verify that grid is absent before grabbing a frame.
A failed surface restores its previous PNG, fails the batch, and prevents a new
GIF. Rebuild only the GIF from existing stills with:

```bash
scripts/capture-screenshots --hero --output screenshots
```

Eight additional menu search fixtures are rendered separately:

```bash
for state in mixed no-match no-compositor vanished actions action-pending action-error action-long-label; do
  scripts/capture-screenshots --surface "menu-search-$state" --output /tmp/aranea-previews
done
```

`tools/render-lock-preview` renders the real `LockView` offscreen with a fixture
clock and empty password field. `tools/render-plymouth-preview` composes the
installed unlock artwork against Omarchy's boot geometry and refuses upstream
geometry drift. Polkit captures use a cancellable `/usr/bin/true` authentication
request without entering a password.

Capture overrides include `ARANEA_CAPTURE_WIFI_NAMES` and
`ARANEA_CAPTURE_BT_NAMES` (JSON arrays), `ARANEA_CAPTURE_AUDIO_SHOWCASE`
(`{outputs,inputs,apps,track}`), and `ARANEA_CAPTURE_AGENTS_SHOWCASE`
(`{agents:[...]}`). `ARANEA_NETWORK_GRAPH_DELAY` controls the live link-history
wait; `ARANEA_BLUETOOTH_SCAN_DELAY` controls the extra scan delay. See the
capture script header for other fixture inputs and defaults.

## Inert previews

Workspace capture renders only the production panel, before live compositor
reads or focus dispatch:

```bash
scripts/capture-screenshots --surface workspaces --output /tmp/aranea-previews
```

Settings renderers accept `ARANEA_SETTINGS_RENDER_WIDTH`,
`ARANEA_SETTINGS_RENDER_HEIGHT`, and `ARANEA_SETTINGS_RENDER_FONT_SCALE`.

## Isolated screenshot sessions

Select an intentionally empty workspace 2 before the public batch:

```bash
scripts/capture-screenshots --all --output screenshots
```

Workspace 2 stays pinned. The script parks/restores the notification inbox,
stages device/provider names, and returns to workspace 1 after capture. Captures
preserve the real Usage provider; the Codex fixture does not save that preference.
Use `omarchy-shell omarchy.agents select codex` only to intentionally change the
real provider. See [Showcase captures](#showcase-captures) for what happens to notifications.

The batch includes all nine screensaver scenes as `screensaver-ID.png`, while
keeping the hero loop at 34 frames. Capture one scene with:

```bash
scripts/capture-screenshots --surface screensaver-neon-weaver --output screenshots
```

The native preview helper refuses a locked desktop or an existing screensaver
session, waits for the requested scene to be ready in its owned fullscreen
window, and stops only that preview. The owner restores focus and the workspace;
saved scene selection and idle settings stay unchanged. A failed capture keeps
the previous PNG. `ARANEA_CAPTURE_SURFACE_COMMAND` still replaces every batch
child capture, including the nine screensaver scenes.

For a separately staged shell, run both shell and capture commands through:

```text
tools/with-capture-session COMMAND [ARGS...]
```

The helper creates a private D-Bus bus, runtime directory, and document data
area, sharing only the Wayland display socket. It stops private capture process
groups before cleanup. The caller stages shell configuration. This is capture
session separation; it does not restart the user's shell or change workspaces.

Do not run `dbus-run-session` with the live `XDG_RUNTIME_DIR`: another document
portal can unmount the live document filesystem. Keep live `doc`, `at-spi`,
`bus`, and `systemd` paths outside the private runtime. The public script also
refuses tray captures with real registered tray apps.
