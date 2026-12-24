#!/usr/bin/env bash
# Every interactive window retains decorative closing frames without input.
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
for file in MenuWindow ClipboardWindow PolkitWindow SettingsWindow; do
  path="$(rg --files "$repo_root/plugins" | rg "/$file.qml$")"
  rg -q 'Aranea.OverlayRevealGate' "$path"
  rg -q 'window: panel' "$path"
  rg -q 'active: panel.visible' "$path"
  rg -q 'Aranea.SurfaceMotion' "$path"
  rg -q 'visible: surfaceMotion.present' "$path"
  rg -q 'WlrKeyboardFocus.None' "$path"
  rg -q 'mask: Region' "$path"
  rg -q 'scale: surfaceMotion.scale' "$path"
done
rg -q '!surfaceMotion.running' "$repo_root/plugins/araneadev.settings/SettingsWindow.qml"
# Tooltip native windows use the same passive, whole-bubble presentation.
rg -q 'id: tooltipMotion' "$repo_root/plugins/araneadev.bar/BarTooltipWindow.qml"
rg -q 'visible: tooltipMotion.present' "$repo_root/plugins/araneadev.bar/BarTooltipWindow.qml"
