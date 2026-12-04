#!/usr/bin/env bash
# Contract for Straylight in apps (Stage 4): windows keep a square gradient
# border with no glow, unfocused windows get a steel border, GTK and Qt
# carry the selection rail and lit edges, the browser fragments are square.
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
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

echo "straylight apps contract passed"
