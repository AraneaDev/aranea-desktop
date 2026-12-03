# Clipboard and emoji

Both pickers open over the desktop, search as you type, and put your choice in
the window you came from.

## Clipboard

The picker labels links, paths, colors, code, images and text. Likely secrets are
masked, and leave the history after ten minutes unless you pin them.

![Aranea clipboard picker](../../screenshots/clipboard.png)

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

Recent emoji come first. **Enter** inserts the selected one and **Shift+Enter**
copies it.

![Aranea emoji picker](../../screenshots/emojis.png)
