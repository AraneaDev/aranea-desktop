# Prompts and passwordless sudo

Aranea shows its own card when something needs your password. A switch on the bar
controls passwordless sudo.

## Authentication prompts

The card names the request, the account and the action, and says how the
authentication is going.

![Aranea authentication prompt](../../screenshots/polkit.webp)

If the card gives trouble, you can
[use the native prompt](../troubleshooting/panels.md#use-the-native-authentication-prompt).

## Passwordless sudo

The sudo control is always on the bar. White means passwordless sudo is on, dimmed
means it is off, and the tooltip says what a click does.

- Click while it is off to open Omarchy's duration picker: **15 minutes**,
  **1 Hour**, **1 Day** or **Permanently**. You confirm with your password.
- Click while it is on to turn it off.

Cancelling leaves it off. A temporary grant ends by itself, and the bar follows.
To check from a terminal, run `omarchy-sudo-passwordless --active`.
