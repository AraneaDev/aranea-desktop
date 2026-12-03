#!/usr/bin/env bash
# Contract for scripts/install.sh --dry-run: reports every planned step and
# profile, rejects a missing --source, and (for a real run) always installs
# and activates the theme as "aranea" regardless of the source clone's name,
# leaving no stale or duplicate theme directory behind.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
output="$(mktemp)"

PATH="$repo_root/tests/fake-bin:$PATH" \
  OMARCHY_INSTALLER_TEST=1 \
  "$repo_root/scripts/install.sh" --dry-run --yes >"$output"

grep -Fq "would install theme hooks" "$output"
grep -Fq "would set theme to aranea" "$output"
grep -Fq "would install cursor integration" "$output"
grep -Fq "would install icons integration" "$output"
grep -Fq "would install terminal integration" "$output"
grep -Fq "would install session integration" "$output"
grep -Fq "would persist profile: full" "$output"

grep -Fq "would install theme from: $repo_root" <(PATH="$repo_root/tests/fake-bin:$PATH" OMARCHY_INSTALLER_TEST=1 "$repo_root/scripts/install.sh" --dry-run --yes --source "$repo_root")
if PATH="$repo_root/tests/fake-bin:$PATH" OMARCHY_INSTALLER_TEST=1 "$repo_root/scripts/install.sh" --dry-run --yes --source "$repo_root/tests/missing-local-source" >/dev/null 2>&1; then
  echo "installer accepted a missing local source" >&2
  exit 1
fi

minimal_output="$(mktemp)"
PATH="$repo_root/tests/fake-bin:$PATH" \
  OMARCHY_INSTALLER_TEST=1 \
  "$repo_root/scripts/install.sh" --dry-run --yes --profile no_apps >"$minimal_output"

if grep -Fq "would install session integration" "$minimal_output"; then
  echo 'no_apps unexpectedly installs session integration' >&2
  exit 1
fi
grep -Fq "profile: no_apps" "$minimal_output"
grep -Fq "would install theme hooks" "$minimal_output"
grep -Fq "would persist profile: no_apps" "$minimal_output"

grep -Fq 'profile_file=' "$repo_root/hooks/theme-set"
grep -Fq 'profile_file=' "$repo_root/hooks/post-boot"

json_output="$(PATH="$repo_root/tests/fake-bin:$PATH" \
  OMARCHY_INSTALLER_TEST=1 \
  "$repo_root/scripts/install.sh" --json --dry-run --yes --profile full)"
jq -se 'any(.[]; .step == "install-session" or .data.step == "install-session" or .message == "would install session integration")' <<<"$json_output" >/dev/null
first_event=1
last_event=''
while IFS= read -r event; do
  [[ -n "$event" ]] || continue
  jq -e '.schema == 1 and .operation == "install" and .timestamp and .event' <<<"$event" >/dev/null
  if ((first_event)); then
    jq -e '.event == "started" and .data.profile == "full" and .data.dry_run == true' <<<"$event" >/dev/null
    first_event=0
  fi
  last_event="$event"
done <<<"$json_output"
jq -e '.event == "completed" and .status == "ok"' <<<"$last_event" >/dev/null

missing_json_status=0
PATH="$repo_root/tests/fake-bin:$PATH" OMARCHY_INSTALLER_TEST=1 \
  "$repo_root/scripts/install.sh" --json --dry-run --yes \
  --source "$repo_root/tests/missing-local-source" >/dev/null 2>&1 || missing_json_status=$?
[[ "$missing_json_status" == 1 ]] || {
  echo "missing local source did not return JSON operation failure" >&2
  exit 1
}

# --- the theme is always installed as `aranea`, whatever the source is called
# (the default URL ends in aranea-desktop.git, which Omarchy names
# "aranea-desktop"; `omarchy theme set aranea` must not activate a stale copy).
name_root="$(mktemp -d)"
mkdir -p "$name_root/bin" "$name_root/home/.config/omarchy/themes/aranea"
printf 'stale\n' >"$name_root/home/.config/omarchy/themes/aranea/VERSION"
cat >"$name_root/bin/omarchy" <<'EOF'
#!/usr/bin/env bash
# Mimics omarchy-theme-install's naming: basename, no .git, no omarchy-/-theme.
if [[ "$1 $2" == "theme install" ]]; then
  name="$(basename -- "$3" .git | sed -E 's/^omarchy-//; s/-theme$//' | tr '[:upper:]' '[:lower:]')"
  rm -rf "$HOME/.config/omarchy/themes/$name"
  mkdir -p "$HOME/.config/omarchy/themes/$name"
  printf 'fresh\n' > "$HOME/.config/omarchy/themes/$name/VERSION"
  cp -a "$TEST_THEME_SOURCE/plugins" "$HOME/.config/omarchy/themes/$name/plugins"
  cp -a "$TEST_THEME_SOURCE/scripts" "$HOME/.config/omarchy/themes/$name/scripts"
  cp -a "$TEST_THEME_SOURCE/integrations" "$TEST_THEME_SOURCE/branding" \
    "$TEST_THEME_SOURCE/theme-manifest.toml" "$HOME/.config/omarchy/themes/$name/"
fi
printf '%s\n' "$*" >> "$HOME/omarchy-calls"
exit 0
EOF
chmod +x "$name_root/bin/omarchy"

HOME="$name_root/home" XDG_STATE_HOME="$name_root/home/.local/state" TEST_THEME_SOURCE="$repo_root" \
  PATH="$name_root/bin:$repo_root/tests/fake-bin:$PATH" OMARCHY_INSTALLER_TEST=1 \
  "$repo_root/scripts/install.sh" --yes --profile minimal \
  --source "https://example.invalid/AraneaDev/aranea-desktop.git" >/dev/null

themes="$name_root/home/.config/omarchy/themes"
[[ "$(cat "$themes/aranea/VERSION")" == fresh ]] || {
  echo "installer activated a stale aranea copy" >&2
  exit 1
}
[[ ! -e "$themes/aranea-desktop" ]] || {
  echo "installer left the aranea-desktop clone behind" >&2
  exit 1
}
grep -Fxq 'theme set aranea' "$name_root/home/omarchy-calls"

# A user's own ~/.local/bin/aranea is theirs: installs neither link nor touch it.
export TEST_THEME_SOURCE="$repo_root"
export XDG_BIN_HOME="$HOME/bin with spaces"
install_events="$TMPDIR/install-events"
for install_profile in minimal no_apps full; do
  PATH="$name_root/bin:$PATH" "$repo_root/scripts/install.sh" --json --yes --profile "$install_profile" \
    --source https://example.invalid/AraneaDev/aranea-desktop.git >"$install_events"
  # Integration helpers print their own lines between the JSON events.
  grep '^{' "$install_events" | jq -es 'last.event == "completed" and last.status == "ok"' >/dev/null
  if grep -Fq install-command "$install_events"; then
    echo "$install_profile install still reports a command step" >&2
    exit 1
  fi
  [[ ! -e "$XDG_BIN_HOME/aranea" && ! -L "$XDG_BIN_HOME/aranea" ]] || {
    echo "$install_profile install created an aranea command" >&2
    exit 1
  }
done
[[ "$(readlink "$XDG_BIN_HOME/omarchy-launch-screensaver")" == "$HOME/.config/omarchy/themes/aranea/integrations/session/bin/omarchy-launch-screensaver" ]]
[[ "$(readlink "$XDG_BIN_HOME/omarchy-system-wake")" == "$HOME/.config/omarchy/themes/aranea/integrations/session/bin/omarchy-system-wake" ]]
[[ ! -e "$HOME/.claude/settings.json" && ! -e "$HOME/.codex/hooks.json" ]]
[[ "$(stat -c %a "$XDG_STATE_HOME/aranea/lifecycle.lock")" == 600 ]]

# A held lifecycle lock refuses the install before anything changes.
printf 'kept\n' >"$XDG_STATE_HOME/aranea/profile"
calls_before="$(wc -l <"$HOME/omarchy-calls")"
exec {held_fd}<>"$XDG_STATE_HOME/aranea/lifecycle.lock"
flock -x "$held_fd"
status=0
PATH="$name_root/bin:$PATH" "$repo_root/scripts/install.sh" --json --yes --profile minimal \
  --source https://example.invalid/AraneaDev/aranea-desktop.git >"$install_events" || status=$?
exec {held_fd}>&-
[[ "$status" == 1 ]] || {
  echo 'installer ran while another lifecycle operation held the lock' >&2
  exit 1
}
jq -es 'any(.[]; .event == "completed" and .status == "failed" and .code == "lifecycle_busy")' "$install_events" >/dev/null
[[ "$(cat "$XDG_STATE_HOME/aranea/profile")" == kept ]]
# The failure path may read the current theme, but nothing is installed or set.
if tail -n +"$((calls_before + 1))" "$HOME/omarchy-calls" | grep -Eq '^(theme (install|set)|hook install)'; then
  echo 'refused install still changed Omarchy' >&2
  exit 1
fi

echo "installer dry-run contract passed"
