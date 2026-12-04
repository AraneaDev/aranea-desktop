#!/usr/bin/env bash
# Contract for scripts/deploy-plugins-safely: it is wired into both hooks,
# stops quickshell and restarts the shell, calls repair-shell-config, and
# repairs shell.json even when every plugin is already deployed on disk (a
# plugin present but never registered must not stay silently disabled).
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

[[ -x "$repo_root/scripts/deploy-plugins-safely" ]]
grep -Fq 'deploy-plugins-safely' "$repo_root/hooks/theme-set"
grep -Fq 'deploy-plugins-safely' "$repo_root/hooks/post-boot"
grep -Fq 'quickshell kill' "$repo_root/scripts/deploy-plugins-safely"
grep -Fq 'omarchy restart shell' "$repo_root/scripts/deploy-plugins-safely"
grep -Fq 'repair-shell-config' "$repo_root/scripts/deploy-plugins-safely"
grep -Fq 'araneadev.shared' "$repo_root/scripts/deploy-plugins-safely"
grep -Fq 'araneadev.vpn' "$repo_root/scripts/deploy-plugins-safely"
bash -n "$repo_root/scripts/deploy-plugins-safely"

# A plugin can end up deployed on disk without ever being registered in
# shell.json (a manual deploy, an update that skipped the theme-set/post-boot
# hooks). deploy-plugins-safely must repair shell.json even when every plugin
# already matches its source and no live redeploy is needed, so the config
# self-heals on the very next boot or theme-set instead of staying silently
# disabled indefinitely.
work_dir="$(mktemp -d)"
export ARANEA_STATE_ROOT="$work_dir/state"
config_dir="$work_dir/config"
plugins_dir="$config_dir/plugins"
mkdir -p "$plugins_dir" "$work_dir/bin" "$HOME/.local/state/omarchy/current/theme"
cp -a "$repo_root/branding" "$HOME/.local/state/omarchy/current/theme/branding"
printf '#!/usr/bin/env bash\nexit 1\n' >"$work_dir/bin/omarchy-hyprland-session-locked"
chmod +x "$work_dir/bin/omarchy-hyprland-session-locked"
export PATH="$work_dir/bin:$PATH"
cat >"$config_dir/shell.json" <<'EOF'
{"plugins": [{"id": "araneadev.lock"}], "disabledPlugins": []}
EOF
for plugin_id in araneadev.lock araneadev.menu araneadev.bar araneadev.notifications araneadev.health araneadev.clipboard araneadev.polkit araneadev.osd araneadev.workspaces araneadev.updates araneadev.audio araneadev.bluetooth araneadev.network araneadev.vpn araneadev.clock araneadev.worldclock araneadev.weather araneadev.tray; do
  cp -a "$repo_root/plugins/$plugin_id" "$plugins_dir/$plugin_id"
done

"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir"

jq -e '.bar.id == "araneadev.bar"' "$config_dir/shell.json" >/dev/null
jq -e '([.plugins[].id] | sort) == (["araneadev.settings", "araneadev.clipboard", "araneadev.health", "araneadev.lock", "araneadev.notifications", "araneadev.osd", "araneadev.polkit", "araneadev.updates", "araneadev.workspaces"] | sort)' "$config_dir/shell.json" >/dev/null

# A settings plugin missing from the target is deployed and registered; the
# unrelated plugin and its inline settings survive deployment/release/return.
jq '.plugins += [{id:"user.widget", option:7}] | .userSettings = {keep:true}' "$config_dir/shell.json" >"$config_dir/shell.next"
mv "$config_dir/shell.next" "$config_dir/shell.json"
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir"
test -f "$plugins_dir/araneadev.settings/Settings.qml"
diff -qr "$repo_root/plugins/araneadev.settings" "$plugins_dir/araneadev.settings"
jq -e '([.plugins[].id | select(. == "araneadev.settings")] | length) == 1
  and (.plugins | map(select(.id == "user.widget"))) == [{id:"user.widget", option:7}]
  and .userSettings.keep' "$config_dir/shell.json" >/dev/null
"$repo_root/scripts/release-shell-config" "$config_dir/shell.json"
jq -e '([.plugins[].id] | index("araneadev.settings")) == null and .userSettings.keep' "$config_dir/shell.json" >/dev/null
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir"
jq -e '([.plugins[].id | select(. == "araneadev.settings")] | length) == 1 and .userSettings.keep' "$config_dir/shell.json" >/dev/null

# --- 4d: a missing argument prints a usage line and exits 2
rc=0
out="$("$repo_root/scripts/deploy-plugins-safely" 2>&1)" || rc=$?
[[ $rc -eq 2 ]] || exit 1
grep -Fq 'Usage: scripts/deploy-plugins-safely <theme-root> [target-root]' <<<"$out"
rc=0
out="$("$repo_root/scripts/deploy-plugin" 2>&1)" || rc=$?
[[ $rc -eq 2 ]] || exit 1
grep -Fq 'Usage: scripts/deploy-plugin <source-dir> <target-dir>' <<<"$out"

echo "shell deployment lifecycle contract passed"

# The removed Projects and Activity plugins are neither shipped nor deployed.
for removed_id in araneadev.projects araneadev.activity; do
  [[ ! -e "$repo_root/plugins/$removed_id" && ! -e "$plugins_dir/$removed_id" ]] || {
    echo "$removed_id is still deployed" >&2
    exit 1
  }
done

# A theme switch releases the plugins and keeps the user's own; both install
# profiles bring them back.
mkdir -p "$HOME/.config/omarchy/themes/aranea"
cp -a "$repo_root/scripts" "$HOME/.config/omarchy/themes/aranea/scripts"
cp "$config_dir/shell.json" "$HOME/.config/omarchy/shell.json"
"$repo_root/hooks/theme-set" tokyo-night
jq -e '([.plugins[].id]|index("araneadev.settings"))==null
  and (.plugins|map(select(.id=="user.widget")))==[{id:"user.widget",option:7}]' "$HOME/.config/omarchy/shell.json" >/dev/null
cp "$HOME/.config/omarchy/shell.json" "$config_dir/shell.json"
for install_profile in full no_apps; do
  printf '%s\n' "$install_profile" >"$ARANEA_STATE_ROOT/profile"
  "$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir"
  jq -e '([.plugins[].id|select(.=="araneadev.settings")]|length)==1' "$config_dir/shell.json" >/dev/null
  "$repo_root/scripts/release-shell-config" "$config_dir/shell.json"
  jq -e '([.plugins[].id]|index("araneadev.settings"))==null' "$config_dir/shell.json" >/dev/null
done
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir"

# The sudo wrapper is really deployed before repair splits the stock native
# indicator; a second no-op deploy keeps the exact layout/settings projection.
printf '{"bar":{"layout":{"center":[{"id":"omarchy.indicators","items":["Dnd",{"id":"PasswordlessSudo","duration":30}]}]}},"userSettings":{"keep":true}}\n' >"$config_dir/shell.json"
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir" >/dev/null
diff -qr "$repo_root/plugins/araneadev.sudo" "$plugins_dir/araneadev.sudo"
jq -e '.bar.layout.center[0].items==["Dnd"]
  and .bar.layout.center[1]=={id:"araneadev.sudo",nativeSettings:{duration:30}}
  and ([.plugins[].id]|index("araneadev.sudo"))!=null and .userSettings.keep' "$config_dir/shell.json" >/dev/null
cp "$config_dir/shell.json" "$work_dir/sudo-repaired.json"
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir" >/dev/null
cmp "$config_dir/shell.json" "$work_dir/sudo-repaired.json"
"$repo_root/scripts/release-shell-config" "$config_dir/shell.json" >/dev/null
jq -e '.bar.layout.center==[{id:"omarchy.indicators",items:["Dnd",{id:"PasswordlessSudo",duration:30}]}]
  and ([.plugins[].id]|index("araneadev.sudo"))==null and .userSettings.keep' "$config_dir/shell.json" >/dev/null

# Copies of the plugins handed back to Omarchy are removed on deploy, even
# when every kept plugin is already up to date; the kept ones are untouched.
retired_ids=(araneadev.agents araneadev.emojis araneadev.monitor araneadev.power araneadev.workspaces)
mkdir -p "$plugins_dir/araneadev.power"
printf '{"id":"araneadev.power"}\n' >"$plugins_dir/araneadev.power/manifest.json"
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir" >/dev/null
[[ ! -e "$plugins_dir/araneadev.power" ]] || {
  echo "retired plugin removed on deploy: araneadev.power is still there" >&2
  exit 1
}
for plugin_id in araneadev.bar araneadev.clipboard araneadev.sudo; do
  diff -qr "$repo_root/plugins/$plugin_id" "$plugins_dir/$plugin_id"
done

# While the session is locked nothing is removed.
printf '#!/usr/bin/env bash\nexit 0\n' >"$work_dir/bin/omarchy-hyprland-session-locked"
for retired_id in "${retired_ids[@]}"; do
  mkdir -p "$plugins_dir/$retired_id"
  printf '{"id":"%s"}\n' "$retired_id" >"$plugins_dir/$retired_id/manifest.json"
done
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir" 2>/dev/null
for retired_id in "${retired_ids[@]}"; do
  [[ -f "$plugins_dir/$retired_id/manifest.json" ]] || {
    echo "retired plugin kept while locked: $retired_id was removed" >&2
    exit 1
  }
done
printf '#!/usr/bin/env bash\nexit 1\n' >"$work_dir/bin/omarchy-hyprland-session-locked"
# A dangling symlink left where a retired plugin was is removed too, and so
# are the retired emoji picker's recents.
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir" >/dev/null
ln -s "$work_dir/no-such-plugin" "$plugins_dir/araneadev.emojis"
mkdir -p "$ARANEA_STATE_ROOT"
printf '{"recent":[]}\n' >"$ARANEA_STATE_ROOT/emoji-recent.json"
"$repo_root/scripts/deploy-plugins-safely" "$repo_root" "$plugins_dir" >/dev/null
[[ ! -L "$plugins_dir/araneadev.emojis" && ! -e "$plugins_dir/araneadev.emojis" ]] || {
  echo "a dangling retired plugin link survived deploy" >&2
  exit 1
}
[[ ! -e "$ARANEA_STATE_ROOT/emoji-recent.json" ]] || {
  echo "the retired emoji recents survived deploy" >&2
  exit 1
}
echo "retired plugin copies contract passed"
