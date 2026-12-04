# Aranea documentation

Each page answers one question. The [project README](../README.md) is the short
version.

## Get started

- [Installation](get-started/installation.md): how do I install Aranea, and which
  profile do I pick?
- [First look](get-started/first-look.md): where is everything, and how do I
  activate the theme, and how does the boot splash look?
- [Update and remove](get-started/update-and-remove.md): how do I bring it up to
  date, or take it off?

## Using the desktop

- [Command center](desktop/command-center.md): how do I find and open things by
  typing?
- [Network, audio and health](desktop/network-audio-system.md): which panel holds
  which hardware control?
- [Clock, world clock and weather](desktop/clock.md): how do I follow other cities
  and the weather?
- [Notifications and health](desktop/notifications-health.md): which notifications
  stay, and how do I look into an issue?
- [Clipboard and emoji](desktop/clipboard-emoji.md): how do I paste something from
  earlier, and who owns the emoji picker?
- [Updates](desktop/updates.md): which packages have updates, and how do I install
  them?
- [Prompts and passwordless sudo](desktop/prompts.md): what asks for my password,
  and how do I switch that off for a while?
- [More surfaces](desktop/more-surfaces.md): what else does Aranea style?
- [Gallery](desktop/gallery.md): what do the desktop, the wallpapers and the screensavers
  look like?

## Customize

- [Aranea settings](customize/settings.md): which setting is where, and how do I
  change the fonts or quiet hours?
- [Display scale](customize/display-scale.md): how do I make everything larger or
  smaller?
- [Wallpapers and schedule](customize/wallpapers.md): how do I pick a wallpaper, or
  let it change through the day?
- [Screensavers](customize/screensavers.md): how do I pick a scene and set when it
  starts?
- [Motion](customize/motion.md): how do I turn animations off?
- [Bar and panel groups](customize/bar-and-panels.md): how are the bar's controls
  grouped?
- [Command menu customization](customize/command-menu.md): how do I add my own
  entries?
- [Integrations](customize/integrations.md): how do I turn the theming of another
  application on or off?
- [Profiles, state and backups](customize/profiles-and-state.md): what does each
  profile include, and where does Aranea keep things?
- [Environment variables](customize/environment.md): which overrides are there?

## Troubleshooting

- [Start with the doctor](troubleshooting/doctor.md): which part needs attention,
  and what do I put in a bug report?
- [Installation and theme problems](troubleshooting/installation.md): why is Aranea
  not active, or not installing or leaving cleanly?
- [Panels, prompts and the bar](troubleshooting/panels.md): where did a control go,
  and why does a panel show the wrong thing?
- [A screensaver shows "Aw, Snap!"](troubleshooting/screensavers.md): what happened
  to the scene?

## Automation

- [Script commands and output](automation/scripts.md): how do I drive the scripts,
  and how do I know they worked?
- [Desktop state and panel routes](automation/desktop-state.md): how do I read the
  desktop's state or open a panel?

## Develop

- [Development](develop/development.md): how do I edit, test and release the
  project?
- [Captures and previews](develop/captures.md): how are the screenshots made?
- [Agent development](develop/agent-development.md): how does a coding agent work on
  it safely?
- [Architecture](develop/architecture.md): which module owns what?
- [Visual language](develop/visual-language.md): which rules does the look follow?
- [Icons](develop/icons.md): which icons are there?

The [bundled fonts](../fonts/README.md) have their own page in the repository.

## Where to run commands

Install the project from a Git checkout with `./installer`. The `scripts/`
helpers can be run from that checkout or from
`~/.config/omarchy/themes/aranea/scripts/` after installation.

Use [Automation](automation/scripts.md) for exact command syntax, JSON
contracts, and exit codes. The process exit code determines whether an operation
succeeded; a visible result or event alone is not confirmation.

## Report a problem

Start with [Troubleshooting](troubleshooting/doctor.md) and `scripts/aranea-doctor`.
Include the installation profile, affected panel, and diagnostic output when
opening a [GitHub issue](https://github.com/AraneaDev/aranea-desktop/issues).
