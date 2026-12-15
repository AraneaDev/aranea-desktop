---
layout: home
title: Aranea Desktop documentation
titleTemplate: false

hero:
  name: Aranea Desktop
  text: Make Omarchy your own
  tagline: Launch apps, switch windows and adjust audio from one bar. Choose how much of your desktop Aranea styles, from GTK controls to terminal colors.
  actions:
    - theme: brand
      text: Install
      link: /get-started/installation
    - theme: alt
      text: Take the tour
      link: /desktop/gallery
---

<div class="ar-frame">

![The Aranea desktop: the bar with its spider mark over the Silken Vault wallpaper](../screenshots/desktop.png)

</div>

Aranea gives [Omarchy](https://omarchy.org) one look and one set of controls, from the bar and its panels to the lock screen and the terminal. It installs from a checkout, and removes itself the same way.

## Tour the desktop

<div class="ar-tiles">
<div class="ar-tile">
<h3 class="ar-tile-title"><span class="glyph" aria-hidden="true">◎</span>Command center</h3>

![The command center open over the desktop](../screenshots/menu.png)

Press the spider to launch apps, find windows and reach every setting.

[The command center →](desktop/command-center.md)

</div>
<div class="ar-tile">
<h3 class="ar-tile-title"><span class="glyph" aria-hidden="true">≡</span>Bar controls</h3>

![The audio panel open under the bar](../screenshots/audio.png)

Network, audio and health, each one press away.

[Network, audio and health →](desktop/network-audio-system.md)

</div>
<div class="ar-tile">
<h3 class="ar-tile-title"><span class="glyph" aria-hidden="true">◇</span>Wallpapers</h3>

![The Orbital Sigil wallpaper](../backgrounds/variants/orbital-sigil.png)

Thirty scenes, picked by hand or changed through the day on a schedule.

[Wallpapers →](desktop/gallery.md#wallpapers)

</div>
<div class="ar-tile">
<h3 class="ar-tile-title"><span class="glyph" aria-hidden="true">✦</span>Screensavers</h3>

![The Neon Weaver screensaver](../screenshots/screensaver-neon-weaver.png)

Nine animated scenes that start when the desktop is idle.

[Screensavers →](desktop/gallery.md#screensavers)

</div>
</div>

## Choose an installation profile

- **minimal** sets up the desktop and GTK styling.
- **no_apps** adds the cursor, icons and artwork while leaving application integrations alone.
- **full** includes supported integrations for applications you already have.

On Omarchy, check that Git, `gum` and `jq` are available. Then open the guided installer.

```bash
git clone https://github.com/AraneaDev/aranea-desktop.git
cd aranea-desktop
./installer
```

[Installation](get-started/installation.md) covers the profiles and what to check afterwards.
