# Aranea emojis

`araneadev.emojis` is a Straylight overlay clone of Omarchy's emoji picker
(`omarchy.emojis`).

## Responsibilities

- Load Omarchy's `emojis.json` catalog and filter entries by keyword tokens.
- Render a keyboard-driven emoji grid inside `SurfaceCard` + `OverlayChrome`
  with `FocusFrame` selection and `PointerMoveGate` hover settling.
- Insert the chosen emoji via Omarchy's `omarchy-menu-emoji-insert` helper.

`Emojis.qml` owns catalog and selection state; `EmojisWindow.qml` renders the
overlay window on-screen. Pure filtering and navigation live in `EmojiLogic.js`.
