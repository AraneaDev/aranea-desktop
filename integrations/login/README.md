# Aranea login screen

Omarchy draws its login screen in the active theme's colours. This optional
extra adds Aranea's shapes: webs in two corners, a cut-corner password field and
a status line. The logo, the keys and the password check stay Omarchy's.

It changes a system setting, so no Aranea installer turns it on. From the
theme's folder:

```bash
scripts/aranea-login-screen install
scripts/aranea-login-screen status
scripts/aranea-login-screen remove
```

`install` and `remove` ask for your password. You see the result the next time
you log out. Run `remove` before you uninstall Aranea.

## If something goes wrong

- Omarchy's own files are never edited. If Aranea's screen fails to load,
  Omarchy's opens in its place.
- After an Omarchy update that changes the login screen, Omarchy's own one shows
  until you run `install` again.
- To undo it by hand, run `sudo omarchy-system-login <user>` from a console, and
  add `--autologin` if you had that on.

## Files

- `Splash.qml`: the screen. `greeter`: starts it, or Omarchy's when the files it
  was built from have changed.
- `scripts/aranea-login-screen` builds the rest from the installed Omarchy into
  `/usr/local/lib/aranea-login` and points `/etc/greetd/config.toml` at it.
