# Features

These sections move into their own pages next.

## Wallpapers and motion

Choose from thirty scenes, with **Silken Vault** as the default. The
collection includes city, rail, rooftop, desert, ocean, orbital, and interior
scenes. **Neural Deck** is the command room; **Ghost in the Wire** is the
cybernetic portrait. [The catalog](configuration.md#wallpapers) lists their
stable command-line IDs, which sometimes differ from the displayed titles.

Twelve scenes have 3840×2160 delivery images; **Orbital Relay** is 3840×1280.
Sources, prompts, and export details are in [Artwork](../backgrounds/ARTWORK.md).

In **Settings → Aranea → Schedule**, create as many daily time/image entries as
you need, keeping at least one. Entries use unique 24-hour times and take effect
when saved. Motion has a separate on/off control in Appearance.

## Desktop settings

**Command center → Settings → Aranea** opens a centered window with Appearance,
Display, Schedule, Integrations, Screensavers, and Notifications pages. Longer pages scroll
inside the window, and navigation retains your drafts.

Wallpaper and display scale use explicit **Apply** and **Discard** controls.
Fonts also require **Apply**; resetting fonts changes the draft. Schedule entries
use **Save schedule**. Motion, integration toggles,
and Do not disturb apply immediately. The Appearance wallpaper chooser stays
collapsed until you request it; font choices offer search and preview samples.
Display accepts decimal scales and distinguishes effective scaling from whether
it was saved for later sessions.

## Screensavers

**Settings → Aranea → Screensavers** offers nine live scenes: Silk Journey, Neon Weaver,
and Spiderfall with the spider; Kanji Drift, Silken Flow, Neon Depths, Orbital Loom,
Blackglass Foundry, and Crystal Bloom without it.
All share Aranea's dark palette and mint/violet lighting. Choose
one scene or shuffle available scenes. **Apply scene** saves that choice;
**Preview** opens fullscreen without saving. Move the pointer, click, or press
a key after the launch grace period to return to the picker with your drafts intact.

A ready browser tab that crashes is reloaded once on its existing monitor. The
scene must render again within its readiness deadline. A repeated crash or failed
reload closes the owned screensaver and restores the desktop; crash details remain
available in the session status.

Automatic sessions use the managed session integration while Aranea is active.
Omarchy retains inactivity, Stay awake, wake and lock control. Screensaver and
lock deadlines both count from last activity; edit them with the separate
**Apply timing** controls. See [screensaver configuration](configuration.md#choose-screensavers-and-timing).

## Integrations

Profiles select supported application integrations, including terminal,
developer, browser, media, and Qt styling. You can inspect their state and
activate or deactivate them individually in **Settings → Aranea → Integrations**.
Managed changes use backups; customized files are preserved during restoration.
See [Profiles](configuration.md#profiles) and [Integrations](configuration.md#integrations).
