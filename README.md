<!-- aranea-top:start -->
<div align="center">

<h1><picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/images/banner-light.svg">
  <img src="docs/images/banner.svg" alt="Aranea Desktop: A cyberpunk desktop for Omarchy." width="100%">
</picture></h1>

[Install](#install) · [Documentation](https://aranea-desktop.aranea.dev) · [Tool page](https://aranea.dev/desktop)

[![Release](https://img.shields.io/github/v/release/AraneaDev/aranea-desktop?label=release&labelColor=191d26&color=00744a)](https://github.com/AraneaDev/aranea-desktop/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/AraneaDev/aranea-desktop/ci.yml?branch=master&label=CI&labelColor=191d26)](https://github.com/AraneaDev/aranea-desktop/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/AraneaDev/aranea-desktop?label=license&labelColor=191d26&color=5b3fe0)](LICENSE)

</div>
<!-- aranea-top:end -->

Aranea Desktop gives [Omarchy](https://omarchy.org) one look and one set of controls, from the
bar and its panels to the lock screen and the terminal. Open apps, find windows and change
settings from the command center, and let the applications you already use follow the same
obsidian, mint and violet palette.

![Aranea desktop showcase](screenshots/hero-showcase.gif)

## Install

Aranea runs on [Omarchy](https://omarchy.org). This downloads the latest release
and opens the guided installer:

```bash
curl -fsSL https://aranea-desktop.aranea.dev/install.sh | bash
```

Choose **Install/update**, then a profile. The installer also offers diagnosis,
repair, and removal. It uses `gum` and `jq`, alongside Omarchy's own commands.

| Profile   | What you get                                                                                  |
| --------- | --------------------------------------------------------------------------------------------- |
| `full`    | The desktop and all supported application integrations. This is the CLI default.              |
| `minimal` | The core theme and GTK styling.                                                               |
| `no_apps` | The theme and GTK styling, plus cursor and icons, without the extra application integrations. |

Run the same line again to update. To install without the menu:

```bash
curl -fsSL https://aranea-desktop.aranea.dev/install.sh | bash -s -- --profile full --yes
```

See
[Get started](https://aranea-desktop.aranea.dev/get-started/installation) for activation, local development
sources, the boot splash, and removal.

## Explore the desktop

Click the **spider on the bar** to open the command center. Launch an app, open a
terminal or folder, or search with prefixes such as `app:` and `window:`.
Keyboard hints appear inside the menu and panels.

| Surface               | What you can do                                                                                                                    |
| --------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| **Clock**             | Open Calendar, World Clock, and Weather in one dropdown. Search for cities, view daylight on the globe, and choose your home city. |
| **Display**           | Adjust brightness, Night Light, Keep Awake, keyboard backlight, text size, display scale, and multi-monitor outputs.               |
| **Power**             | Inspect battery charge history, live power draw, and power profiles, or trigger Lock, Suspend, Reboot, and Power off.              |
| **Agents**            | Track AI agent rate-limit meters, multi-account subscriptions, local coding models, usage history, and prepaid balances.           |
| **Network**           | Manage Wi-Fi, wired connections, VPN profiles, and Bluetooth devices.                                                              |
| **Audio**             | Adjust outputs, microphones, and individual application streams.                                                                   |
| **Health**            | Inspect resource usage and open health diagnostics.                                                                                |
| **Notifications**     | Read notification history and toggle Do Not Disturb.                                                                               |
| **Updates**           | Check repository and AUR packages, then install through Omarchy's native tools.                                                    |
| **Passwordless sudo** | Choose a duration and authenticate to enable it; click again to disable. White means enabled.                                      |

**Emojis**, **Reminders**, the **Dock**, and the **Image picker** also render in Aranea's Straylight surfaces.

See [Using the desktop](https://aranea-desktop.aranea.dev/all-pages#using-the-desktop) for every panel and its keys.

### Personalize it

Open **Command center → Settings → Aranea** to choose a wallpaper, fonts, motion,
display scale, application integrations, notification preferences, or a daily
wallpaper schedule. **Silken Vault** is the default wallpaper; **Inter** and
**JetBrains Mono** are the default interface and technical fonts.

The collection includes thirty cyberpunk wallpapers, from city streets and
command rooms to ocean, orbit, and spider artwork. Browse them in the
[wallpaper gallery](https://aranea-desktop.aranea.dev/desktop/gallery#wallpapers) and use the
[configuration guide](https://aranea-desktop.aranea.dev/customize/settings) for preferences and schedules.

## Screensavers

Nine live scenes share Aranea's dark, mint, violet, and restrained gold palette.
Three feature the rigged spider; six explore the same visual world without it.

| Scene                  | Visuals                                                                   | Spider |
| ---------------------- | ------------------------------------------------------------------------- | ------ |
| **Silk Journey**       | An articulated spider explores a moving, silk-lit chamber.                | Yes    |
| **Neon Weaver**        | Luminous threads across dark cyberpunk architecture.                      | Yes    |
| **Spiderfall**         | Silk descents through a shifting neon-lit vertical shaft.                 | Yes    |
| **Kanji Drift**        | Layered kanji dissolve into drifting particles and reform.                | No     |
| **Silken Flow**        | Luminous ribbons flow through mint and violet auroras.                    | No     |
| **Neon Depths**        | A continuous journey through an evolving geometric city.                  | No     |
| **Orbital Loom**       | Celestial rings weave luminous orbital silk around an eclipsing core.     | No     |
| **Blackglass Foundry** | Counterrotating obsidian machinery assembles around a surging molten core | No     |
| **Crystal Bloom**      | Faceted mineral petals rise, scatter and reform around a luminous heart.  | No     |

Open **Settings → Aranea → Screensavers** to apply one scene or shuffle the
collection (all scenes, spider-only, or ambient-only). **Preview** leaves your saved selection unchanged. Set the idle time
before the screensaver and before locking separately; scene selection and timing
have separate Apply controls. Under **Playback and HUD**, enable battery-aware throttling,
a subtle Straylight corner HUD (clock or clock + media), or audio-reactive modulation.
Move the pointer, click, or press a key to return.

The live scenes use local assets and a Chromium/WebGL renderer. Automatic
activation uses the managed session integration and Omarchy's idle service.
Stock Omarchy remains an automatic fallback; **Silk Chamber** is a standalone
experiment outside the picker.

See [screensaver setup and timing](https://aranea-desktop.aranea.dev/customize/screensavers#choose-screensavers-and-timing)
for requirements and behavior, or the [model and scene guide](branding/3d/README.md)
for standalone previews and asset development.

## Gallery

The hero above tours the desktop. Browse the [complete gallery](https://aranea-desktop.aranea.dev/desktop/gallery)
for panels, settings, applications, the lock screen, boot splash,
[all nine screensavers](https://aranea-desktop.aranea.dev/desktop/gallery#screensavers), and all thirty wallpapers. Desktop captures use **Silken Vault**; agent usage
captures use demonstration data.

[![Desktop with Silken Vault](screenshots/desktop.webp)](https://aranea-desktop.aranea.dev/desktop/gallery)

## Documentation

Read the documentation at
[aranea-desktop.aranea.dev](https://aranea-desktop.aranea.dev/),
starting from [all pages](https://aranea-desktop.aranea.dev/all-pages), or go
directly to your task:

| Task                                            | Guide                                                                                                                                                                           |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Install, update, activate, or remove            | [Installation](https://aranea-desktop.aranea.dev/get-started/installation)                                                                                                      |
| Learn the controls                              | [Using the desktop](https://aranea-desktop.aranea.dev/all-pages#using-the-desktop)                                                                                              |
| Change settings, screensavers, and integrations | [Aranea settings](https://aranea-desktop.aranea.dev/customize/settings)                                                                                                         |
| Diagnose or repair an installation              | [Troubleshooting](https://aranea-desktop.aranea.dev/troubleshooting/doctor)                                                                                                     |
| Drive the scripts from other tools              | [Automation](https://aranea-desktop.aranea.dev/automation/scripts)                                                                                                              |
| Browse the visual system and assets             | [Visual language](https://aranea-desktop.aranea.dev/develop/visual-language) · [Fonts](fonts/README.md) · [Icons](https://aranea-desktop.aranea.dev/develop/icons)              |
| Develop, test, capture, or release              | [Development](https://aranea-desktop.aranea.dev/develop/development) · [Architecture](https://aranea-desktop.aranea.dev/develop/architecture) · [Contributing](CONTRIBUTING.md) |

Helpers run from the checkout's `scripts/` directory or from the installed
`~/.config/omarchy/themes/aranea/scripts/` directory.

### Get help

Run `scripts/aranea-doctor` for installation diagnostics. Its `--fix` option
repairs stale hooks and plugin deployment. For a
[bug report](https://github.com/AraneaDev/aranea-desktop/issues), include your
install profile, the affected surface, and the output of
`scripts/aranea-about` and `scripts/aranea-doctor --json`.

### Contribute

Read [Contributing](CONTRIBUTING.md) for checks, conventional commits, and
releases. The [development guide](https://aranea-desktop.aranea.dev/develop/development) covers token generation,
focused tests, and screenshot capture. Aranea's identity and canonical spider
mark are fixed; user preferences live in Settings.

### License

Code is released under the [MIT License](LICENSE). Bundled fonts use the
[SIL Open Font License 1.1](fonts/README.md), with license texts in each family
directory. Check upstream project and asset licenses before redistributing
artwork.

<!-- aranea-end:start -->

---

[Documentation](https://aranea-desktop.aranea.dev) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [License](LICENSE)

See the other [Aranea tools](https://aranea.dev/tools).

<!-- aranea-end:end -->
