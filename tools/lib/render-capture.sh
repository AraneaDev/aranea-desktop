#!/usr/bin/env bash
# Shared inert preview process policy; sourced by the offscreen renderers.

# Install fixed command traps in the isolated capture work directory.
render_capture_install_traps() {
  local work="$1" program
  mkdir -p "$work/traps"
  for program in claude codex notify-send omarchy-shell code nvim alacritty kitty foot ghostty hyprctl; do
    cat >"$work/traps/$program" <<'CAPTURE_TRAP'
#!/usr/bin/env bash
# Shared Style geometry probes receive fixed offscreen values, never live IPC.
if [[ "${0##*/}" == hyprctl && "$*" == '-j getoption general:gaps_out' || "${0##*/}" == hyprctl && "$*" == '-j getoption decoration:rounding' ]]; then
  printf '{"int":0}\n'
  exit 0
fi
# Omarchy 4.5 Style also reads the animations toggle; report it on so shared
# Ui keeps its pre-4.5 timing and renders stay byte-for-byte comparable.
if [[ "${0##*/}" == hyprctl && "$*" == '-j getoption animations:enabled' ]]; then
  printf '{"int":1,"bool":true}\n'
  exit 0
fi
# Omarchy 4.6 Style asks for all three in one batch, answered as blank-line
# separated objects; same fixed values.
if [[ "${0##*/}" == hyprctl && "$*" == '-j --batch getoption decoration:rounding ; getoption general:gaps_out ; getoption animations:enabled' ]]; then
  printf '{"option":"decoration:rounding","int":0,"set":true}\n\n{"option":"general:gaps_out","int":0,"set":true}\n\n{"option":"animations:enabled","bool":true,"set":true}\n'
  exit 0
fi
printf '%s %s\n' "${0##*/}" "$*" >>"$ARANEA_CAPTURE_EXECUTION_LOG"
exit 99
CAPTURE_TRAP
    chmod +x "$work/traps/$program"
  done
}

# Starts a private headless sway in WORK and sets render_display to the
# environment that points Qt at it: glass gradients and effect layers need a
# GPU scene graph, which Qt's own offscreen platform does not have. Without
# sway, or when it does not come up, Qt's offscreen platform is used and those
# parts are missing from the picture. End it with render_capture_stop_display.
# shellcheck disable=SC2034 # render_display is read by the sourcing renderer
render_capture_start_display() {
  local work="$1" socket waited=0
  render_display=(QT_QPA_PLATFORM=offscreen)
  render_display_pid=""
  mkdir -p "$work/run" "$work/home/.local/share"
  chmod 700 "$work/run"
  # The theme's own fonts, as the desktop has them.
  ln -sfn "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/fonts" "$work/home/.local/share/fonts"
  if [[ "${ARANEA_RENDER_SOFTWARE:-}" == 1 ]] || ! command -v sway >/dev/null 2>&1; then
    return 0
  fi
  printf '%s\n' 'output HEADLESS-1 mode 3840x2160 scale 1' 'default_border none' 'default_floating_border none' \
    'floating_maximum_size -1 x -1' 'for_window [app_id=".*"] floating enable' >"$work/sway.conf"
  env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS -u HYPRLAND_INSTANCE_SIGNATURE \
    XDG_RUNTIME_DIR="$work/run" HOME="$work/home" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
    setsid sway -c "$work/sway.conf" >"$work/sway.log" 2>&1 &
  render_display_pid=$!
  while ((waited < 50)); do
    for socket in "$work"/run/wayland-*; do
      if [[ -S "$socket" ]]; then
        render_display=(QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$socket" QT_WAYLAND_DISABLE_WINDOWDECORATION=1)
        return 0
      fi
    done
    kill -0 "$render_display_pid" 2>/dev/null || break
    sleep 0.1
    waited=$((waited + 1))
  done
  render_capture_stop_display
  echo 'No headless display; the preview is drawn without glass and effects' >&2
}

# Stops the display started by render_capture_start_display, if any.
render_capture_stop_display() {
  [[ -n "${render_display_pid:-}" ]] || return 0
  kill -- "-$render_display_pid" 2>/dev/null || true
  wait "$render_display_pid" 2>/dev/null || true
  render_display_pid=""
}
