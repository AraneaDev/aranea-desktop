# Architecture

Aranea has three main responsibilities: generate a consistent desktop style,
compose Omarchy shell surfaces, and manage local integrations.
Those responsibilities have separate editing and runtime boundaries.

## System shape

```text
design/tokens.toml ─┐
design/templates ───┴─> token generator ─> committed styles and assets ─┐
shared QML components ──────────────┐                                  │
focused JS modules ─> JS facades ───┴─> plugin roots ──────────────────┼─> Omarchy / Quickshell
hooks and command backends ────────────────────────────────────────────┘
            └─> local state and host integrations
```

| Layer              | Owns                                                       | Boundary                                 |
| ------------------ | ---------------------------------------------------------- | ---------------------------------------- |
| Tokens/templates   | Palette, dimensions, typography, motion, asset projections | No plugin state or host detection        |
| Shared QML         | Presentation, input frames, runtime paths                  | No plugin lifecycle or process ownership |
| Plugin roots       | Composition, services, IPC, interaction                    | Reuse shared contracts and tokens        |
| Focused JavaScript | Pure normalization and domain logic                        | No window lifecycle or I/O               |
| Generated facades  | Stable QML-compatible exports                              | Regenerate rather than hand-edit         |
| Hooks/scripts      | Install, activate, repair, persist, execute                | Keep presentation in QML/templates       |

## Token flow

`design/tokens.toml` and `design/templates/` feed
`scripts/generate-tokens`. Identity and the canonical spider are fixed in the
generator. Generated CSS, TOML, QML, SVG, raster, and cursor files are committed
runtime inputs and review artifacts, not editing sources.

```bash
scripts/generate-tokens --write
scripts/generate-tokens --check
```

Xcursor and Hyprcursor share geometry. The font-icon generator supplies glyph
geometry, and token generation resolves its accent. Wallpaper artwork is
cataloged separately through stable IDs in `wallpapers/manifest.toml`.

## Runtime composition

Plugin entry points compose local state, feature components, shared chrome, and
pure logic. Shared `BrandHeader`, `StatusRow`, `SurfaceCard`, `Typography`,
keyboard frames, and motion/focus primitives accept explicit properties and
signals. Hosts keep cursor identity, focus policy, activation, and lifecycle.
`RuntimePaths.qml` centralizes state and branding paths.

Wallpaper schedule mutations (`configure`, `on`, and `off`) share a lock beside
the schedule configuration. `aranea-wallpaper` acquires it before reading saved
entries or timer runtime state and retains it through commit or exact rollback.
This also serializes Settings saves with direct CLI changes; status remains a
read-only observation.

Extract repeated, stable contracts. Leave one-off interactions or behavior tied
to a particular service in the owning plugin. Window visibility must not become
the lifetime of an accepted background operation.

## Consolidated panel ownership

| Host                          | Pages                                     | Ownership                                                                       |
| ----------------------------- | ----------------------------------------- | ------------------------------------------------------------------------------- |
| `araneadev.network/Panel.qml` | Network, VPN, Bluetooth                   | One popup and selected tab; children retain data, credentials, actions, and IPC |
| Audio                         | Outputs, inputs, application audio, media | Shared default-device state and active-capture badge                            |

Hosted children suppress their own bar icons/windows. Legacy VPN/Bluetooth open
routes select the host page. Network page changes coordinate polling, scanning,
prompts, and keyboard handling; `N`, `V`, and `B` select pages and hosted
Bluetooth uses `T` for power. Health is a standalone bar widget and dropdown that uses the
shared Health service through HealthBridge.

Network keeps `NetworkTelemetry.qml` as a persistent child for its connection
read process, 1.5-second polling, throughput and ping measurements, and Link
graph history. The Panel passes its open state and band-change suppression,
keeps public aliases and sample forwarders, and invokes measurement and graph
resets at their existing close-handler positions. Closing stops future polls;
an in-flight read still applies, without adding closed-panel graph samples.
The Panel retains pages, window lifecycle, view data, and IPC, and carries out
what Enter and clicks ask for. Four more children own the rest:

- `NetworkWifi.qml`: networks in range, scanning, join/leave/forget (one at a
  time), and the passphrase prompt.
- `NetworkDnsBand.qml`: the DNS provider and Wi-Fi band, and the single command
  runner both share, with its last-click-wins DNS queue.
- `NetworkProfiles.qml`: the NetworkManager device/profile poll, saved-network
  forgetting, and the VPN apps file behind the status line.
- `NetworkCursor.qml`: the keyboard cursor. It decides where Enter may act and
  never acts itself.

The Panel's open handler sets `NetworkWifi.active`, refreshes, then calls
`NetworkCursor.open()`, in that order: a binding on the open state could still
hold its old value there, and the cursor must be placed on the refreshed lists.

Bar keeps `BarForegroundController.qml` as a persistent child for wallpaper
contrast probes, their 120 ms debounce, the wallpaper watcher, retained color,
and foreground animation restoration. The root supplies edge, size, and theme
colors and exposes the transparency state through aliases. Transparency applies before the asynchronous result; opaque resets
and valid results restore animation after two deferred turns, and only the newest
jump does so when two overlap. In-flight probes
survive visibility and transparency changes, and overlapping refreshes retain
the existing skip behavior.

`Bar.qml` holds the state and the calls Omarchy makes; its children do the work
(`BarPanelRouter`, `BarPluginApis`, `BarClicks`, `BarTooltip`, `BarDrag`) and
`BarWindow` draws one monitor. Names that Omarchy's shell and widgets call stay
on the root, as forwarders.

`repair-shell-config` removes redundant child entries only when their host is
present. The bar exposes Notifications, Network, Audio, and Health, with a
disclosed tray. `BarGroupIcon.qml` owns the Network vector geometry; the button
supplies semantic color.

## Screensaver settings ownership

The Python `Supervisor.run` remains the sole session lifecycle owner. Private
phase helpers launch renderers, wait for mapping/placement, and publish readiness.
Event observation is shared, while setup and steady-state callers retain their
different monitor-removal exit order and close-before-recovery checks. Cleanup,
resource scopes, signal restoration, and all deadlines remain with the supervisor.

`ScreensaversPage.qml` keeps independent scene/mode and exact-second timing drafts
inside the persistent `SettingsSurface`. Selection and navigation have no command
side effects. `SettingsLogic.command` allowlists catalog identities, modes and
strict timing seconds; `SettingsController` alone owns processes, operation results
and fresh readback. Scene Apply never changes timing; Preview saves neither draft.
Accepted custom or delegated stock Preview hides the Settings overlay so renderer
input is reachable, while the controller and drafts survive. Acceptance does not
claim renderer readiness. Failed launches and reads retain actionable errors.

Timing updates keep unedited precise seconds until their individual field is
changed. The UI edits whole minutes or explicit zero/Disabled, with lock after
screensaver when both are enabled. A reload acknowledgment confirms only the
reload command; labels describe configured deadlines. Timing remains editable
when scene state is unavailable. Capture transactions preserve both drafts, mode,
selection, feedback and per-page gallery scroll, install inert owner snapshots,
and block owner reads, saves and renderer starts. The offscreen Settings fixture
renders the actual production surface; no new full capture manifest entry is
claimed before its native screenshot exists.

## Desktop search and actions

The menu's root is a compact grouped single column. Root search combines apps,
commands, Settings, windows/workspaces, and supported desktop actions;
submenus and dmenu retain their scoped list behavior.

`DesktopSearchSources.qml` adapts existing app/menu/history state and live
compositor snapshots. Its active lease gates subscriptions; refreshes coalesce
at 100 ms and stale generations are discarded. `DesktopSearchRanking.js` and
`MenuSearch.js` provide pure matching through `DesktopSearchLogic.js`.
`DesktopSearchTargets.js` produces typed records and argument-array requests.

The menu owns ranking and selected canonical keys. Activation resolves a fresh
synchronous snapshot instead of trusting cached results. Missing compositor data
removes only live results; vanished targets fail without closing the menu.
Apps/commands reuse their existing handlers. Detached argument-array dispatch
means submission was accepted, not that the external command finished.

Desktop actions have a separate keep-loaded controller. `DesktopActionRecords.js`
projects DND, audio, and wallpaper state; `DesktopActionState.js` tracks one
request per family by generation. Notification preference echoes, Audio's
`AudioDefaults.qml`, and tracked wallpaper processes/readback confirm results.
DND/audio/wallpaper deadlines are three/four/fifteen seconds. Closing the menu
releases observation leases without cancelling accepted actions. Fixtures refuse
dispatch and cannot replace outstanding requests.

`MenuSurface.qml` supplies production content to both the live window and inert
renderer. Placement, pointer gates, cursor state, and lifecycle stay in hosts.

## Logic and facade decomposition

Keep public facade exports stable while extracting one pure domain at a time
into sibling modules. Add direct tests and regenerate with:

```bash
node tools/js-facade-generator.mjs --write
node tools/js-facade-generator.mjs --check
```

For example, `MenuSearch.js` owns search and `MenuTree.js` owns traversal.
Shared throughput graphs use `GraphLogic.js` for bounded sample history and plot
math, `LinkGraph.qml` for presentation, and plugin-owned live sampling. History
resets when the interface changes; illustrative capture names do not turn graph
samples into invented telemetry.

## Validation boundaries

Use focused shell/JS/QML checks while editing, then `tools/check` for handoff.
Generator drift, formatting, links, assets, inline docs, QML behavior, coverage,
and runtime smoke are separate gates. `tools/check --fast` is an iteration aid.
Host-dependent checks that are unavailable need an explicit limitation in the
handoff; offscreen fixtures do not prove live portal, focus, or application reuse.

## Further reading

- [Development](development.md): source edits, checks, captures, and upstream tracking.
- [Agent development guide](agent-development.md): automated editing and handoff.
- [Automation](../automation/scripts.md): script output, schemas, and recovery.
- [Visual language](visual-language.md): design decisions and shared treatments.
