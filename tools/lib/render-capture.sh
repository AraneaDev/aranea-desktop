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
