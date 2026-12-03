# Aranea documentation

Each page answers one question. The [project README](../README.md) is the short
version.

## Get started

- [Getting started](getting-started.md): how do I install, activate, update or
  remove Aranea?

## Using the desktop

- [Features](features.md): where is each control, and what does each panel do?
- [Gallery](gallery.md): what do the desktop, the wallpapers and the screensavers
  look like?

## Customize

- [Configuration](configuration.md): how do I change wallpapers, schedules, fonts
  and integrations?

## Troubleshooting

- [Troubleshooting](troubleshooting.md): how do I find out what is wrong and
  repair it?

## Automation

- [Automation](automation.md): how do I drive the scripts and read their output?

## Develop

- [Development](development.md): how do I edit, test, capture and release the
  project?
- [Agent development](agent-development.md): how does a coding agent work on it
  safely?
- [Architecture](architecture.md): which module owns what?
- [Visual language](visual-language.md): which rules does the look follow?
- [Icons](icons.md): which icons are there?

The [bundled fonts](../fonts/README.md) have their own page in the repository.

## Where to run commands

Install the project from a Git checkout with `./installer`. The `scripts/`
helpers can be run from that checkout or from
`~/.config/omarchy/themes/aranea/scripts/` after installation.

Use [Automation](automation.md) for exact command syntax, JSON
contracts, and exit codes. The process exit code determines whether an operation
succeeded; a visible result or event alone is not confirmation.

## Report a problem

Start with [Troubleshooting](troubleshooting.md) and `scripts/aranea-doctor`.
Include the installation profile, affected panel, and diagnostic output when
opening a [GitHub issue](https://github.com/AraneaDev/aranea-desktop/issues).
