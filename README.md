<div align="center">

# Aranea Desktop

**A cyberpunk desktop for Omarchy.**

Launch apps, control your system, and customize your desktop from one
coordinated look. A command center, grouped system controls, and application
integrations share an obsidian, mint, and violet palette.

[![Release](https://img.shields.io/github/v/release/AraneaDev/aranea-desktop?label=release)](https://github.com/AraneaDev/aranea-desktop/releases)
[![Desktop page](https://img.shields.io/badge/desktop%20page-aranea.dev-0b7285)](https://aranea.dev/desktop)
[![CI](https://img.shields.io/github/actions/workflow/status/AraneaDev/aranea-desktop/ci.yml?label=CI)](https://github.com/AraneaDev/aranea-desktop/actions/workflows/ci.yml)
[![Language](https://img.shields.io/github/languages/top/AraneaDev/aranea-desktop)](https://github.com/AraneaDev/aranea-desktop)
[![Last commit](https://img.shields.io/github/last-commit/AraneaDev/aranea-desktop?label=last%20commit)](https://github.com/AraneaDev/aranea-desktop/commits/master)
[![Conventional Commits](https://img.shields.io/badge/commits-conventional-fe5196?logo=conventionalcommits&logoColor=white)](https://www.conventionalcommits.org/)

[Omarchy](https://omarchy.org) · [AraneaDev](https://aranea.dev)

</div>

![Aranea desktop showcase](screenshots/hero-showcase.gif)

[Install](#install) · [Explore](#explore-the-desktop) · [Screensavers](#screensavers) · [Gallery](https://araneadev.github.io/aranea-desktop/desktop/gallery) · [Documentation](#documentation)

## Install

Aranea runs on [Omarchy](https://omarchy.org). Clone the repository and open the
guided installer:

```bash
git clone https://github.com/AraneaDev/aranea-desktop.git
cd aranea-desktop
./installer
```

Choose **Install/update**, then a profile. The installer also offers diagnosis,
repair, and removal. It uses `gum` and `jq`, alongside Omarchy's own commands.

| Profile   | What you get                                                                                  |
| --------- | --------------------------------------------------------------------------------------------- |
| `full`    | The desktop and all supported application integrations. This is the CLI default.              |
| `minimal` | The core theme and GTK styling.                                                               |
| `no_apps` | The theme and GTK styling, plus cursor and icons, without the extra application integrations. |

For a direct installation or a preview:

```bash
scripts/install.sh --profile full --yes
scripts/install.sh --profile full --dry-run --yes
```

To update, run the installer again with your selected profile. See
[Get started](https://araneadev.github.io/aranea-desktop/get-started/installation) for activation, local development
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

**Emojis**, **Reminders**, and the **Image picker** also render in Aranea's Straylight surfaces.

See [Using the desktop](https://araneadev.github.io/aranea-desktop/all-pages#using-the-desktop) for every panel and its keys.

### Personalize it

Open **Command center → Settings → Aranea** to choose a wallpaper, fonts, motion,
display scale, application integrations, notification preferences, or a daily
wallpaper schedule. **Silken Vault** is the default wallpaper; **Inter** and
**JetBrains Mono** are the default interface and technical fonts.

The collection includes thirty cyberpunk wallpapers, from city streets and
command rooms to ocean, orbit, and spider artwork. Browse them in the
[wallpaper gallery](https://araneadev.github.io/aranea-desktop/desktop/gallery#wallpapers) and use the
[configuration guide](https://araneadev.github.io/aranea-desktop/customize/settings) for preferences and schedules.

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

See [screensaver setup and timing](https://araneadev.github.io/aranea-desktop/customize/screensavers#choose-screensavers-and-timing)
for requirements and behavior, or the [model and scene guide](branding/3d/README.md)
for standalone previews and asset development.

## Gallery

The hero above tours the desktop. Browse the [complete gallery](https://araneadev.github.io/aranea-desktop/desktop/gallery)
for panels, settings, applications, the lock screen, boot splash,
[all nine screensavers](https://araneadev.github.io/aranea-desktop/desktop/gallery#screensavers), and all thirty wallpapers. Desktop captures use **Silken Vault**; agent usage
captures use demonstration data.

[![Desktop with Silken Vault](screenshots/desktop.png)](https://araneadev.github.io/aranea-desktop/desktop/gallery)

## Documentation

Read the documentation at
[araneadev.github.io/aranea-desktop](https://araneadev.github.io/aranea-desktop/),
starting from [all pages](https://araneadev.github.io/aranea-desktop/all-pages), or go
directly to your task:

| Task                                            | Guide                                                                                                                                                                                             |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Install, update, activate, or remove            | [Installation](https://araneadev.github.io/aranea-desktop/get-started/installation)                                                                                                               |
| Learn the controls                              | [Using the desktop](https://araneadev.github.io/aranea-desktop/all-pages#using-the-desktop)                                                                                                       |
| Change settings, screensavers, and integrations | [Aranea settings](https://araneadev.github.io/aranea-desktop/customize/settings)                                                                                                                  |
| Diagnose or repair an installation              | [Troubleshooting](https://araneadev.github.io/aranea-desktop/troubleshooting/doctor)                                                                                                              |
| Drive the scripts from other tools              | [Automation](https://araneadev.github.io/aranea-desktop/automation/scripts)                                                                                                                       |
| Browse the visual system and assets             | [Visual language](https://araneadev.github.io/aranea-desktop/develop/visual-language) · [Fonts](fonts/README.md) · [Icons](https://araneadev.github.io/aranea-desktop/develop/icons)              |
| Develop, test, capture, or release              | [Development](https://araneadev.github.io/aranea-desktop/develop/development) · [Architecture](https://araneadev.github.io/aranea-desktop/develop/architecture) · [Contributing](CONTRIBUTING.md) |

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
releases. The [development guide](https://araneadev.github.io/aranea-desktop/develop/development) covers token generation,
focused tests, and screenshot capture. Aranea's identity and canonical spider
mark are fixed; user preferences live in Settings.

### License

Code is released under the [MIT License](LICENSE). Bundled fonts use the
[SIL Open Font License 1.1](fonts/README.md), with license texts in each family
directory. Check upstream project and asset licenses before redistributing
artwork.
