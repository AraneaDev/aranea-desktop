# Installation

At the end of this page Aranea is installed on your Omarchy desktop and is the
active theme. The installer sets up the shell controls too, so there are no
plugin files to copy by hand.

## Requirements

- An [Omarchy](https://omarchy.org) installation with `omarchy` on `PATH`.
- `gum` and `jq`, for the guided installer.

Application integrations apply to supported applications you already have.
Aranea does not install an editor, terminal, browser or agent CLI for you.

## Install

This downloads the latest release and starts the guided installer:

```bash
curl -fsSL https://aranea-desktop.aranea.dev/install.sh | bash
```

The download holds only what the desktop uses, and its checksum is verified
before anything is installed. To read the script first, open
[install.sh](https://aranea-desktop.aranea.dev/install.sh) in a browser.

Choose **Install or update Aranea**, pick a profile and confirm it.

| Profile   | Choose it when you want                                                                       |
| --------- | --------------------------------------------------------------------------------------------- |
| `full`    | All supported integrations, including terminals and developer tools.                          |
| `minimal` | The core desktop and GTK styling.                                                             |
| `no_apps` | The core desktop, GTK, cursor, icons and artwork, without the other application integrations. |

The profile is saved in `~/.local/state/aranea/profile`. To change it later,
choose **Reconfigure installation profile** in the installer.

## Install without the menu

Options after `bash -s --` skip the menu. Look at the steps first; a dry run
changes nothing:

```bash
curl -fsSL https://aranea-desktop.aranea.dev/install.sh | bash -s -- --profile minimal --dry-run --yes
```

```text
profile: minimal
would persist profile: minimal
would install theme from: /tmp/aranea-download.x7Kq2P/aranea-desktop
would install theme hooks
would install bundled interface fonts
would set theme to aranea
```

Then install:

```bash
curl -fsSL https://aranea-desktop.aranea.dev/install.sh | bash -s -- --profile full --yes
```

Without `--profile`, `--yes` and a run outside a terminal use `full`.

## Install from a checkout

To work on Aranea, clone it without its history, which is several gigabytes of
old images:

```bash
git clone --depth 1 https://github.com/AraneaDev/aranea-desktop.git
cd aranea-desktop
```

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
~/.config/omarchy/themes/aranea/scripts/aranea-doctor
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
