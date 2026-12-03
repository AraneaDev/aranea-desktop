# Aranea documentation

Each page answers one question. The [project README](../README.md) is the short
version.

## Get started

- [Installation](get-started/installation.md): how do I install Aranea, and which
  profile do I pick?
- [First look](get-started/first-look.md): where is everything, and how do I
  activate the theme and the boot splash?
- [Update and remove](get-started/update-and-remove.md): how do I bring it up to
  date, or take it off?

## Using the desktop

- [Command center](desktop/command-center.md): how do I find and open things by
  typing?
- [Network, audio and system](desktop/network-audio-system.md): which panel holds
  which hardware control?
- [Clock, world clock and weather](desktop/clock.md): how do I follow other cities
  and the weather?
- [Notifications and health](desktop/notifications-health.md): which notifications
  stay, and how do I look into an issue?
- [Clipboard and emoji](desktop/clipboard-emoji.md): how do I paste something from
  earlier?
- [Updates](desktop/updates.md): which packages have updates, and how do I install
  them?
- [Prompts and passwordless sudo](desktop/prompts.md): what asks for my password,
  and how do I switch that off for a while?
- [More surfaces](desktop/more-surfaces.md): what else does Aranea style?
- [Gallery](desktop/gallery.md): what do the desktop, the wallpapers and the screensavers
  look like?

## Customize

- [Features](features.md): which settings, wallpapers and screensavers are there?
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
