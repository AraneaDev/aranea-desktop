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
araneadev.audio/AudioHeader.qml|AUDIO // MIXER
araneadev.bluetooth/BluetoothHeader.qml|LINK // BLUETOOTH
araneadev.vpn/VpnHeader.qml|TUNNEL // VPN
araneadev.health/HealthDropdown.qml|VITALS // SYSTEM
araneadev.notifications/NotificationCenterContent.qml|SIGNALS // INBOX
araneadev.updates/UpdatePanel.qml|PATCH // UPDATES
araneadev.clock/ClockDropdown.qml|TIME // CALENDAR
araneadev.worldclock/WorldClockDropdown.qml|TIME // WORLD
araneadev.workspaces/WorkspacePanel.qml|GRID // WORKSPACES
LABELS
grep -Fq 'text: "SKY // FORECAST"' "$plugins/araneadev.weather/WeatherDropdown.qml" || fail "Weather must name its surface SKY // FORECAST"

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
for plugin in audio bluetooth clock health notifications tray updates vpn weather workspaces worldclock menu clipboard settings; do
  while IFS= read -r hit; do
    file="${hit%%:*}"
    line="${hit#*:}"
    line="${line%%:*}"
    context="$(sed -n "$((line > 5 ? line - 5 : 1)),${line}p" "$file")"
    grep -q 'objectName: "separatorLine"' <<<"$context" && continue
    fail "${file#"$repo_root"/}:$line: a section divider must be a web thread"
  done < <(grep -rnE 'Style\.spacing\.hairline|component Separator: Rectangle' "$plugins/araneadev.$plugin" --include=*.qml || true)
done

# The menu, clipboard and settings cards are Straylight glass.
for file in araneadev.menu/MenuSurface.qml araneadev.clipboard/ClipboardWindow.qml araneadev.settings/SettingsSurface.qml; do
  grep -Fq 'surfaceStyle: "straylight"' "$plugins/$file" || fail "$file: its card must be Straylight glass"
done
