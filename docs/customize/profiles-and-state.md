# Profiles, state and backups

This page says what each installation profile includes, and where Aranea keeps
your choices and backups.

## Profiles

The installation profile selects integrations, rather than a different edition
of the desktop:

| Profile   | Included integration scope                                                                                          |
| --------- | ------------------------------------------------------------------------------------------------------------------- |
| `minimal` | Core desktop and GTK styling.                                                                                       |
| `full`    | Core and every supported integration, including terminals, developer tools, Qt, browser, session, and media assets. |
| `no_apps` | Core and GTK, plus cursor, icons, wallpapers, and Aranea artwork; excludes the additional app integrations.         |

Optional tools that are absent are skipped or retain their native fallback.
Profiles do not install those tools. All profiles install the bundled fonts. The saved profile is in
`~/.local/state/aranea/profile`; change it through the installer when updating.

## State and backups

Default locations are:

| Location                 | Contents                                                  |
| ------------------------ | --------------------------------------------------------- |
| `~/.config/aranea/`      | User preferences, including fonts and wallpaper schedule. |
| `~/.local/state/aranea/` | Profile, ownership records, and backups.                  |
| `~/.config/omarchy/`     | Installed theme, hooks, shell configuration, and plugins. |

XDG overrides can change these locations. Keep ownership records while
integrations are installed, and use the uninstall command for restoration.
