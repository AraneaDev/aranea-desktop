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
grep -Fq '^(omarchy-menu|omarchy-clipboard|omarchy-emojis|omarchy-dock-apps|omarchy-reminders|omarchy-network-qr|omarchy-fingerprint|omarchy-network-speedtest)$" }, blur = true, ignore_alpha = 0.6' "$hyprctl_log"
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
grep -Fq 'match = { class = ".*" }, opacity = "0.92 0.88" })' "$hyprctl_log"
# A floating workspace stays opaque, as Omarchy keeps it: its rule comes after.
rule_line="$(grep -nF 'match = { class = ".*" }' "$hyprctl_log" | head -1 | cut -d: -f1)"
floating_line="$(grep -nF 'match = { tag = "omarchy-floating-workspace" }, opacity = "1.0 override 1.0 override" })' "$hyprctl_log" | head -1 | cut -d: -f1)"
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
  if grep -Fq 'match = { class = ".*" }' "$toggle_log"; then
    echo "the window opacity rule must defer to Omarchy's $toggle" >&2
    exit 1
  fi
  rm -f "$HOME/.local/state/omarchy/toggles/hypr/$toggle.lua"
done

# Applies can repeat in one Lua state (post-boot, then theme-set or a
# GlassKeeper re-apply), so each apply switches off the rules the last one
# added and names its window rules, which Hyprland merges when redeclared:
# two applies leave one live copy of each rule.
for name in aranea-glass-windows aranea-glass-floating-workspace; do
  grep -Fq "name = \"$name\"" "$hyprctl_log" || {
    echo "window rule $name is named" >&2
    exit 1
  }
done
lua_bin="$(command -v lua5.4 || command -v lua || true)"
[[ -n "$lua_bin" ]] || {
  echo "lua is required to run the glass Lua" >&2
  exit 1
}
eval_dir="$work_dir/evals"
mkdir -p "$eval_dir"
saving="$work_dir/saving-hyprctl"
cat >"$saving" <<'SH'
#!/usr/bin/env bash
[[ "$1" == eval ]] || exit 0
count=$(find "$ARANEA_EVAL_DIR" -name '*.lua' | wc -l)
printf '%s\n' "$2" >"$ARANEA_EVAL_DIR/$((count + 1)).lua"
echo ok
SH
chmod +x "$saving"
for _ in 1 2; do
  ARANEA_EVAL_DIR="$eval_dir" ARANEA_HYPRCTL="$saving" "$repo_root/scripts/aranea-glass" apply >/dev/null
done
live="$(
  "$lua_bin" - "$eval_dir/1.lua" "$eval_dir/2.lua" <<'LUA'
local rules = {}
local function rule(kind)
  return function(spec)
    local r = { kind = kind, enabled = true }
    function r:set_enabled(value) self.enabled = value end
    table.insert(rules, r)
    return r
  end
end
hl = { window_rule = rule("window"), layer_rule = rule("layer"), config = function() end }
package.preload["default.hypr.glass"] = function() return function() end end
for _, file in ipairs(arg) do assert(loadfile(file))() end
local live = { window = 0, layer = 0 }
for _, r in ipairs(rules) do if r.enabled then live[r.kind] = live[r.kind] + 1 end end
print(live.window .. " " .. live.layer .. " " .. #rules)
LUA
)"
[[ "$live" == "2 2 8" ]] || {
  echo "two applies must leave one live copy of each rule (window layer total): $live" >&2
  exit 1
}

for hook in theme-set post-boot; do
  grep -Fq 'scripts/aranea-glass" apply' "$repo_root/hooks/$hook"
done

echo "glass contract passed"
