# Aranea cursor integration

The repository ships SVG source artwork for 15 standard cursor roles:
`left_ptr`, `hand2`, `crosshair`, `watch`, `xterm`, `sb_v_double_arrow`,
`sb_h_double_arrow`, `bd_double_arrow`, `fd_double_arrow`, `fleur`, `grab`,
`grabbing`, `not-allowed`, `question_arrow`, and `copy`. The installer compiles
them to native Hyprcursor files for Hyprland and native Xcursor files with
standard CSS/X11 alias symlinks for compatibility. It then selects `Aranea`
in the desktop settings and refreshes the running Hyprland cursor manager.

The intended visual roles use only the Aranea mint and violet: mint for the
compact pointer and web lines, violet for the spider body and focus accents.
No cursor integration may replace the user's existing theme without an
ownership backup.

The managed theme is installed at `~/.local/share/icons/Aranea`, the standard
Hyprcursor/Xcursor search path. The installer also writes
`~/.config/uwsm/env.d/aranea-cursor`, so UWSM selects Aranea again on the next
login instead of reverting to `default`.
