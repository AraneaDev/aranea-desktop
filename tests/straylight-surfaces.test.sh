#!/usr/bin/env bash
# Contract for the Straylight surfaces (bar dropdowns, menu, clipboard,
# settings): each dropdown names its surface with a mono
# label, every footer key hint is the shared KeyHintStrip, and section
# dividers are web threads, not plain hairlines.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
plugins="$repo_root/plugins"
# Prints MESSAGE and fails the test.
fail() {
  echo "$1" >&2
  exit 1
}

while IFS='|' read -r file label; do
  grep -Fq "surfaceLabel: \"$label\"" "$plugins/$file" || fail "$file must name its surface $label"
done <<'LABELS'
araneadev.agents/AgentsHeader.qml|AGENTS // USAGE
araneadev.audio/AudioHeader.qml|AUDIO // MIXER
araneadev.mv7plus/MicDropdown.qml|VOICE // MV7+
araneadev.bluetooth/BluetoothHeader.qml|LINK // BLUETOOTH
araneadev.monitor/DisplaysDropdown.qml|DISPLAY // OUTPUTS
araneadev.vpn/VpnHeader.qml|TUNNEL // VPN
araneadev.health/HealthDropdown.qml|VITALS // SYSTEM
araneadev.notifications/NotificationCenterContent.qml|SIGNALS // INBOX
araneadev.updates/UpdatePanel.qml|PATCH // UPDATES
araneadev.clock/ClockDropdown.qml|TIME // CALENDAR
araneadev.worldclock/WorldClockDropdown.qml|TIME // WORLD
araneadev.workspaces/WorkspacePanel.qml|GRID // WORKSPACES
LABELS
grep -Fq 'text: "SKY // FORECAST"' "$plugins/araneadev.weather/WeatherDropdown.qml" || fail "Weather must name its surface SKY // FORECAST"
grep -Fq '"POWER // BATTERY"' "$plugins/araneadev.power/PowerDropdown.qml" || fail "Power must name its surface POWER // BATTERY"

# Every footer key hint is a KeyHintStrip: the line before its objectName
# (or id) opens the strip.
while IFS= read -r hit; do
  file="${hit%%:*}"
  line="${hit#*:}"
  line="${line%%:*}"
  opener="$(sed -n "1,${line}p" "$file" | grep -E '^\s*[A-Za-z.]+ \{' | tail -1)"
  grep -q 'KeyHintStrip {' <<<"$opener" || fail "${file#"$repo_root"/}:$line: the key hint must be a KeyHintStrip"
done < <(grep -rnE 'objectName: "keyHint"' "$plugins" --include=*.qml)

# Groups change at web threads, never plain hairlines. The one hairline
# left is the tray menu's separator entry, which an app puts in its menu.
# A plain one-pixel rule, however it is spelled.
hairline_pattern='Style\.spacing\.hairline|component Separator: Rectangle|^\s*(Layout\.preferredHeight|height): 1$'
for plugin in agents audio mv7plus bluetooth clock health monitor notifications power tray updates vpn weather workspaces worldclock menu clipboard settings osd polkit; do
  while IFS= read -r hit; do
    file="${hit%%:*}"
    line="${hit#*:}"
    line="${line%%:*}"
    context="$(sed -n "$((line > 5 ? line - 5 : 1)),${line}p" "$file")"
    grep -q 'objectName: "separatorLine"' <<<"$context" && continue
    # A short accent stroke (under a prompt, over a section title) is not a divider.
    grep -q 'objectName: "accentStroke"' <<<"$context" && continue
    # The OSD's level track is a meter, not a divider.
    grep -q 'objectName: "osdStrandTrack"' <<<"$context" && continue
    fail "${file#"$repo_root"/}:$line: a section divider must be a web thread"
  done < <(grep -rnE "$hairline_pattern" "$plugins/araneadev.$plugin" --include=*.qml || true)
done

# The clipboard's chrome lives in the shared plugin; it is held to the same rule.
chrome_file="$plugins/araneadev.shared/OverlayChrome.qml"
if grep -nE "$hairline_pattern" "$chrome_file" >/dev/null; then
  fail "${chrome_file#"$repo_root"/}: a section divider must be a web thread"
fi

# The menu, clipboard, settings, OSD and polkit cards are SurfaceCards (which
# are Straylight slabs), and toasts ask for the Straylight card.
for file in araneadev.menu/MenuSurface.qml araneadev.clipboard/ClipboardWindow.qml araneadev.settings/SettingsSurface.qml araneadev.osd/Osd.qml araneadev.polkit/PolkitWindow.qml; do
  grep -Fq 'SurfaceCard {' "$plugins/$file" || fail "$file: its card must be a Straylight SurfaceCard"
done
grep -Fq 'surfaceStyle: "straylight"' "$plugins/araneadev.notifications/Toasts.qml" || fail "Toasts.qml: toasts must be Straylight slabs"

# Settings has no scrim under it: secondary text stays at 0.7 or more so it
# holds 7:1 on the slab over a bright wallpaper.
if hits="$(grep -rnE '^\s*opacity: 0\.6[0-9]*$' "$plugins/araneadev.settings" --include=*.qml)"; then
  fail "settings secondary text below 0.7: ${hits//$'\n'/; }"
fi

# The polkit prompt: an authentication error lights the slab's edge, the card
# names itself, and its keys sit in the shared strip.
polkit_window="$plugins/araneadev.polkit/PolkitWindow.qml"
grep -Fq 'alert: panel.root.errorFlash' "$polkit_window" || fail "PolkitWindow.qml: an error must light the slab's edge"
grep -Fq "text: \"AUTH // POLKIT\"" "$polkit_window" || fail "PolkitWindow.qml: the prompt must name its surface"
grep -Fq 'Aranea.KeyHintStrip {' "$polkit_window" || fail "PolkitWindow.qml: its key hints must be the KeyHintStrip"

# The old frames are retired: CircuitFrame is gone, and SurfaceCard is
# Straylight only, so no plugin hands it a style, fill or border override.
[[ ! -e "$plugins/araneadev.shared/CircuitFrame.qml" ]] || fail "CircuitFrame.qml must be retired"
if hits="$(grep -rnE '\bCircuitFrame\b' "$plugins" "$repo_root/tests" --include=*.qml --include=qmldir)"; then
  fail "CircuitFrame is still referenced: ${hits//$'\n'/; }"
fi
while IFS= read -r file; do
  if awk '/SurfaceCard \{/{f=1; d=0} f{d+=gsub(/\{/,"{"); d-=gsub(/\}/,"}"); if ($0 ~ /^\s*(surfaceStyle|fillColor|borderSpecOverride|borderColor|surface):/ && d==1) {print FILENAME": "$0; found=1} if (d<=0) f=0} END{exit !found}' "$file"; then
    fail "${file#"$repo_root"/}: a SurfaceCard takes no old-style overrides"
  fi
done < <(grep -rlE 'SurfaceCard \{' "$plugins" --include=*.qml)

# The lock field is a solid slab, and its placeholder and error text keep
# 7:1 against it (the slab's lighter top colour at 0.97 over a white wallpaper).
lock_contrast() {
  python3 -I - "$1" <<'PY'
import sys
def lin(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def lum(rgb):
    return 0.2126 * lin(rgb[0]) + 0.7152 * lin(rgb[1]) + 0.0722 * lin(rgb[2])
h = sys.argv[1].lstrip('#')
text = lum([int(h[i:i + 2], 16) for i in (0, 2, 4)])
slab = lum([c * 0.97 + 255 * 0.03 for c in (0x14, 0x1c, 0x1e)])
print(int(100 * (max(text, slab) + 0.05) / (min(text, slab) + 0.05)))
PY
}
grep -Fq 'glass: false' "$plugins/araneadev.lock/LockAuthPanel.qml" || fail "the lock field must be the solid slab"
for key in placeholder text-error; do
  value="$(awk -v k="$key" '/^\[lock\]/{f=1; next} /^\[/{f=0} f && $1==k {gsub(/"/, "", $3); print $3}' "$repo_root/shell.toml")"
  [[ "$(lock_contrast "$value")" -ge 700 ]] || fail "[lock] $key ($value) must keep 7:1 on the lock field"
done
