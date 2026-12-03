#!/usr/bin/env bash
# Contract for scripts/uninstall.sh: removes Aranea's hooks (only its own),
# hands the shell back, removes the plugins, the wallpaper timer and Aranea's
# state, restores saved gsettings, and is safe to run twice. Restoring the
# managed files themselves is covered by tests/ownership.test.sh.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

hooks="$HOME/.config/omarchy/hooks"
plugins="$HOME/.config/omarchy/plugins"
units="$HOME/.config/systemd/user"
mkdir -p "$hooks/theme-set.d" "$hooks/post-boot.d" "$plugins/araneadev.bar" "$plugins/araneadev.settings" "$plugins/other.plugin" \
  "$units" "$XDG_STATE_HOME/aranea/gsettings" "$XDG_DATA_HOME/icons/Aranea/cursors"
cp "$repo_root/hooks/theme-set" "$hooks/theme-set.d/theme-set"
cp "$repo_root/hooks/post-boot" "$hooks/post-boot.d/post-boot"
printf '#!/bin/bash\n# my own hook\n' >"$hooks/theme-set.d/mine"
: >"$units/aranea-wallpaper-day-night.timer"
: >"$units/aranea-wallpaper-day-night.service"
printf "'Adwaita'\n" >"$XDG_STATE_HOME/aranea/gsettings/org.gnome.desktop.interface.icon-theme"
printf "'Old Sans 11'\n" >"$XDG_STATE_HOME/aranea/gsettings/org.gnome.desktop.interface.font-name"
printf "'Inter 9'\n" >"$XDG_STATE_HOME/aranea/gsettings/org.gnome.desktop.interface.font-name.applied"
printf "1.25\n" >"$XDG_STATE_HOME/aranea/gsettings/org.gnome.desktop.interface.text-scaling-factor"
printf "1.0\n" >"$XDG_STATE_HOME/aranea/gsettings/org.gnome.desktop.interface.text-scaling-factor.applied"
# Report a later independent font edit but the still-owned scaling projection.
cat >"$ARANEA_TEST_SANDBOX/gsettings" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "gsettings $*" >>"$ARANEA_TEST_SANDBOX/guard.log"
if [[ $1 == get ]]; then
  case "$3" in
    font-name) printf "'User Sans 18'\n" ;;
    text-scaling-factor) printf '1.0\n' ;;
  esac
fi
STUB
chmod +x "$ARANEA_TEST_SANDBOX/gsettings"
export PATH="$ARANEA_TEST_SANDBOX:$PATH"
printf '{"bar":{"id":"araneadev.bar"},"plugins":[{"id":"araneadev.settings"},{"id":"user.widget","option":7}],"userSettings":{"keep":true}}\n' >"$HOME/.config/omarchy/shell.json"
mkdir -p "$XDG_CONFIG_HOME/aranea"
printf 'dawn=06:00\n' >"$XDG_CONFIG_HOME/aranea/wallpaper-schedule.conf"
# State left by the removed Projects and agent features goes with the rest.
for leftover in projects.json project-actions.json agent-activity.json; do
  printf '{}\n' >"$XDG_STATE_HOME/aranea/$leftover"
done

# A held lifecycle lock refuses removal before anything changes.
exec {held_fd}<>"$XDG_STATE_HOME/aranea/lifecycle.lock"
flock -x "$held_fd"
status=0
"$repo_root/scripts/uninstall.sh" --json --yes >"$TMPDIR/busy-events" || status=$?
exec {held_fd}>&-
[[ "$status" == 1 ]] || {
  echo 'uninstaller ran while another lifecycle operation held the lock' >&2
  exit 1
}
jq -es 'last.event == "completed" and last.status == "failed" and last.code == "lifecycle_busy"' "$TMPDIR/busy-events" >/dev/null
[[ -e "$hooks/theme-set.d/theme-set" && -e "$plugins/araneadev.bar" && -e "$XDG_STATE_HOME/aranea/projects.json" ]]

"$repo_root/scripts/uninstall.sh" --yes >/dev/null

[[ ! -e "$hooks/theme-set.d/theme-set" && ! -e "$hooks/post-boot.d/post-boot" ]]
[[ -e "$hooks/theme-set.d/mine" ]]
[[ ! -e "$plugins/araneadev.bar" && ! -e "$plugins/araneadev.settings" && -e "$plugins/other.plugin" ]]
jq -e ' .plugins == [{id:"user.widget",option:7}] and .userSettings.keep' "$HOME/.config/omarchy/shell.json" >/dev/null
[[ ! -e "$units/aranea-wallpaper-day-night.timer" && ! -e "$units/aranea-wallpaper-day-night.service" ]]
[[ "$(find "$XDG_STATE_HOME/aranea" -type f)" == "$XDG_STATE_HOME/aranea/lifecycle.lock" ]] || {
  echo 'uninstall left state besides the lifecycle lock' >&2
  exit 1
}
[[ ! -e "$XDG_CONFIG_HOME/aranea" ]]
[[ ! -e "$XDG_DATA_HOME/icons/Aranea" ]]
jq -e '.bar.id != "araneadev.bar"' "$HOME/.config/omarchy/shell.json" >/dev/null
grep -Fq "gsettings set org.gnome.desktop.interface icon-theme 'Adwaita'" "$ARANEA_TEST_SANDBOX/guard.log"
if grep -Fq "gsettings set org.gnome.desktop.interface font-name 'Old Sans 11'" "$ARANEA_TEST_SANDBOX/guard.log"; then exit 1; fi
grep -Fq 'gsettings set org.gnome.desktop.interface text-scaling-factor 1.25' "$ARANEA_TEST_SANDBOX/guard.log"
grep -Fq 'systemctl --user disable --now aranea-wallpaper-day-night.timer' "$ARANEA_TEST_SANDBOX/guard.log"

json_output="$("$repo_root/scripts/uninstall.sh" --json --dry-run --yes --scope integration)"
first_event=1
last_event=''
while IFS= read -r event; do
  [[ -n "$event" ]] || continue
  jq -e '.schema == 1 and .operation == "uninstall" and .timestamp and .event' <<<"$event" >/dev/null
  if ((first_event)); then
    jq -e '.event == "started" and .data.scope == "integration" and .data.dry_run == true' <<<"$event" >/dev/null
    first_event=0
  fi
  last_event="$event"
done <<<"$json_output"
jq -e '.event == "completed" and .status == "ok"' <<<"$last_event" >/dev/null

mkdir -p "$HOME/.config/omarchy/themes/aranea"
"$repo_root/scripts/uninstall.sh" --json --yes --scope complete >/dev/null
grep -Fq 'omarchy theme remove aranea' "$ARANEA_TEST_SANDBOX/guard.log"

invalid_scope_status=0
"$repo_root/scripts/uninstall.sh" --json --scope invalid >/dev/null 2>&1 || invalid_scope_status=$?
[[ "$invalid_scope_status" == 2 ]]

# A second run finds nothing to do and still succeeds.
"$repo_root/scripts/uninstall.sh" --yes >/dev/null

# --dry-run changes nothing.
mkdir -p "$plugins/araneadev.menu"
"$repo_root/scripts/uninstall.sh" --dry-run >/dev/null
[[ -e "$plugins/araneadev.menu" ]]

# --- 4d review: a same-named user hook stays; no ledger is fine; backups of
# files the user customised survive; desktop settings fall back to reset
rm -rf "$XDG_STATE_HOME/aranea"
printf '#!/bin/bash\n# my own theme-set hook\n' >"$hooks/theme-set.d/theme-set"
"$repo_root/scripts/uninstall.sh" --yes >/dev/null
[[ -e "$hooks/theme-set.d/theme-set" ]]

custom="$HOME/.config/starship.toml"
mkdir -p "$XDG_STATE_HOME/aranea/backups$(dirname "$custom")" "$XDG_STATE_HOME/aranea/gsettings"
printf 'original\n' >"$XDG_STATE_HOME/aranea/backups$custom"
printf 'customised\n' >"$custom"
printf '%s\n' "$custom" >"$XDG_STATE_HOME/aranea/managed-files"
printf "'Aranea-icons'\n" >"$XDG_STATE_HOME/aranea/gsettings/org.gnome.desktop.interface.icon-theme"
: >"$ARANEA_TEST_SANDBOX/guard.log"
"$repo_root/scripts/uninstall.sh" --yes >/dev/null
[[ "$(<"$custom")" == customised ]]
[[ "$(<"$XDG_STATE_HOME/aranea/backups$custom")" == original ]]
grep -Fqx "$custom" "$XDG_STATE_HOME/aranea/managed-files"
grep -Fq 'gsettings reset org.gnome.desktop.interface icon-theme' "$ARANEA_TEST_SANDBOX/guard.log"
if grep -Fq "icon-theme 'Aranea-icons'" "$ARANEA_TEST_SANDBOX/guard.log"; then
  echo "restored Aranea's own icon theme as the previous value" >&2
  exit 1
fi

# Ownership backups may live outside the state root; both scopes keep the
# originals of files the user changed.
source "$repo_root/scripts/lib/ownership.sh"
for ownership_layout in separate nested; do
  for removal_scope in integration complete; do
    export ARANEA_STATE_ROOT="$ARANEA_TEST_SANDBOX/$ownership_layout $removal_scope state"
    if [[ "$ownership_layout" == nested ]]; then
      export ARANEA_OWNERSHIP_ROOT="$ARANEA_STATE_ROOT/ownership state"
    else
      export ARANEA_OWNERSHIP_ROOT="$ARANEA_TEST_SANDBOX/$removal_scope ownership state"
    fi
    custom_command="$HOME/.local/bin/independent-command"
    mkdir -p "$(dirname "$custom_command")"
    printf 'customised command\n' >"$custom_command"
    record_managed_file "$custom_command"
    mkdir -p "$(dirname "$(backup_path "$custom_command")")"
    printf 'original command\n' >"$(backup_path "$custom_command")"
    "$repo_root/scripts/uninstall.sh" --yes --scope "$removal_scope" >/dev/null
    [[ "$(cat "$custom_command")" == 'customised command' ]]
    [[ "$(cat "$(backup_path "$custom_command")")" == 'original command' ]]
    grep -Fqx "$custom_command" "$(ownership_record)"
    [[ -f "$ARANEA_STATE_ROOT/lifecycle.lock" ]]
  done
done

echo "uninstall contract passed"

# A symlinked ownership root must never enumerate and delete its target's data.
# Refusal also preserves any canonical lock route through that link.
for removal_scope in integration complete; do
  base="$ARANEA_TEST_SANDBOX/symlink-$removal_scope"
  export ARANEA_STATE_ROOT="$base/state" ARANEA_OWNERSHIP_ROOT="$base/ownership"
  mkdir -p "$base/target/backups"
  printf 'unrelated user data\n' >"$base/target/keep.txt"
  printf 'customized original\n' >"$base/target/backups/original"
  ln -s "$base/target" "$ARANEA_OWNERSHIP_ROOT"
  status=0
  "$repo_root/scripts/uninstall.sh" --yes --json --scope "$removal_scope" >"$TMPDIR/symlink-events" || status=$?
  [[ $(cat "$base/target/keep.txt" 2>/dev/null || true) == 'unrelated user data' ]] || {
    echo "FAIL $removal_scope cleanup traversed symlink ownership root"
    exit 1
  }
  [[ "$status" == 1 && -L "$ARANEA_OWNERSHIP_ROOT" ]]
  [[ $(cat "$base/target/backups/original") == 'customized original' ]]
  jq -es 'last.event=="completed" and last.status=="failed" and last.code=="ownership_state_symlink" and all(.[]; .event!="completed" or .status!="ok")' "$TMPDIR/symlink-events" >/dev/null
  # Trailing slashes cannot turn the symlink into an accepted directory root.
  status=0
  ARANEA_OWNERSHIP_ROOT="$ARANEA_OWNERSHIP_ROOT///" "$repo_root/scripts/uninstall.sh" --yes --json --scope "$removal_scope" >"$TMPDIR/symlink-events" || status=$?
  [[ "$status" == 1 && $(cat "$base/target/keep.txt") == 'unrelated user data' ]]
  jq -es 'last.status=="failed" and last.code=="ownership_state_symlink"' "$TMPDIR/symlink-events" >/dev/null
  # Ordinary symlink entries are unlinked, never recursively followed.
  rm "$ARANEA_OWNERSHIP_ROOT"
  mkdir -p "$ARANEA_OWNERSHIP_ROOT"
  ln -s "$base/target" "$ARANEA_OWNERSHIP_ROOT/unrelated-link"
  "$repo_root/scripts/uninstall.sh" --yes --json --scope "$removal_scope" >"$TMPDIR/symlink-events"
  [[ $(cat "$base/target/keep.txt") == 'unrelated user data' && ! -L "$ARANEA_OWNERSHIP_ROOT/unrelated-link" ]]
  jq -es 'last.event=="completed" and last.status=="ok"' "$TMPDIR/symlink-events" >/dev/null
  # An entry that routes the state root stays, and removal refuses to follow it.
  mkdir -p "$ARANEA_OWNERSHIP_ROOT" "$base/routed-state"
  printf 'keep\n' >"$base/routed-state/projects.json"
  ln -s "$base/routed-state" "$ARANEA_OWNERSHIP_ROOT/state-route"
  export ARANEA_STATE_ROOT="$ARANEA_OWNERSHIP_ROOT/state-route"
  status=0
  "$repo_root/scripts/uninstall.sh" --yes --json --scope "$removal_scope" >"$TMPDIR/symlink-events" || status=$?
  [[ "$status" == 1 && -L "$ARANEA_STATE_ROOT" && "$(cat "$base/routed-state/projects.json")" == keep ]]
  jq -es 'last.status=="failed" and last.code=="lifecycle_busy"' "$TMPDIR/symlink-events" >/dev/null
  echo "PASS $removal_scope refuses symlink ownership root and unlinks only symlink entries"
done
