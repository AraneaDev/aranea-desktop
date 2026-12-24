#!/usr/bin/env bash
# Contract for Straylight in apps (Stage 4): windows keep a square gradient
# border with no glow, unfocused windows get a steel border, GTK and Qt
# carry the selection rail and lit edges, the browser fragments are square.
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
# Prints a failure and stops the contract.
fail() {
  printf 'straylight-apps: %s\n' "$*" >&2
  exit 1
}

# Hyprland: the unfocused border is the steel surface line, not Omarchy's grey.
inactive="$(awk -F' = ' '$1=="hyprland_inactive_border" {gsub(/"/, "", $2); print $2}' "$repo_root/colors.toml")"
[[ -n "$inactive" ]] || fail "colors.toml must set hyprland_inactive_border"
[[ "$inactive" != *595959* ]] || fail "hyprland_inactive_border must not be the stock grey"
# No glow and no rounding at runtime (user decision 2026-12-04).
if grep -nE 'shadow|rounding' "$repo_root/scripts/aranea-glass"; then
  fail "aranea-glass must set no window shadow or rounding"
fi

# GTK: square, a mint selection rail, lit header and popover edges, hairline
# dividers, and a focus outline that hover does not draw (Enter-target rule).
gtk="$repo_root/gtk.css"
if grep -nE 'border-radius: *[1-9]' "$gtk"; then
  fail "gtk.css: Straylight apps are square"
fi
# Prints, comments stripped, the body of every rule whose selector list
# contains SELECTOR.
gtk_rules() {
  sed 's|/\*.*\*/||g' "$gtk" | awk -v sel="$1" '
    /\/\*/ { incomment=1 }
    incomment { if (/\*\//) incomment=0; next }
    !open && index($0, sel) { want=1 }
    want && /\{/ { open=1 }
    open { print }
    open && /\}/ { open=0; want=0 }
  '
}
gtk_rules 'row:selected' | grep -Fq 'box-shadow: inset 2px 0 @accent' || fail "gtk.css: a selected row carries the mint rail"
# The rail is on rows only: per-cell GTK 3 tree views, tabs and grid tiles
# would each get a bar.
if gtk_rules '*:selected' | grep -Fq 'box-shadow'; then
  fail "gtk.css: the generic selection takes the tint, not the rail"
fi
gtk_rules 'headerbar {' | grep -Fq 'inset 0 -1px alpha(@accent' || fail "gtk.css: headerbars carry a lit bottom edge"
# libadwaita apps put their headerbar in a toolbar view's top bar.
gtk_rules 'toolbarview > .top-bar' | grep -Fq 'inset 0 -1px alpha(@accent' || fail "gtk.css: libadwaita top bars carry the lit edge"
gtk_rules 'popover > contents' | grep -Fq 'inset 0 1px alpha(@accent' || fail "gtk.css: popovers carry a lit top edge"
gtk_rules 'separator {' | grep -Fq 'alpha(@foreground, 0.08)' || fail "gtk.css: dividers are hairlines"
# GTK 3 reads :focus-visible and :focus-within as descendant selectors that
# match nothing, so focus uses :focus (the widget Enter acts on).
if grep -nE ':focus-(visible|within)' "$gtk"; then
  fail "gtk.css: GTK 3 cannot read :focus-visible or :focus-within"
fi
gtk_rules 'button:focus,' | grep -Fq 'outline: 1px solid alpha(@accent' || fail "gtk.css: focus draws the mint outline"
gtk_rules 'entry:focus' | grep -Fq 'outline: 1px solid alpha(@accent' || fail "gtk.css: a focused entry draws the mint outline"
if gtk_rules ':hover' | grep -Fq 'outline'; then
  fail "gtk.css: hover must not draw the focus outline"
fi
# Hover leaves the toolkit's own (lighter) hover fill alone.
if gtk_rules 'button:hover,' | grep -Fq 'background-color'; then
  fail "gtk.css: hover must not replace the toolkit's hover fill"
fi

# Every named colour gtk.css uses is defined (GTK drops a declaration that
# names an unknown colour, silently).
while IFS= read -r name; do
  grep -qE "^@define-color $name " "$gtk" || fail "gtk.css uses @$name without defining it"
done < <(grep -v '^@define-color' "$gtk" | grep -oE '@[a-z_0-9]+' | tr -d @ | sort -u)

# GTK 3 and GTK 4 both parse gtk.css without errors (77: no GTK or display).
set +e
parse="$("$repo_root/tools/render-gtk-preview" --check 2>&1)"
status=$?
set -e
[[ $status -eq 0 || $status -eq 77 ]] || fail "gtk.css does not parse: $parse"

# Without GTK's Python bindings (as in CI) the check skips; it never reports a
# parse error it did not see.
set +e
"$(command -v python3)" -S "$repo_root/tools/render-gtk-preview" --check >/dev/null 2>&1
status=$?
set -e
[[ $status -eq 77 ]] || fail "render-gtk-preview --check without GTK must skip (77), got $status"

# Qt (Kvantum, optional): the selection matches GTK's lit row, foreground text
# on the selection tint, with mint focus; its SVG draws no rounded corners.
kv="$repo_root/integrations/qt/kvantum/Aranea/Aranea.kvconfig"
foreground="$(awk -F' = ' '$1=="foreground" {gsub(/"/, "", $2); print $2}' "$repo_root/colors.toml")"
accent="$(awk -F' = ' '$1=="accent" {gsub(/"/, "", $2); print $2}' "$repo_root/colors.toml")"
grep -Fxq "HighlightedText=$foreground" "$kv" || fail "Kvantum: selected text is the foreground on the selection tint"
grep -Fxq "FocusColor=$accent" "$kv" || fail "Kvantum: focus is mint"
if grep -nE '\b(rx|ry)="[1-9]' "$repo_root/integrations/qt/kvantum/Aranea/Aranea.svg"; then
  fail "Kvantum: Straylight apps are square"
fi

# Browser fragments (opt-in): square Firefox chrome with a lit nav-bar edge
# and a mint rail on the selected tab; the new tab carries the lit edge.
chrome="$repo_root/integrations/browser/firefox/userChrome.css"
grep -Fq -- '--tab-border-radius: 0' "$chrome" || fail "Firefox: tabs are square"
grep -Fq -- '--toolbarbutton-border-radius: 0' "$chrome" || fail "Firefox: toolbar buttons are square"
grep -Eq 'linear-gradient\(90deg, var\(--aranea-accent\)' "$chrome" || fail "Firefox: the nav bar carries the lit edge"
grep -Fq 'inset 0 2px 0 var(--aranea-accent)' "$chrome" || fail "Firefox: the selected tab carries the mint rail"
newtab="$repo_root/integrations/browser/chromium/new-tab/style.css"
grep -Eq 'linear-gradient\(90deg, transparent, var\(--accent\)' "$newtab" || fail "new tab: the lit edge under the mark"

echo "straylight apps contract passed"
