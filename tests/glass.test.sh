#!/usr/bin/env bash
# Contract for scripts/aranea-glass: apply turns on Omarchy's glass and blurs
# the bar and keyboard panel layers through one hyprctl eval, a missing
# hyprctl defers instead of failing, a rejected apply fails, and both theme
# hooks apply it.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
work_dir="$(mktemp -d)"
hyprctl_log="$work_dir/hyprctl.log"

PATH="$repo_root/tests/fake-bin:$PATH" ARANEA_HYPRCTL_LOG="$hyprctl_log" \
  "$repo_root/scripts/aranea-glass" apply >/dev/null
grep -q '^eval ' "$hyprctl_log"
grep -Fq 'require("default.hypr.glass")()' "$hyprctl_log"
grep -Fq '^(omarchy-bar|omarchy-keyboard-panel|aranea-settings|omarchy-notifications|omarchy-osd)$" }, blur = true, ignore_alpha = 0.3' "$hyprctl_log"
# The polkit prompt's scrim is lock-grade and theme-dependent: no threshold
# safely separates it from the glass, so it is not blurred.
if grep -Fq 'omarchy-polkit' "$hyprctl_log"; then
  echo 'the polkit prompt must not be blurred' >&2
  exit 1
fi
# The menu and clipboard are full-screen layers under a 0.5 scrim: blur only
# what is more opaque than the scrim (the 0.9 glass), never the whole screen.
grep -Fq '^(omarchy-menu|omarchy-clipboard)$" }, blur = true, ignore_alpha = 0.6' "$hyprctl_log"
grep -Fq 'blur = true' "$hyprctl_log"

output="$(ARANEA_HYPRCTL="$work_dir/no-such-hyprctl" "$repo_root/scripts/aranea-glass" apply)"
grep -Fxq 'glass: deferred' <<<"$output"

rejecting="$work_dir/rejecting-hyprctl"
printf '#!/usr/bin/env bash\necho "error: no such rule"\n' >"$rejecting"
chmod +x "$rejecting"
if ARANEA_HYPRCTL="$rejecting" "$repo_root/scripts/aranea-glass" apply 2>/dev/null; then
  echo "a rejected apply must fail" >&2
  exit 1
fi

# Windows take the picked mockup's glass: see-through with blur behind,
# square corners and no glow (the user's no-glow rule for windows).
grep -Fq 'o.window(".*", { opacity = "0.92 0.88" })' "$hyprctl_log"
# A floating workspace stays opaque, as Omarchy keeps it: its rule comes after.
rule_line="$(grep -n 'o.window(".\*"' "$hyprctl_log" | head -1 | cut -d: -f1)"
floating_line="$(grep -nF 'o.window({ tag = "omarchy-floating-workspace" }, { opacity = "1.0 override 1.0 override" })' "$hyprctl_log" | head -1 | cut -d: -f1)"
[[ -n "$floating_line" && "$floating_line" -gt "$rule_line" ]]
# Square corners and no shadow are Omarchy's defaults; the user's own
# looknfeel and Omarchy's floating-workspace shadows are left alone.
if grep -Eq 'rounding|shadow' "$hyprctl_log"; then
  echo "aranea-glass must not override rounding or shadows" >&2
  exit 1
fi

# Omarchy's own window opacity toggles (Glassy or opaque) keep charge, in
# the state folder Omarchy always writes them to.
for toggle in window-glassy window-opaque; do
  toggle_log="$work_dir/$toggle.log"
  mkdir -p "$HOME/.local/state/omarchy/toggles/hypr"
  : >"$HOME/.local/state/omarchy/toggles/hypr/$toggle.lua"
  PATH="$repo_root/tests/fake-bin:$PATH" ARANEA_HYPRCTL_LOG="$toggle_log" \
    "$repo_root/scripts/aranea-glass" apply >/dev/null
  if grep -Fq 'o.window(".*"' "$toggle_log"; then
    echo "the window opacity rule must defer to Omarchy's $toggle" >&2
    exit 1
  fi
  rm -f "$HOME/.local/state/omarchy/toggles/hypr/$toggle.lua"
done

for hook in theme-set post-boot; do
  grep -Fq 'scripts/aranea-glass" apply' "$repo_root/hooks/$hook"
done

echo "glass contract passed"
