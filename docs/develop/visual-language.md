# Visual language

Aranea uses dark instrument surfaces, mint signals, and violet depth around a
quiet working center. Signal Shrine places the spider in a rain-soaked alley;
Neural Deck depicts a physical command room. The thirty wallpapers vary their
setting and contrast while leaving room for readable desktop controls.

The launcher leads with identity, search, and Files and Terminal.
Its commands form a compact single column of six groups. Search and submenus
use smaller headers, and short screens compress the opening composition to
preserve useful result space. Settings and dropdowns share the same
shaded material. The bar's obsidian shelf keeps controls legible over bright
wallpapers. Status graphics represent available system evidence.

Settings and popup reading surfaces use opaque fills. Decorative
corner traces and header gradients stay dimmer than the keyboard focus reticle.
Ordinary popups use neutral borders, preserving configured edge widths.

## Material and color

| Role                 | Default   | Use                                            |
| -------------------- | --------- | ---------------------------------------------- |
| Background           | `#08090b` | Obsidian base                                  |
| Foreground           | `#edf3f6` | Primary names, values, and decisions           |
| Secondary foreground | `#8b96a6` | Supporting text                                |
| Mint                 | `#3bff9e` | Active, ready, healthy, and keyboard selection |
| Violet               | `#7a5cff` | Identity and secondary emphasis                |

Amber and red identify attention and critical states. Neutral frames let content
lead; error and urgent surfaces retain semantic colors. Secondary captions and
hints use the shared 64% foreground opacity role.

## Proportion and rhythm

Panels follow the desktop's configured window rounding and border width,
including square corners and zero-width borders. Compact spacing separates
sections, rows, and adjacent labels without crowding content. Long device details
elide before colliding with names or trailing controls. Wallpaper choices reduce
from four columns to two or one as width narrows.

Inter is the default interface family, with JetBrains Mono for technical values.
Regular carries body text; Medium and Semibold add emphasis. Appearance offers
installed interface and monospace choices, samples, and explicit Apply. Shared
`Typography` keeps those roles separate from the dedicated Nerd Font glyph face.
Menu-specific font/payload overrides retain precedence.

Current choices use a soft mint/violet tint and inset marker. Tabs and actions
use an illuminated underline, a restrained bezel, and clearance below the label.
Keyboard targets use four corner brackets and a mint side tick. Shared focus
components draw that treatment; hosts own cursor identity and activation.

## Motion

Dropdowns, modal cards, pickers, Settings, notifications, and OSD use a
spring from 94% scale to full size. Opacity remains monotonic: 220 ms on opening
and 120 ms on closing. Hover and selection feedback takes 120 ms. The permanent
bar and lock screen do not spring; the workspace selection filament slides
between fixed button positions.

The launcher reveals identity, then tiles, then results. Artwork moves while
hit targets remain stationary. Its spider stays fixed inside moving bezel
accents. Two thin halo layers turn at different speeds around that fixed mark.
Reading surfaces keep ambient edge sweeps off; explicitly enabled sweeps
stop when the window is hidden or motion is disabled.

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
Neutral hairlines divide content; the fixed keyboard hint remains reachable.

Health shows issue rows before Resource details. CPU history has a full trace;
memory and disk sit side by side. Processes starts collapsed, and issues open
guided diagnostics. Missing evidence uses an unavailable summary and a missing
value marker.

## Straylight (in progress)

Straylight is the language Aranea is moving to, inspired by the wallpapers and
by Gibson's black glass. So far the bar, the workspaces widget and every
bar dropdown (Network, Audio, Bluetooth, VPN, Health, Notifications, Updates,
Tray, Clock, World clock, Weather, Workspaces), the command menu, the
clipboard, settings, toasts, the OSD, the polkit prompt and the lock screen's
password field use it, and the frames of the language above are retired.
A critical toast, a failed polkit attempt or a failed unlock lights the
slab's edge and outline in the urgent colour. Omarchy's own pickers take
Aranea's colours only.

Apps carry what they can. Windows keep the square mint-to-violet border on
the focused window and a dim steel border on the others, with no glow. GTK
apps tint selection with faint mint, and a selected row also gets a mint rail
on its leading edge. Headerbars (and libadwaita's top bars) have a lit bottom
edge, popovers and menus a lit top edge, and dividers are hairlines. The mint
outline marks the focused widget, the one Enter acts on; hover keeps the
toolkit's own fill. Qt apps take Aranea's colours through Omarchy's qtengine;
the optional Kvantum palette matches the GTK selection. The opt-in browser
fragments are square, with a lit edge under the Firefox toolbar and the new
tab's heading.

| Element  | Rule                                                                                                                                                            |
| -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Material | Smoked black glass: a dark vertical gradient over compositor blur, never lighter than an opacity floor that keeps body text at 7:1 even over a white wallpaper. |
| Shape    | Two opposite corners cut (top-left and bottom-right). Small elements such as workspace tabs take a matching slant.                                              |
| Light    | One edge is lit mint fading to violet, with a soft outer glow. The bar lights the edge that faces your windows. Only the selected item glows.                   |
| Type     | A surface is named by a spaced mono label (`UPLINK // WIRELESS`). Data and readouts are mono; reading text stays in the interface sans.                         |
| Motif    | Web-thread dividers replace neutral hairlines where groups change.                                                                                              |
| Motion   | A panel's edge light runs in as it opens, within the existing open timing. Reduced motion shows the final state.                                                |
| Colour   | The palette is unchanged: mint for active, violet for identity, amber and red for attention.                                                                    |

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

`StraylightSlab`, `StraylightLabel`, `StraylightSelection`, `WebDivider` and
`KeyHintStrip` in `plugins/araneadev.shared` draw it; see that README for the
switches. Its sizes, opacities and gradient stops are tokens in the
`[straylight]` table of `design/tokens.toml`: change them there and run
`scripts/generate-tokens --write`. The floor tests read the same values.
