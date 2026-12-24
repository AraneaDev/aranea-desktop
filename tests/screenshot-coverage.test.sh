#!/usr/bin/env bash
# Contract for scripts/capture-screenshots and the screenshots it produces:
# every declared surface has a still referenced from the linked gallery, the hero
# showcase GIF has the right frame count and each frame matches its still,
# the capture never disables the notifications plugin or types real text,
# the real inbox/clipboard/picker state is always restored (trap ordering
# and swap-flag guards checked in the script and its library), and the polkit shot
# is a harmless cancelled request.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
capture_script="$repo_root/scripts/capture-screenshots"
notification_library="$repo_root/scripts/lib/capture-notifications.sh"
capture_sources=("$capture_script" "$notification_library")
readme="$repo_root/README.md"
gallery="$repo_root/docs/desktop/gallery.md"

# The concise README links to the complete gallery on the documentation site;
# every surface remains discoverable there.
grep -Fq '(https://aranea-desktop.aranea.dev/desktop/gallery)' "$readme"
grep -Fq '(desktop/gallery.md)' "$repo_root/docs/README.md"
test -f "$gallery"

# Inspect the canonical helpers used by the entry script; trap ownership and
# capture orchestration stay in the entry script.
test -f "$notification_library"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fxq 'source "$repo_root/scripts/lib/capture-notifications.sh"' "$capture_script"

mapfile -t surfaces < <(
  sed -n 's/^all_surfaces=(\(.*\))$/\1/p' "$capture_script" | tr ' ' '\n'
)
expected_surfaces=(
  menu menu-submenu settings settings-scaling settings-schedule settings-screensavers menu-search menu-input desktop health lock gtk
  btop file-manager neovim notifications notifications-empty clipboard polkit
  network vpn audio bluetooth agents power monitor
  tray tray-manage clock worldclock weather image-picker apps favorites recent
  dawn osd workspaces updates
  screensaver-silk-journey screensaver-neon-weaver screensaver-spiderfall screensaver-kanji-drift screensaver-silken-flow screensaver-neon-depths screensaver-orbital-loom screensaver-blackglass-foundry screensaver-crystal-bloom
)
expected_hero_frames=(
  desktop menu menu-submenu settings settings-scaling settings-schedule settings-screensavers menu-search menu-input apps favorites recent
  notifications notifications-empty health updates workspaces clipboard
  image-picker network vpn audio bluetooth agents power monitor tray tray-manage clock worldclock weather lock osd
)
[[ "${surfaces[*]}" == "${expected_surfaces[*]}" ]]
[[ "${#surfaces[@]}" == 48 && "${#expected_hero_frames[@]}" == 33 ]]

for surface in "${surfaces[@]}"; do
  test -f "$repo_root/screenshots/$surface.webp"
  # A decoded still can still be a near-uniform shell startup frame.
  deviation="$(convert "$repo_root/screenshots/$surface.webp" -resize '160x90!' -format '%[fx:standard_deviation]' info: 2>/dev/null)"
  if ! awk -v deviation="$deviation" 'BEGIN { exit !(deviation > 0.02) }'; then
    echo "blank release capture: $surface" >&2
    exit 1
  fi
  if [[ "$surface" == dawn ]]; then
    grep -Eq 'screenshots/dawn\.webp|backgrounds/variants/dawn\.jpg' "$gallery"
  else
    grep -Fq "../../screenshots/$surface.webp" "$gallery"
  fi
done

[[ "$(identify -format '%wx%h' "$repo_root/screenshots/settings.webp")" == "$(identify -format '%wx%h' "$repo_root/screenshots/desktop.webp")" ]]
test -f "$repo_root/screenshots/settings-scaling.webp"
grep -Fq '../../screenshots/settings-scaling.webp' "$gallery"
[[ "$(identify -format '%wx%h' "$repo_root/screenshots/settings-scaling.webp")" == "$(identify -format '%wx%h' "$repo_root/screenshots/desktop.webp")" ]]

test -f "$repo_root/screenshots/dawn.webp"
test -f "$repo_root/screenshots/osd.webp"
grep -Fq 'ARANEA_OSD_CAPTURE_COMMAND' "$capture_script"

test ! -e "$repo_root/screenshots/idle.png"
test -f "$repo_root/screenshots/hero-showcase.gif"
grep -Fq 'screenshots/hero-showcase.gif' "$readme"
grep -Fq 'build_hero_showcase' "$capture_script"
grep -Fq 'trap cleanup_health_probe EXIT' "$capture_script"
# The bell belongs in every capture: never disable the notifications plugin
# (the host rewrites a disabled clone's bar entry). The real inbox is parked
# for the batch instead, so badges show capture data only.
if grep -Eq 'plugin (disable|enable) araneadev.notifications' "${capture_sources[@]}"; then
  echo "capture must not toggle the notifications plugin" >&2
  exit 1
fi
grep -Fq 'batch_inbox_backup' "$capture_script"
# The health probe is cleared before the next surface is captured.
grep -Fq 'omarchy-shell health refresh' "$capture_script"
# I3: picker fixtures are swapped only while the shell is stopped, the backup
# lives in the state dir (not /tmp), a password-manager hint is never the
# saved clipboard type, and an empty clipboard is left empty.
grep -Fq 'stop_omarchy_shell' "$capture_script"
grep -Fq 'capture-backup' "$capture_script"
grep -Fq 'x-kde-passwordManagerHint' "$capture_script"
grep -Fq 'wl-copy --clear' "$capture_script"
# The health shot waits for enough CPU history to draw a real sparkline.
grep -Fq '.samples' "$capture_script"
grep -Fq 'omarchy-shell health status' "$capture_script"

# Capture windows are closed by address, never as "the active window": focus
# may have moved to the user's own window (closing it once killed a session).
if grep -Fq 'hl.dsp.window.close()' "${capture_sources[@]}"; then
  echo "capture must never close the active window" >&2
  exit 1
fi
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'close_new_windows "$windows_before"' "$capture_script"

# The polkit shot is a harmless pkexec request that is always cancelled with
# Escape: nothing is ever typed into the password field.
grep -Fq 'pkexec /usr/bin/true' "$capture_script"
grep -Fq 'wtype -k Escape' "$capture_script"
grep -Fq 'omarchy-polkit' "$capture_script"
# Only single named keys (Tab, Escape) are ever sent; no text.
if grep -hE '^\s*wtype |[;&|(] *wtype ' "${capture_sources[@]}" | grep -Ev 'wtype -k (Tab|Escape)( |$)'; then
  echo "capture must never type text" >&2
  exit 1
fi

# Final review I2: no keys are sent unless the prompt is on screen, and a
# pkexec left running is killed.
grep -Fq 'polkit prompt never appeared' "$capture_script"
grep -Fq "kill \"\$pkexec_pid\"" "$capture_script"
# The real inbox / picker data is protected by a restore trap set before it
# is moved aside, and parked under the state dir, not /tmp (spec D).
line_of() { grep -nF -- "$1" "$capture_script" | head -n 1 | cut -d: -f1; }
# shellcheck disable=SC2016 # literals, not expansions
(($(line_of "trap 'restore_inbox || exit 1' EXIT") < $(line_of 'park_notification_inbox "$inbox_backup"')))
(($(line_of "trap 'finish_picker || exit 1' EXIT") < $(line_of "mv \"\$picker_file\" \"\$picker_backup/saved\"")))
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'inbox_backup="$(mktemp -d "$(aranea_state_root)/capture-backup.XXXXXX")"' "$capture_script"
# Menu frame publication and command failures are exercised behaviorally in
# menu-capture-cleanup and capture-batch, rather than banning a variable name.
# ...and the cleanup only undoes what was done: it never deletes an unmoved
# history file or clears an untouched clipboard.
(($(line_of 'picker_swapped=1') > $(line_of "mv \"\$picker_file\" \"\$picker_backup/saved\"")))
grep -Fq 'if ((picker_swapped)); then' "$capture_script"
grep -Fq 'if ((clipboard_swapped)); then' "$capture_script"
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'park_notification_inbox "$inbox_backup" inbox_swapped' "$capture_script"
grep -Fq 'if ((! inbox_swapped)); then' "$capture_script"
# Parking and restoring the inbox happen only while every shell instance is
# stopped (a queued job of a running shell once deleted a restored inbox, and
# a restart sweeps images whose entry is parked), so images are parked too,
# the shell is never asked to clear the inbox, parked files are copied (not
# moved) back, and the backup is kept unless every file is verified back.
park_body="$(sed -n '/^park_notification_inbox() {$/,/^}$/p' "$notification_library")"
restore_body="$(sed -n '/^restore_parked_inbox() {$/,/^}$/p' "$notification_library")"
grep -Fq 'stop_omarchy_shell' <<<"$park_body"
grep -Fq 'stop_omarchy_shell' <<<"$restore_body"
grep -Fq 'images' <<<"$park_body"
# The swapped flag is set by the park the moment the move is done (no window
# in which a parked inbox is not restored), never by the caller afterwards.
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'printf -v "$flag" 1' <<<"$park_body"
if grep -Eq '^ *(batch|inbox)_swapped=1' "${capture_sources[@]}"; then
  echo "the inbox swapped flags are set inside park_notification_inbox" >&2
  exit 1
fi
# A stop counts only when quickshell list confirms it (fails closed).
stop_body="$(sed -n '/^stop_omarchy_shell() {$/,/^}$/p' "$capture_script")"
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'listed="$(quickshell list -p "$config" --any-display 2>&1)" || return 1' <<<"$stop_body"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq '[[ -f "$config/shell.qml" ]] || return 1' <<<"$stop_body"
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'park_notification_inbox "$batch_inbox_backup" batch_swapped' "$capture_script"
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'restore_parked_inbox "$batch_inbox_backup"' "$capture_script"
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'restore_parked_inbox "$inbox_backup"' "$capture_script"
grep -Fq 'your notifications are kept in' "$notification_library"
# The verified backup is handed off by rename before it is deleted, so a
# rerun after an interrupted delete finds no backup and touches nothing.
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'if ! mv -- "$backup" "$backup.restored"; then' <<<"$restore_body"
if grep -Fq 'notifications clear' "${capture_sources[@]}"; then
  echo "park and restore must never ask the shell to clear the inbox" >&2
  exit 1
fi
if grep -Eq 'quickshell kill .*\|\| true' "${capture_sources[@]}"; then
  echo "a failed shell stop must never be ignored" >&2
  exit 1
fi
# shellcheck disable=SC2016 # a literal, not an expansion
if grep -E '(^|[^a-z])mv ' <<<"$restore_body" | grep -vF 'mv -- "$backup" "$backup.restored"'; then
  echo "parked notifications must be copied back and verified, never moved" >&2
  exit 1
fi
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'cp -p -- "$file"' <<<"$restore_body"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'cmp -s -- "$file"' <<<"$restore_body"
# The --all batch also sets its restore trap before parking the inbox, and
# keeps it while the explicit finish runs (cleared only afterwards).
# shellcheck disable=SC2016 # literals, not expansions
(($(line_of "trap 'finish_batch || exit 1' EXIT") < $(line_of 'park_notification_inbox "$batch_inbox_backup"')))
# Each finisher's explicit call runs with its EXIT trap still set; the trap
# is cleared on the very next line.
next_line_of() { grep -A1 -Fx -- "$1" "$capture_script" | sed -n 2p; }
[[ "$(next_line_of '  finish_batch || batch_restore_status=1')" == '  trap - EXIT' ]]
[[ "$(next_line_of '    restore_inbox || exit 1')" == '    trap - EXIT' ]]
[[ "$(next_line_of '    finish_picker || exit 1')" == '    trap - EXIT' ]]
grep -Fq 'if ((batch_finished)); then' "$capture_script"
# A clipboard that cannot be saved is never replaced.
grep -Fq 'could not save the clipboard' "$capture_script"
hero_frames="$(identify "$repo_root/screenshots/hero-showcase.gif" | wc -l)"
[[ "$hero_frames" -eq "${#expected_hero_frames[@]}" ]]

hero_tmp="$(mktemp -d)"
# Use the classic convert/compare binaries rather than the unified `magick`
# wrapper: CI's apt-get imagemagick package is ImageMagick 6, which has no
# `magick` command at all, while `convert`/`compare` work on both IM6 and
# IM7 (as a deprecated but functional compatibility shim).
convert "$repo_root/screenshots/hero-showcase.gif" -coalesce -resize '160x90!' \
  "$hero_tmp/frame-%02d.png" 2>/dev/null
for index in "${!expected_hero_frames[@]}"; do
  convert "$repo_root/screenshots/${expected_hero_frames[$index]}.webp" \
    -resize '160x90!' "$hero_tmp/expected.png" 2>/dev/null
  metric="$(
    compare -metric RMSE \
      "$hero_tmp/frame-$(printf '%02d' "$index").png" \
      "$hero_tmp/expected.png" null: 2>&1 || true
  )"
  # IM7's compare shim prints its own deprecation notice on the same stream
  # as the RMSE result; drop it before parsing the "N (n.nnn)" metric line.
  metric="$(grep -v '^WARNING:' <<<"$metric" || true)"
  normalized_metric="${metric##*(}"
  normalized_metric="${normalized_metric%)}"
  awk -v metric="$normalized_metric" 'BEGIN { exit !(metric < 0.03) }'
done

# --- 4d: --all captures every surface, lists failures and exits 1 on any
# (behaviour: tests/capture-batch.test.sh)
capture="$repo_root/scripts/capture-screenshots"

# --- 4e: the weather capture shows a demo city and always restores the user's
# location; there is no wifiqr capture; --hero rebuilds the GIF from stills
grep -Fq 'trap restore_weather EXIT' "$capture"
grep -Fq 'ARANEA_CAPTURE_WEATHER_CITY:-Amsterdam' "$capture"
if grep -Eq '^  wifiqr\)' "$capture"; then
  echo "wifiqr must never be captured" >&2
  exit 1
fi
hero_dir="$(mktemp -d)"
hero_bin="$hero_dir/bin"
mkdir -p "$hero_bin"
cat >"$hero_bin/magick" <<'SH'
#!/usr/bin/env bash
touch "${@: -1}"
SH
chmod +x "$hero_bin/magick"
while read -r frame; do
  : >"$hero_dir/$frame.webp"
done < <(sed -n 's/^  local frames=(\(.*\))$/\1/p' "$capture" | tr ' ' '\n')
PATH="$hero_bin:$PATH" "$capture" --hero --output "$hero_dir" >/dev/null
test -f "$hero_dir/hero-showcase.gif"
rm -rf "$hero_dir"

echo "screenshot coverage contract passed (${#surfaces[@]} surfaces)"

# Invalid capture input must be rejected before any live owner/compositor call.
rc=0
"$capture_script" --surface not-a-fixture --output "$ARANEA_TEST_SANDBOX/refused" >/dev/null 2>&1 || rc=$?
[[ "$rc" == 1 && ! -e "$ARANEA_TEST_SANDBOX/refused/not-a-fixture.png" ]]
[[ ! -s "$ARANEA_TEST_SANDBOX/guard.log" ]]

# The Health capture only grabs a frame once the summon answered "ok": the
# summon IPC exits 0 with "unknown" when the dropdown did not open.
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'health_page="$(omarchy-shell shell summon araneadev.health 2>&1)"' "$capture_script"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq '[[ "$health_page" == ok ]]' "$capture_script"

# btop shows no process list or network box: they would show the machine's
# real processes, paths and address. The capture runs it on a stand-in config
# with only the CPU and memory boxes.
grep -Fq 'shown_boxes = "cpu mem"' "$capture_script"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'btop_args=(--config "$btop_config")' "$capture_script"
# The stand-in also clears settings that can print the host or user (clock
# format, custom CPU name), survives a btop.conf with nothing else in it, and
# it lives in one fixed runtime file, removed after the capture.
grep -Fq 'clock_format = "%X"' "$capture_script"
grep -Fq 'custom_cpu_name = ""' "$capture_script"
grep -Fq "grep -vE '^(shown_boxes|clock_format|custom_cpu_name)'" "$capture_script"
# shellcheck disable=SC2016 # literals, not expansions
grep -Fq 'btop_config="${XDG_RUNTIME_DIR:-/tmp}/aranea-capture-btop.conf"' "$capture_script"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'rm -f -- "$btop_config"' "$capture_script"

# The updates capture shows stand-in updates, never the machine's packages:
# it stages them for aranea-update-status and removes them afterwards.
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'bar_capture_update_status="${XDG_RUNTIME_DIR:-/tmp}/aranea-capture-update-status.json"' "$capture_script"
# shellcheck disable=SC2016 # a literal, not an expansion
grep -Fq 'rm -f -- "$bar_capture_update_status"' "$capture_script"

# Both tray stand-ins use symbolic icons, which Adwaita (the fallback under
# Aranea's icon theme) ships; a full-colour name draws an empty tray slot.
grep -Fq 'fixture-tray-item" --name Courier --icon mail-send-symbolic' "$capture_script"
grep -Fq 'fixture-tray-item" --name Syncbox --icon folder-download-symbolic' "$capture_script"
