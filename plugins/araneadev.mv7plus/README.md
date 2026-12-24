# Aranea Shure MV7+

`araneadev.mv7plus` replaces Omarchy's MV7+ widget (`omarchy.mv7plus`). Its bar
button appears while the microphone is plugged in and disappears with it.

## Behaviour

- Left click opens the panel; right or middle click mutes.
- The filters sit on a web thread: lit when on, hollow when off, dashed when the
  microphone sets them itself in **Automatic**. Choosing one explains it and
  shows its control.
- The first key reveals the keyboard cursor. `↑↓` move, `←→` change or choose,
  `Enter` switches, `M` mutes, `Esc` closes.
- Settings live in the microphone, so they stay when you unplug it. A change it
  does not confirm is followed by a fresh read.

## Files

- `Panel.qml`: button, popup, keys and the helper (`omarchy-audio-mv7plus`).
- `MicDropdown.qml`, `MicThread.qml`: the view and the filter thread.
- `MicLogic.js`: commands, wording and what each key changes.
- `MicBridge.js`: the settings and command queue shared by every monitor's bar.
