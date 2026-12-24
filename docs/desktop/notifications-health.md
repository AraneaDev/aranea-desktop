# Notifications and health

This page shows where notifications wait, which ones stay, and how to look into a
Health issue.

## Read notifications

Notifications collect in the notification center on the bar. The indicator is
mint when something is waiting and red when something critical is.

![Aranea notification center](../../screenshots/notifications.webp)

In the notification center, critical notifications stay until dismissed; their
toast disappears after one minute. The center holds up to 100 items and drops
ordinary ones first. Anything older than seven days leaves the list.

Do not disturb and quiet hours decide what may interrupt you. Set them in
[Notifications and quiet hours](../customize/settings.md#notifications-and-quiet-hours).

## Look into a Health issue

Health has its own icon and dropdown on the bar. It opens on an overview; press → or click **Issues** for
the list. Select an issue to open its diagnostics and the ways
to recover. Opening diagnostics does not restart a service or container.

![System health](../../screenshots/health.webp)

A container you stopped on purpose can be acknowledged. That hides this stop and
not later failures. [Resolve a Health issue](../troubleshooting/panels.md#resolve-a-health-issue)
has the steps.
