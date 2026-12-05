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
grep -Fq 'rounding = 0' "$hyprctl_log"
grep -Fq 'shadow = { enabled = false }' "$hyprctl_log"

# Omarchy's own Glassy windows toggle keeps charge of window opacity.
glassy_log="$work_dir/glassy.log"
mkdir -p "$XDG_STATE_HOME/omarchy/toggles/hypr"
: >"$XDG_STATE_HOME/omarchy/toggles/hypr/window-glassy.lua"
PATH="$repo_root/tests/fake-bin:$PATH" ARANEA_HYPRCTL_LOG="$glassy_log" \
  "$repo_root/scripts/aranea-glass" apply >/dev/null
if grep -Fq 'o.window(".*"' "$glassy_log"; then
  echo "the window opacity rule must defer to Omarchy's Glassy windows" >&2
  exit 1
fi
grep -Fq 'rounding = 0' "$glassy_log"
rm -f "$XDG_STATE_HOME/omarchy/toggles/hypr/window-glassy.lua"

for hook in theme-set post-boot; do
  grep -Fq 'scripts/aranea-glass" apply' "$repo_root/hooks/$hook"
done

echo "glass contract passed"
