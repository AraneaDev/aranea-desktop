# Update and remove

This page brings Aranea up to date, or takes it off your desktop with your
earlier settings restored.

## Update

Run the install line again and choose **Install or update Aranea**, or name the
profile you want:

```bash
curl -fsSL https://aranea-desktop.aranea.dev/install.sh | bash -s -- --profile full --yes
```

An update reinstalls the theme as `aranea` and brings its hooks and integrations
in line with the profile. `omarchy theme update` only updates themes that are Git
clones, so it skips an Aranea installed this way.

Updating Aranea does not update your packages. That is
**Command center → Software → Update**, see [Updates](../desktop/updates.md).

## Remove

See what would happen first. The scripts are in the installed theme:

```bash
cd ~/.config/omarchy/themes/aranea
scripts/uninstall.sh --scope integration --dry-run
```

Removing the integration takes away the hooks, shell plugins, wallpaper timer,
managed files and saved state. It restores the files Aranea replaced and keeps
the theme folder:

```bash
scripts/uninstall.sh --scope integration --yes
```

A complete removal also removes the theme folder, so it needs another installed
theme to switch to:

```bash
scripts/uninstall.sh --scope complete --replacement-theme Omarchy --yes
```

Replace `Omarchy` with a theme you have. The guided installer offers both
removals too. Managed files you changed after the installation are kept.

## Check that it worked

`omarchy theme current` names the theme that is active now. If the removal
reported an error, see
[Uninstall safely](../troubleshooting/installation.md#uninstall-safely).
