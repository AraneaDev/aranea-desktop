# Installation and theme problems

For an Aranea that does not start, does not show up, or does not install or leave
cleanly. Run the [doctor](doctor.md) first.

## Aranea is not active

Check the current theme and switch back:

```bash
omarchy theme current
omarchy theme set aranea
```

Switching away from Aranea releases its theme-owned shell surfaces. If returning
does not restore them, run `scripts/aranea-doctor --fix`.

## Hooks or plugins are stale

Repair deployment and restart the shell:

```bash
scripts/aranea-doctor --fix
omarchy restart shell
```

If the doctor reports missing theme assets, update the theme before retrying.

## Installation failed

Read the failed step and any command offered to restore your previously active
theme. Inspect the plan before retrying:

```bash
scripts/install.sh --dry-run --yes
scripts/aranea-doctor --json
```

The guided installer needs both `gum` and `jq`. The direct CLI avoids the TUI,
but JSON mode and several supporting operations still need `jq`; a working
Omarchy installation must satisfy its own installer dependencies.

For a local-source installation, check that the source is a Git checkout with
the intended committed content. Uncommitted files are not included in the clone.
See [Installation](../get-started/installation.md#install-from-a-checkout) for the full
clone, directory, and install sequence.

## Uninstall safely

Preview integration removal, then run it:

```bash
scripts/uninstall.sh --dry-run --scope integration --yes
scripts/uninstall.sh --scope integration --yes
```

This keeps the installed theme directory. Complete removal also removes that
directory and selects an installed replacement theme:

```bash
scripts/uninstall.sh --scope complete --replacement-theme Omarchy --yes
```

Replace `Omarchy` with the theme you want to use. Restoration preserves managed
files you changed after installation. Use the uninstall command rather than
deleting its ownership records or theme directory manually.

Install and removal refuse to run at the same time. If either reports
`lifecycle_busy`, wait for the other to finish and retry; also check any reported
unsafe path. A small `lifecycle.lock` file can remain after removal.
