# Integrations

An integration themes another application, such as your terminal or browser. With
this page you turn one on or off and keep the settings you made yourself.

## Turn one on or off

Open **Settings → Aranea → Integrations** to inspect and toggle supported
integrations. For the same control from a checkout:

```bash
scripts/aranea-integrations status
scripts/aranea-integrations activate terminal --yes
scripts/aranea-integrations deactivate terminal --yes
```

Inspect the available IDs before changing one. Managed files are backed up
before theme content is linked. Restoration preserves files you customized
after installation. Some integrations supply assets or instructions for manual
use; browser profiles, for example, are not edited automatically.

## Check that it worked

`scripts/aranea-integrations status` lists every integration with whether it is
active, and whether the application is there:

```text
core           active     available
terminal       active     available
icons          inactive   available
qt             inactive   unavailable
```

The `icons` line above is off by choice. The `qt` line needs an application you do
not have.

The `developer` integration links optional Straylight configs for installed tools
(`nvim`, `starship`, `tmux`, `btop`, `lazygit`, `git`, `fzf`, `bat`, `delta`,
`yazi`, `zellij`), while `media` supplies optional fragments for `pavucontrol`,
`mpv`, and `zathura`. Notes for each integration live in its folder under
[integrations](../../integrations/).
