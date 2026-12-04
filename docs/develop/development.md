# Development

Start with [Contributing](../../CONTRIBUTING.md) for tool installation, Git hooks,
commit conventions, and pull requests. This guide covers source ownership,
local verification, and visual captures. [Architecture](architecture.md) explains
how the runtime pieces fit together.

## Repository map

| Path                        | Responsibility                                                         |
| --------------------------- | ---------------------------------------------------------------------- |
| `design/`                   | Canonical tokens and templates for generated projections               |
| `backgrounds/`, `branding/` | Wallpaper catalog, spider marks, motifs, and artwork                   |
| `integrations/`             | GTK, cursor, icons, terminal, browser, Qt, and application styling     |
| `plugins/`                  | Quickshell plugins, shared components, and pure logic modules          |
| `hooks/`, `scripts/`        | Installation, activation, state backends, and desktop helpers          |
| `tools/`                    | Quality gates, generators, preview renderers, and upstream reports     |
| `tests/`                    | Sandboxed shell contracts, JavaScript tests, and QML behavior fixtures |
| `screenshots/`              | Committed showcase PNGs and hero GIF                                   |
| `docs/`, `website/`         | Documentation pages and the site that publishes them                   |

## Local checks

Use the smallest relevant check while editing, then run the full gate before
handoff:

```bash
tests/run json-events install uninstall doctor installer
node --test tests/js/graph-logic.test.js
tests/qml-behaviour.test.sh shared
tools/check
```

`tests/run` accepts bare test names. `tools/check` runs format, lint, inline
documentation, asset/link validation, QML analysis, QML behavior, contract tests,
and runtime smoke checks. `--only format,lint,validate` selects stages;
`--fast` skips smoke and slow shell tests. QML/runtime coverage depends on the
host's Quickshell, Omarchy shell, and headless compositor tools. A skipped check
is a limitation to report, not a passed check.

### Design tokens

Edit `design/tokens.toml` for palette, shell surfaces, spacing, typography, and
motion. Target formats and asset geometry live in `design/templates/`.
Aranea's identity and canonical spider mark are fixed in the generator; there
is no separate branding configuration.

```bash
scripts/generate-tokens --write
scripts/generate-tokens --check
```

The generator produces committed runtime inputs, including QML values, platform
styles, mark variants, motifs, and cursors. Review these diffs but edit their
source, not the projections. Xcursor and Hyprcursor share cursor geometry. Font-derived icons
are owned by `scripts/generate-font-icon-theme`, with their accent resolved by
the token generator.

### Shared QML components

`plugins/araneadev.shared` owns repeated presentation and input contracts.
Examples include `SurfaceCard`, `BrandHeader`, `StatusRow`, `EmptyState`,
`Typography`, and the focus/motion primitives. `KeyboardInputFrame` forwards
keys; `KeyboardPanelFrame` adds the layer-shell panel. `InkText` aligns glyph
ink instead of text advance width.

Give reusable components explicit properties and action signals, token-backed
defaults, and a `qmldir` registration. Keep plugin lifecycle, IPC, cursor
identity, and process management in the owning plugin.

### JavaScript facades

Generated compatibility facades preserve the function names QML imports. Change
the focused source module beside a facade, add direct module tests, and regenerate:

```bash
node tools/js-facade-generator.mjs --write
node tools/js-facade-generator.mjs --check
```

Keep generated JavaScript compatible with QML. Do not add Node `require`, ES
module imports, or nested QML `.import` statements to the generated output.

### Extraction boundaries

Use `RuntimePaths.qml` for shared state roots and branding URLs. Preserve the
lock screen's intentional fixed Omarchy paths. Extract one responsibility at a
time: search belongs in `MenuSearch.js`, tree traversal in `MenuTree.js`, and
notification preferences in `NotificationSettings.js`.

Shared components render supplied state. Composition roots retain filtering,
persistence, launch queues, and service ownership. For example, `ClipboardResultsPane`
renders rows and emits `rowActivated`, while `Clipboard.qml` owns the history and
pasting.

## Captures

[Captures and previews](captures.md) covers the screenshots and the hero GIF.

## Documentation site

`docs/` is the source of the pages here and of the site. `website/` builds the site
with VitePress. [All pages](../README.md) is its sidebar, so a new page has to be
listed there. Images keep their link to the full capture, and the build makes the
small copies.

```bash
npm --prefix website ci --ignore-scripts
npm --prefix website run dev
npm --prefix website test
npm --prefix website run build
npm --prefix website run check
```

A pull request builds and checks the site. Each release publishes it. To publish a
fix to a page without a release, run the **Documentation site** workflow from
`master` with the ref to publish:

```bash
gh workflow run docs-site.yml --ref master -f ref=master
```

Run `npm --prefix website run og-image` when the desktop capture, the spider mark
or the tagline changes. It redraws the card that link previews show.

## Tracking upstream

`.omarchy-version` pins the Omarchy release last reviewed. Plugins declaring
`omarchy.clonedFrom` are forks, and all plugins depend on Omarchy shell modules.

The supported host is **Omarchy v4.5.0**, tested from dereferenced commit
`ac2690cd7be4f47e4a255f5e2e78d904d436b068`. Its annotated tag object is
`97e664bd971fa5a8691d89440d3738143499c438`; compare checkout HEAD with the
commit, not the tag object. Keep Qt 6.12 and CI's reviewed Quickshell build.
Point `ARANEA_QML_SHELL_DIR` at that checkout's `shell` for compatibility
checks, rather than the live desktop. The clock now uses the final host's
`WidgetButton.pressFeedbackButtons` API, so rc1 is no longer supported.

`.omarchy-next-version` names the next Omarchy, currently the **v4.6.0-rc3**
release candidate. CI runs the Arch QML checks against both, so Aranea keeps
working on the supported release and the coming one. Code that differs between
them checks what the host offers (a property it declares, a behaviour of its
native component) rather than a version number.

Usage collectors remain host-owned. Usage providers are discovered from their
records and enabled by default unless disabled in settings.
Aranea retains its provider tabs and fleet aggregation. Registered-account
refresh failures are named in the existing status area, while limit meters
continue to describe the active account; account switching stays host-owned.

```bash
tools/upstream-drift
tools/upstream-drift --diff
tools/upstream-drift --json
tools/upstream-drift --to quattro
```

The report watches forked plugin paths plus shell Commons, Ui, services, and
`shell.qml`. Port the intent into Aranea's decomposed files, run `tools/check`,
and update the pin in the same pull request. The Monday workflow maintains one
`upstream-drift` issue until the pin is current.

## Contributions

Document user-facing changes in the closest guide and update contract tests for
flags, JSON fields, and exit codes. Use conventional commits and a topic branch.
The release sequence is verified `master`, a release-please pull request, green
PR checks, then merge and version tag/GitHub release. Docs-only pushes are
excluded from the release workflow's push trigger; `workflow_dispatch` can run
it explicitly. See [Contributing](../../CONTRIBUTING.md#releases) for token setup
and release-PR checks.
