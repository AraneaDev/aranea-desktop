#!/usr/bin/env bash
# Contract for the btop screenshot: the real capture path hands btop a
# stand-in config that keeps the user's look but shows only the CPU and memory
# boxes and clears settings that can print the host or user; it works from a
# minimal btop.conf and leaves no config file behind.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

capture="$repo_root/scripts/capture-screenshots"
bin="$ARANEA_TEST_SANDBOX/btop-bin"
out="$ARANEA_TEST_SANDBOX/shots"
export XDG_RUNTIME_DIR="$ARANEA_TEST_SANDBOX/run"
mkdir -p "$bin" "$out" "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME/btop"

# Prints a failure and stops the contract.
fail() {
  printf 'capture-btop: %s\n' "$*" >&2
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
# kitty records its arguments and the config btop would read, then exits.
cat >"$bin/kitty" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$ARANEA_TEST_SANDBOX/kitty-args"
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
  if [[ "${args[i]}" == --config && "${args[i - 1]:-}" == btop ]]; then
    cp -- "${args[i + 1]}" "$ARANEA_TEST_SANDBOX/btop-config"
  fi
done
exit 0
SH
printf '#!/usr/bin/env bash\nexit 0\n' >"$bin/btop"
# shellcheck disable=SC2016 # the stand-in script expands at run time
printf '#!/usr/bin/env bash\nprintf frame >"${@: -1}"\n' >"$bin/grim"
printf '#!/usr/bin/env bash\nexit 0\n' >"$bin/omarchy-shell"
chmod +x "$bin"/*
export PATH="$bin:$PATH"
export ARANEA_SCREENSHOT_DELAY=0

# Runs the btop capture and checks what btop was given.
run_capture() {
  rm -f "$ARANEA_TEST_SANDBOX/btop-config" "$ARANEA_TEST_SANDBOX/kitty-args"
  ARANEA_CAPTURE_WORKSPACE=2 "$capture" --surface btop --output "$out" >/dev/null 2>&1 || fail "the btop capture failed"
  [[ -s "$out/btop.png" ]] || fail "no frame was written"
  grep -Fxq -- '--config' "$ARANEA_TEST_SANDBOX/kitty-args" || fail "btop was not given a config"
  config="$ARANEA_TEST_SANDBOX/btop-config"
  [[ -f "$config" ]] || fail "btop's config was not readable while it ran"
  [[ "$(grep -c '^shown_boxes' "$config")" == 1 ]] || fail "exactly one shown_boxes line"
  grep -Fxq 'shown_boxes = "cpu mem"' "$config" || fail "only the CPU and memory boxes are shown"
  grep -Fxq 'clock_format = "%X"' "$config" || fail "the clock shows only the time"
  grep -Fxq 'custom_cpu_name = ""' "$config" || fail "no custom CPU name"
  if grep -Fq '/host' "$config" || grep -Fq '/user' "$config"; then
    fail "the host or user leaks through the clock format"
  fi
  [[ ! -e "$XDG_RUNTIME_DIR/aranea-capture-btop.conf" ]] || fail "the stand-in config was left behind"
}

# A full user config keeps its look.
cat >"$XDG_CONFIG_HOME/btop/btop.conf" <<'EOF'
color_theme = "aranea"
shown_boxes = "cpu mem net proc"
clock_format = "/user@/host %X"
custom_cpu_name = "workstation"
EOF
mkdir -p "$XDG_CONFIG_HOME/btop/themes"
run_capture
grep -Fxq 'color_theme = "aranea"' "$ARANEA_TEST_SANDBOX/btop-config" || fail "the user's btop look is kept"
# Given --config, btop looks for named themes beside that stand-in, so it is
# pointed at the user's themes folder.
grep -A1 -Fx -- '--themes-dir' "$ARANEA_TEST_SANDBOX/kitty-args" | tail -1 | grep -Fxq "$XDG_CONFIG_HOME/btop/themes" ||
  fail "btop is pointed at the user's themes folder"

# A btop.conf holding only shown_boxes still captures.
printf 'shown_boxes = "proc"\n' >"$XDG_CONFIG_HOME/btop/btop.conf"
run_capture

echo "capture btop contract passed"
