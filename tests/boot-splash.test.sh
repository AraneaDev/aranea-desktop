#!/usr/bin/env bash
# Contract for the boot splash: Omarchy's omarchy-splash takes its colours from
# the active theme, post-update writes Aranea's back after an Omarchy update,
# and scripts/aranea-boot-splash shows or reapplies them. Omarchy's commands
# are fakes that log their calls; the splash colours file is a sandbox path.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

fake="$ARANEA_TEST_SANDBOX/fake-bin"
calls="$ARANEA_TEST_SANDBOX/calls.log"
legacy_state="$XDG_STATE_HOME/aranea/boot-splash"
export OMARCHY_SPLASH_COLORS_PATH="$ARANEA_TEST_SANDBOX/login/colors"
mkdir -p "$XDG_STATE_HOME/aranea" "$fake" "$HOME/.config/omarchy/themes/aranea" "${OMARCHY_SPLASH_COLORS_PATH%/*}"
cat >"$fake/omarchy" <<'STUB'
#!/usr/bin/env bash
printf 'omarchy %s\n' "$*" >>"$ARANEA_TEST_SANDBOX/calls.log"
case "$*" in
  "theme current") cat "$ARANEA_TEST_SANDBOX/theme" ;;
esac
exit 0
STUB
cat >"$fake/omarchy-theme-set-splash" <<'STUB'
#!/usr/bin/env bash
printf 'set-splash\n' >>"$ARANEA_TEST_SANDBOX/calls.log"
[[ ! -e "$ARANEA_TEST_SANDBOX/set-fails" ]]
STUB
chmod +x "$fake"/*
export PATH="$fake:$PATH"

# Sets the theme the fake Omarchy reports and clears the call log.
theme_is() {
  printf '%s\n' "$1" >"$ARANEA_TEST_SANDBOX/theme"
  : >"$calls"
}
# True when the fake omarchy-theme-set-splash was called.
splash_written() { grep -Fxq 'set-splash' "$calls"; }
# Fails the test when the splash was written; $1 names the case.
splash_untouched() {
  if splash_written; then
    echo "splash written: $1" >&2
    exit 1
  fi
}

# No Plymouth left in the scripts that ship.
for file in scripts/aranea-boot-splash hooks/post-boot hooks/post-update; do
  if grep -qE 'omarchy[- ]plymouth' "$repo_root/$file"; then
    echo "$file still drives Plymouth" >&2
    exit 1
  fi
done

# post-update writes the colours when Aranea is active, and drops the old
# Plymouth record.
theme_is Aranea
printf on >"$legacy_state"
"$repo_root/hooks/post-update"
splash_written
[[ ! -e "$legacy_state" ]]

# Another theme owns the splash: post-update leaves it alone.
theme_is 'Tokyo Night'
"$repo_root/hooks/post-update"
splash_untouched 'post-update under another theme'

# Aranea not installed: nothing to do.
theme_is Aranea
rmdir "$HOME/.config/omarchy/themes/aranea"
"$repo_root/hooks/post-update"
splash_untouched 'post-update without Aranea installed'
mkdir "$HOME/.config/omarchy/themes/aranea"

# A failing write warns but never fails the update.
touch "$ARANEA_TEST_SANDBOX/set-fails"
theme_is Aranea
status=0
out="$("$repo_root/hooks/post-update" 2>&1)" || status=$?
[[ $status == 0 ]]
grep -Fiq 'warning' <<<"$out"
rm -f "$ARANEA_TEST_SANDBOX/set-fails"

# aranea-boot-splash status compares the written colours with colors.toml.
out="$("$repo_root/scripts/aranea-boot-splash" status)"
grep -Fq 'not written' <<<"$out"
grep -Fxq 'aranea colours: no' <<<"$out"
background="$(sed -nE 's/^background *= *"(#[0-9A-Fa-f]{6})".*/\1/p' "$repo_root/colors.toml")"
foreground="$(sed -nE 's/^foreground *= *"(#[0-9A-Fa-f]{6})".*/\1/p' "$repo_root/colors.toml")"
accent="$(sed -nE 's/^accent *= *"(#[0-9A-Fa-f]{6})".*/\1/p' "$repo_root/colors.toml")"
red="$(sed -nE 's/^red *= *"(#[0-9A-Fa-f]{6})".*/\1/p' "$repo_root/colors.toml")"
printf 'background=%s\nforeground=%s\naccent=%s\nerror=%s' \
  "${background,,}" "${foreground,,}" "${accent,,}" "${red,,}" >"$OMARCHY_SPLASH_COLORS_PATH"
out="$("$repo_root/scripts/aranea-boot-splash" status)"
grep -Fxq 'aranea colours: yes' <<<"$out"
printf 'background=#1a1b26\nforeground=#c0caf5\naccent=#a8cd76\nerror=#f7768e' >"$OMARCHY_SPLASH_COLORS_PATH"
out="$("$repo_root/scripts/aranea-boot-splash" status)"
grep -Fxq 'aranea colours: no' <<<"$out"

# apply writes them only while Aranea is the active theme.
theme_is Aranea
"$repo_root/scripts/aranea-boot-splash" apply
splash_written
theme_is 'Tokyo Night'
if "$repo_root/scripts/aranea-boot-splash" apply 2>/dev/null; then
  echo 'apply ran under another theme' >&2
  exit 1
fi
splash_untouched 'apply under another theme'
if "$repo_root/scripts/aranea-boot-splash" on >/dev/null 2>&1; then
  echo 'the old on switch is still accepted' >&2
  exit 1
fi

# The installer and uninstaller handle the hook.
# shellcheck disable=SC2016
grep -Fq 'run omarchy hook install post-update "$repo_root/hooks/post-update"' "$repo_root/scripts/install.sh"
hooks="$HOME/.config/omarchy/hooks"
mkdir -p "$hooks/post-update.d"
cp "$repo_root/hooks/post-update" "$hooks/post-update.d/post-update"
PATH="${PATH#"$fake:"}" "$repo_root/scripts/uninstall.sh" --yes >/dev/null
[[ ! -e "$hooks/post-update.d/post-update" ]]

echo "boot splash contract passed"
