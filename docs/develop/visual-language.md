# Visual language

Aranea's language is Straylight: green-tinted glass with cut corners, a mint
outline and one lit edge, named in spaced mono, inspired by the wallpapers and
by Gibson's Villa Straylight. Mint marks what is active, violet carries identity and depth,
and the wallpaper stays the quiet center. The thirty wallpapers vary their
setting and contrast while leaving room for readable desktop controls.

Every surface Aranea draws uses it: the bar and its workspaces, every bar
dropdown, the command menu, the clipboard, settings, toasts, the OSD, the
polkit prompt and the lock screen's password field. Apps carry as much of it
as their toolkit allows (see [Where it reaches](#where-it-reaches)).

## The language

| Element  | Rule                                                                                                                                                                                                            |
| -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Material | Green glass: a dark green vertical gradient over compositor blur, never lighter than an opacity floor that keeps body text at 7:1 even over a white wallpaper. Windows and app backgrounds take the same green. |
| Shape    | Two opposite corners cut (top-left and bottom-right). Small elements such as workspace tabs take a matching slant.                                                                                              |
| Light    | A mint outline runs round the whole cut shape, the top edge is lit mint fading to violet, and a soft glow sits outside. A side bar lights its inner side. Only the keyboard target is lit.                      |
| Type     | A surface is named by a spaced mono label (`UPLINK // WIRELESS`), a section by bold mono capitals (`OUTPUT`). Data, readouts and key hints are mono; reading text stays in the interface sans.                  |
| Motif    | The spider's web. A panel spins one in its top-right corner, dividers are taut threads that open into a web, and an empty list shows the spider on its thread.                                                  |
| Motion   | A panel's edge light runs in as it opens, within the existing open timing. Reduced motion shows the final state.                                                                                                |
| Colour   | Mint for active, violet for identity, amber and red for attention.                                                                                                                                              |

Its usability rules:

1. **Readability floor.** Glass never gets so thin that text loses contrast,
   on any wallpaper. Glow is for edges and selection, never body text.
2. **One "you are here".** One lit state marks the current workspace and the
   selected row.
3. **Readouts on the bar.** Volume and Wi-Fi signal read as mono figures
   beside their glyphs; a vertical bar shows the glyphs alone.
4. **One key-hint strip.** A panel shows its keys in one mono footer.
5. **Motion explains.** Opening motion shows where a panel came from and never
   holds input back.

## The kit

`plugins/araneadev.shared` draws the language; its README lists the switches.

- `StraylightSlab` is the cut glass with its mint outline and lit edge. `glass: false` makes it
  solid (settings, confirmation dialogs and the lock field), `tint` paints inside the cut, and
  `alert` turns the edge and outline urgent: a critical toast, a failed
  polkit attempt and a failed unlock all use it.
- `SurfaceCard` (menu, clipboard, settings, OSD, polkit) and `SpringPanel`
  (every bar dropdown, through `KeyboardPanelFrame`) are slabs.
- `StraylightSelection` lights the selected row: a mint gradient fill and a
  lit side bar. `StraylightLabel` is the spaced mono surface name,
  `WebDivider` the web-thread divider and `KeyHintStrip` the key footer.
- `WebCorner` is the web in a slab's corner (`web: true` on the slab; bar
  dropdowns and cards have it, a slab too small for one draws none), and
  `CutPlate` the small cut plate behind header glyphs, settings groups and
  buttons.
- `FocusFrame` marks the keyboard target with four corner brackets, mint on
  the left and violet on the right. It is drawn whenever Enter has a target;
  hover gets only a faint neutral fill.

Sizes, opacities and gradient stops are tokens in the `[straylight]` table
of `design/tokens.toml` (a 14 px cut, 5 px on small elements; green glass at 0.9 with a mint outline at 0.85,
solid at 0.97; selection at 0.12). Change them there and run
`scripts/generate-tokens --write`; the floor tests read the same values.

## Where it reaches

| Layer                                                       | What it gets                                                                                                                                                                                                               |
| ----------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Aranea's shell                                              | Everything above.                                                                                                                                                                                                          |
| Hyprland windows                                            | Slightly see-through over the blur (0.92 focused, 0.88 others; Omarchy's Glassy and opaque window toggles take over when on), square, a solid mint border on the focused window and a dim mint one on the others. No glow. |
| GTK apps                                                    | A faint mint selection tint, a mint rail on a selected row, lit edges under headerbars and over popovers and menus, hairline dividers, and the mint outline on the focused widget. Square.                                 |
| Qt apps                                                     | Aranea's colours through Omarchy's qtengine; the optional Kvantum palette matches the GTK selection.                                                                                                                       |
| Browser                                                     | Opt-in fragments: square Firefox chrome with a lit toolbar edge and a mint rail on the selected tab; a lit edge on the new tab.                                                                                            |
| Terminal, Neovim, btop                                      | Colours, on the green glass background; btop's bars run mint to violet, Neovim opens on the spider while Aranea is active, and the Starship prompt is a spider that turns red when a command fails.                        |
| Omarchy's own pickers and the stock widgets left on the bar | Colours, through the theme. They draw themselves.                                                                                                                                                                          |

`scripts/aranea-glass` turns on Omarchy's glass (compositor blur behind any
see-through surface) and adds blur rules for the bar, dropdowns, menu,
clipboard, settings, toasts and OSD. The polkit prompt is left unblurred.
Every slab reads correctly without blur.

## Material and color

| Role                 | Default   | Use                                            |
| -------------------- | --------- | ---------------------------------------------- |
| Background           | `#0e231c` | Straylight dark green base                     |
| Foreground           | `#edf3f6` | Primary names, values, and decisions           |
| Secondary foreground | `#8b96a6` | Supporting text                                |
| Mint                 | `#3bff9e` | Active, ready, healthy, and keyboard selection |
| Violet               | `#7a5cff` | Identity and secondary emphasis                |

Amber and red identify attention and critical states. Secondary captions and
hints use the shared 64% foreground opacity role. The bar is a glass slab by
default; its transparent switch chooses between that and a solid green slab.
Each workspace is a slanted chip; the focused one fills mint, shows its layout
(a square tiles, a circle scrolls, a triangle floats) and cycles the layout
when clicked. The clock's default reads `THU 04 DEC 15:52`, its time in mint.
The bar's text always uses the theme foreground: the slab stays dark enough
over any wallpaper.

## Proportion and rhythm

Shell surfaces, and the pills, buttons and cards on them, cut two corners; apps stay square. Compact spacing separates
sections, rows, and adjacent labels without crowding content. Long device
details elide before colliding with names or trailing controls. Wallpaper
choices reduce from four columns to two or one as width narrows.

Inter is the default interface family, with JetBrains Mono for technical
values, surface labels and key hints. Regular carries body text; Medium and
Semibold add emphasis. Appearance offers installed interface and monospace
choices, samples, and explicit Apply. Shared `Typography` keeps those roles
separate from the dedicated Nerd Font glyph face. Menu-specific font/payload
overrides retain precedence.

The current item (a connected network, the active output) keeps a mint marker
and label without a fill; only the keyboard target is lit.

## Motion

Dropdowns, modal cards, pickers, Settings, notifications, and OSD use a
spring from 94% scale to full size, and a panel's edge light runs in as it
opens. Opacity remains monotonic: 220 ms on opening and 120 ms on closing.
Hover and selection feedback takes 120 ms. The permanent bar and lock screen
do not spring; the workspace selection slides between fixed tab positions.

The launcher reveals identity, then tiles, then results. Artwork moves while
hit targets remain stationary; its spider stays fixed inside an orbital halo
of two thin layers turning at different speeds.

`SurfaceMotion` and `SpringValue` preserve the current presentation when a
transition reverses. Reduced motion stops active transitions and ambient loops
and assigns the final state immediately. Logical close releases input before
any decorative closing frame finishes. Busy states retain a static fallback.

Spring strength, damping, and scale come from `design/tokens.toml`. Desktop
windows use the matching `araneaSpring` Hyprland curve for opening/movement and
a quick monotonic close. `scripts/aranea-motion` supports legacy keywords and
Lua configuration. Shell cards animate themselves, avoiding a second compositor
scale transition on transparent layers.

## Identity system

Aranea's identity and canonical spider are fixed in the token generator.
Primary, reduced, and ceremony marks share their visual grammar with status
glyphs, menu motifs, and network lines. Keep their geometry consistent across
lock, idle, boot, and cursor surfaces.

Edit `design/tokens.toml` or a template, then run
`scripts/generate-tokens --write` and `--check`. Committed platform styles, QML
tokens, cursor files, and generated artwork are projections. Xcursor and
Hyprcursor share geometry; wallpaper IDs live in `wallpapers/manifest.toml`.
See [Development](development.md#design-tokens) for the editing workflow.

## Information panel hierarchy

Health leads with identity and decision state, then compact context
and optional details. Summary values use bold subtitle text. Shared spacing is
16 units between sections, eight between rows, and four between adjacent labels.
Web-thread dividers separate its groups; the fixed keyboard hint remains reachable.

Health shows issue rows before Resource details. CPU history has a full trace;
memory and disk sit side by side. Processes starts collapsed, and issues open
guided diagnostics. Missing evidence uses an unavailable summary and a missing
value marker.
