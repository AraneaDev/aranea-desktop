#!/usr/bin/env bash
# Contract for scripts/install-integration: an unknown integration id fails
# with a clear message, each integration's files exist and --dry-run plans
# the right targets, and an optional app that isn't installed never fails
# the integration.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

if "$repo_root/scripts/install-integration" --dry-run missing-integration 2>"$ARANEA_TEST_SANDBOX/integration-error"; then
  echo "unknown integration unexpectedly succeeded" >&2
  exit 1
fi
grep -Fq 'Unknown integration' "$ARANEA_TEST_SANDBOX/integration-error"
rm -f "$ARANEA_TEST_SANDBOX/integration-error"

for file in integrations/terminal/alacritty.toml integrations/terminal/kitty.conf integrations/terminal/foot.ini integrations/terminal/ghostty.conf; do
  test -f "$repo_root/$file"
done

terminal_output="$("$repo_root"/scripts/install-integration terminal --dry-run)"
printf '%s\n' "$terminal_output"
# Guard stubs make alacritty present, so the terminal link is always planned.
grep -Eq 'would link .*integrations/terminal/alacritty\.toml -> .*/alacritty/themes/aranea\.toml' <<<"$terminal_output"

# Multiple installed terminals are all planned, including Ghostty.
multi_bin="$ARANEA_TEST_SANDBOX/multi-term-bin"
mkdir -p "$multi_bin"
for cmd in alacritty kitty foot ghostty google-chrome git fzf bat delta yazi zellij mpv zathura; do
  printf '#!/bin/sh\nexit 0\n' >"$multi_bin/$cmd"
  chmod +x "$multi_bin/$cmd"
done
multi_terminal_output="$(PATH="$multi_bin:$PATH" "$repo_root"/scripts/install-integration terminal --dry-run)"
grep -Fq 'alacritty/themes/aranea.toml' <<<"$multi_terminal_output"
grep -Fq 'kitty/themes/aranea.conf' <<<"$multi_terminal_output"
grep -Fq 'foot/themes/aranea.ini' <<<"$multi_terminal_output"
grep -Fq 'ghostty/themes/aranea' <<<"$multi_terminal_output"

# google-chrome alone still plans the Chromium new-tab assets.
chrome_bin="$ARANEA_TEST_SANDBOX/chrome-only-bin"
mkdir -p "$chrome_bin"
printf '#!/bin/sh\nexit 0\n' >"$chrome_bin/google-chrome"
chmod +x "$chrome_bin/google-chrome"
chrome_output="$(PATH="$chrome_bin:/usr/bin:/bin" "$repo_root"/scripts/install-integration browser --dry-run)"
grep -Fq 'browser/chromium/new-tab/index.html' <<<"$chrome_output"

qt_output="$("$repo_root/scripts/install-integration" qt --dry-run)"
grep -Eq 'would link .*Aranea\.kvconfig' <<<"$qt_output"

developer_output="$(PATH="$multi_bin:$PATH" "$repo_root/scripts/install-integration" developer --dry-run)"
grep -Fq 'nvim/lua/plugins/aranea-theme.lua' <<<"$developer_output"
grep -Fq 'git/aranea-colors.conf' <<<"$developer_output"
grep -Fq 'fzf/aranea.sh' <<<"$developer_output"
grep -Fq 'bat/themes/Aranea.tmTheme' <<<"$developer_output"
grep -Fq 'git/aranea-delta.conf' <<<"$developer_output"
grep -Fq 'yazi/themes/aranea.toml' <<<"$developer_output"
grep -Fq 'zellij/themes/aranea.kdl' <<<"$developer_output"

media_multi_output="$(PATH="$multi_bin:$PATH" "$repo_root/scripts/install-integration" media --dry-run)"
grep -Fq 'mpv/aranea.conf' <<<"$media_multi_output"
grep -Fq 'zathura/aranea' <<<"$media_multi_output"

cursor_output="$("$repo_root/scripts/install-integration" cursor --dry-run)"
grep -Fq 'cursor/index.theme' <<<"$cursor_output"
grep -Fq 'cursor/cursors/left_ptr.svg' <<<"$cursor_output"
grep -Fq 'cursor/cursors/xterm.svg' <<<"$cursor_output"
grep -Fq 'cursor/cursors/sb_v_double_arrow.svg' <<<"$cursor_output"
grep -Fq 'cursor/cursors/not-allowed.svg' <<<"$cursor_output"

icons_output="$("$repo_root/scripts/install-integration" icons --dry-run)"
grep -Fq 'would set desktop icon theme to Aranea-icons' <<<"$icons_output"

# An optional app that isn't installed never fails the integration (spec B5).
"$repo_root/scripts/install-integration" developer --yes >/dev/null

echo "integration contract passed"
