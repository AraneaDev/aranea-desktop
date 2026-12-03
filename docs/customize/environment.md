# Environment variables

Most users can keep the defaults. These overrides are useful for specific tasks:

| Variable                         | Purpose                                               |
| -------------------------------- | ----------------------------------------------------- |
| `ARANEA_THEME_SOURCE`            | Choose the installer's source checkout or URL.        |
| `ARANEA_THEME_REPO_URL`          | Override its default repository URL.                  |
| `ARANEA_INSTALL_PROFILE`         | Override the profile read by activation hooks.        |
| `ARANEA_QUIET_HOURS`             | Supply the notification service's quiet-hours window. |
| `ARANEA_CLIPBOARD_SECRET_TTL_MS` | Set clipboard secret retention time.                  |
| `ARANEA_REDUCED_MOTION`          | Set to `1` to hold the desktop still.                 |
| `ARANEA_STATE_ROOT`              | Move Aranea's state directory.                        |

The shell reads quiet hours, secret retention and reduced motion when it starts, so
set those in its environment and not only in a terminal. `ARANEA_STATE_ROOT` has to
be the same for the shell and the scripts.
