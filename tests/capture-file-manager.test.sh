#!/usr/bin/env bash
# Contract for the file-manager screenshot: the real capture path opens
# Omarchy's file manager (Folio) in a stand-in home holding sample folders and
# the Aranea wallpapers, never the user's own home, config or /tmp; it keeps
# the Omarchy theme, leaves the user's Folio settings alone and removes the
# stand-in home afterwards.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

capture="$repo_root/scripts/capture-screenshots"
bin="$ARANEA_TEST_SANDBOX/folio-bin"
out="$ARANEA_TEST_SANDBOX/shots"
seen="$ARANEA_TEST_SANDBOX/folio-seen"
mkdir -p "$bin" "$out" "$XDG_CONFIG_HOME/folio" "$XDG_CONFIG_HOME/omarchy"
printf 'view=columns\n' >"$XDG_CONFIG_HOME/folio/folio.conf"

# Prints a failure and stops the contract.
fail() {
  printf 'capture-file-manager: %s\n' "$*" >&2
  exit 1
}

# hyprctl on an empty workspace 2; everything else succeeds silently.
cat >"$bin/hyprctl" <<'SH'
#!/usr/bin/env bash
case "$1 ${2:-}" in
  "activeworkspace -j" | "activeworkspace "*) printf '{"id":2}\n' ;;
  "clients -j") printf '[]\n' ;;
  "layers -j") printf '{}\n' ;;
esac
exit 0
SH
# folio records what it was opened on and the home it saw, then exits.
cat >"$bin/folio" <<'SH'
#!/usr/bin/env bash
{
  printf 'args=%s\n' "$*"
  printf 'home=%s\n' "$HOME"
  printf 'config=%s\n' "$XDG_CONFIG_HOME"
  printf 'data=%s\n' "$XDG_DATA_HOME"
  printf 'state=%s\n' "$XDG_STATE_HOME"
  printf 'pictures=%s\n' "$(ls "$HOME/Pictures" | tr '\n' ' ')"
  printf 'folders=%s\n' "$(find "$HOME" -mindepth 1 -maxdepth 1 -type d ! -name '.*' -printf '%f\n' | sort | tr '\n' ' ')"
  [[ -e "$XDG_CONFIG_HOME/omarchy" ]] && printf 'theme=yes\n'
} >"$ARANEA_TEST_SANDBOX/folio-seen"
printf 'changed\n' >"$XDG_CONFIG_HOME/folio/folio.conf" 2>/dev/null || true
exit 0
SH
# shellcheck disable=SC2016 # the stand-in script expands at run time
printf '#!/usr/bin/env bash\nprintf frame >"${@: -1}"\n' >"$bin/grim"
printf '#!/usr/bin/env bash\nexit 0\n' >"$bin/omarchy-shell"
chmod +x "$bin"/*
export PATH="$bin:$PATH"
export ARANEA_SCREENSHOT_DELAY=0

ARANEA_CAPTURE_WORKSPACE=2 "$capture" --surface file-manager --output "$out" >/dev/null 2>&1 || fail "the file-manager capture failed"
[[ -s "$out/file-manager.png" ]] || fail "no frame was written"
[[ -f "$seen" ]] || fail "Folio was not started"

# Prints what the stand-in Folio recorded for the key $1.
value() { sed -n "s/^$1=//p" "$seen"; }
standin="$(value home)"
[[ -n "$standin" && "$standin" != "$HOME" ]] || fail "Folio saw the user's own home"
[[ "$(value config)" == "$standin"/* ]] || fail "Folio saw the user's own config"
[[ "$(value data)" == "$standin"/* ]] || fail "Folio saw the user's own data"
[[ "$(value state)" == "$standin"/* ]] || fail "Folio saw the user's own state"
[[ "$(value args)" == "$standin/Pictures" ]] || fail "Folio was not opened on the stand-in Pictures folder"
[[ "$(value folders)" == "Documents Downloads Music Pictures Projects Videos " ]] || fail "unexpected stand-in folders: $(value folders)"
[[ "$(value pictures)" == *silken-vault.png* ]] || fail "the stand-in Pictures folder lacks the Aranea wallpaper"
[[ "$(value theme)" == yes ]] || fail "Folio lost the Omarchy theme"
[[ ! -e "$standin" ]] || fail "the stand-in home was left behind"
[[ "$(cat "$XDG_CONFIG_HOME/folio/folio.conf")" == 'view=columns' ]] || fail "the user's Folio settings changed"

echo "capture file-manager contract passed"
