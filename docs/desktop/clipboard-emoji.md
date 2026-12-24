# Clipboard and emoji

The clipboard picker opens over the desktop, searches as you type, and puts your
choice in the window you came from.

## Clipboard

The picker labels links, paths, colors, code, images and text. Likely secrets are
masked, and leave the history after ten minutes unless you pin them.

![Aranea clipboard picker](../../screenshots/clipboard.webp)

| Key                 | What it does                                     |
| ------------------- | ------------------------------------------------ |
| `Enter`             | Paste the outlined entry.                        |
| `Ctrl+P`            | Pin or unpin it. Pinned entries stay on top.     |
| `Delete`            | Remove it from the history.                      |
| `Ctrl+S`            | Mark it as a secret, or not.                     |
| `Space`             | Show a masked secret, while the search is empty. |
| `Ctrl+Shift+Delete` | Clear the history.                               |

To keep secrets longer or shorter, set `ARANEA_CLIPBOARD_SECRET_TTL_MS`, see
[Environment variables](../customize/environment.md).

## Emoji

The emoji picker renders in Aranea's Straylight `SurfaceCard` and `OverlayChrome`
frame with `FocusFrame` selection. Type one or more keywords to filter the grid,
move with the arrow keys or `Page Up`/`Page Down`, press `Enter` to insert the
selected glyph, and press `Esc` to clear the filter or close the picker.
