# Installation

At the end of this page Aranea is installed on your Omarchy desktop and is the
active theme. The installer sets up the shell controls too, so there are no
plugin files to copy by hand.

## Requirements

- An [Omarchy](https://omarchy.org) installation with `omarchy` on `PATH`.
- Git, to download the theme.
- `gum` and `jq`, for the guided installer.

Application integrations apply to supported applications you already have.
Aranea does not install an editor, terminal, browser or agent CLI for you.

## Install from a checkout

Download the repository and start the guided installer:

```bash
git clone https://github.com/AraneaDev/aranea-desktop.git
cd aranea-desktop
./installer
```

Choose **Install or update Aranea**, pick a profile and confirm it.

| Profile   | Choose it when you want                                                                       |
| --------- | --------------------------------------------------------------------------------------------- |
| `full`    | All supported integrations, including terminals and developer tools.                          |
| `minimal` | The core desktop and GTK styling.                                                             |
| `no_apps` | The core desktop, GTK, cursor, icons and artwork, without the other application integrations. |

The profile is saved in `~/.local/state/aranea/profile`. To change it later,
choose **Reconfigure installation profile** in the installer.

## Install without the menu

Look at the steps first. A dry run changes nothing:

```bash
scripts/install.sh --profile minimal --dry-run --yes
```

```text
profile: minimal
would persist profile: minimal
would install theme from: https://github.com/AraneaDev/aranea-desktop.git
would install theme hooks
would install bundled interface fonts
would set theme to aranea
```

Then install:

```bash
scripts/install.sh --profile full --yes
```

Without `--profile`, `--yes` and a run outside a terminal use `full`.

## Install your own version

The installer downloads the public repository again, even when you start it from
a checkout. To install the committed version of your checkout instead, name it as
the source:

```bash
scripts/install.sh --source "$PWD" --profile minimal --yes
```

The guided installer takes the same source from an environment variable:

```bash
ARANEA_THEME_SOURCE="$PWD" ./installer
```

Omarchy clones the Git content, so changes you have not committed are left out.

## Check that it worked

```bash
scripts/aranea-doctor
```

Every line reads `ok`, or `skipped` for an optional command you do not have:

```text
theme          ok       Aranea is the active theme
hooks          ok       theme-set and post-boot hooks reported healthy
manifest       ok       integration manifest is present
```

A line with another status is explained in
[Start with the doctor](../troubleshooting/doctor.md#run-the-doctor). When it all
looks right, take a [first look](first-look.md) at the desktop.
