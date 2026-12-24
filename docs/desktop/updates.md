# Updates

The update center shows which packages have updates and whether a reboot is
needed. Repository and AUR packages are listed apart.

![Aranea update center](../../screenshots/updates.webp)

It checks when the shell starts, every hour, and when you open it. AUR packages
need `yay`. When a check fails, the last good result stays and the panel says
**Check failed**.

## Install updates

Choose **Command center → Software → Update**. Omarchy's own updater does the
work.

If a source cannot be checked, see
[Updates appear empty or stale](../troubleshooting/panels.md#updates-appear-empty-or-stale).
