# Aranea Qt integration

Omarchy styles Qt apps through qtengine, which takes its palette from the
theme's `colors.toml`. That is what Qt apps show on an Omarchy desktop, and it
needs nothing from this directory: Qt apps get Aranea's colours, not its
Straylight shapes.

The `Aranea` directory is an optional palette for Kvantum users: the
selection is the lit Straylight row (foreground text on the selection tint)
and focus is mint, with square corners. Its `Aranea.kvconfig` lists the
palette roles; if Kvantum is absent, apply them through the host's native Qt
palette settings and keep `QT_STYLE_OVERRIDE` unset.

The integration is optional and does not replace a user's existing Qt theme
without an ownership backup.
