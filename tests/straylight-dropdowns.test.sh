#!/usr/bin/env bash
# Contract for the Straylight dropdowns: each names its surface with a mono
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
araneadev.audio/AudioHeader.qml|AUDIO // OUTPUT
araneadev.bluetooth/BluetoothHeader.qml|LINK // BLUETOOTH
araneadev.vpn/VpnHeader.qml|TUNNEL // VPN
araneadev.health/HealthDropdown.qml|VITALS // SYSTEM
araneadev.notifications/NotificationCenterContent.qml|SIGNALS // INBOX
araneadev.updates/UpdatePanel.qml|PATCH // UPDATES
araneadev.clock/ClockDropdown.qml|TIME // CALENDAR
araneadev.worldclock/WorldClockDropdown.qml|TIME // ZONES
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

# No plain hairline separators left in the dropdowns that had them.
for file in araneadev.clock/ClockDropdown.qml araneadev.vpn/VpnDropdown.qml araneadev.weather/WeatherDropdown.qml; do
  if grep -qE 'component Separator: Rectangle' "$plugins/$file"; then
    fail "$file: section separators must be web threads"
  fi
done
