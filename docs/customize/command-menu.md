# Command menu customization

After this page your own entries are in the command center.

## Add or override entries

Add or override menu entries in
`~/.config/omarchy/extensions/omarchy-menu.jsonc`. Aranea merges this JSONC file
over Omarchy's default menu, with later fields taking precedence for matching
item IDs. Changes are watched and apply without a shell restart.

## Favorites and recent applications

Pinned and recently launched application IDs are stored in
`$XDG_STATE_HOME/aranea/menu.json` (normally
`~/.local/state/aranea/menu.json`). Use **Ctrl+P** on a selected application to
change its pinned state.

## Check that it worked

Open the command center and search for the name of your entry. There is no need to
restart the shell.
