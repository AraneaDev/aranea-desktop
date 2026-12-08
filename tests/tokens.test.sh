#!/usr/bin/env bash
# Canonical tokens must produce the committed host and QML projections.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
node "$repo_root/tools/token-generator.mjs" --check
grep -Fq 'design/tokens.toml' "$repo_root/tools/token-generator.mjs"
grep -Fq 'singleton DesignTokens' "$repo_root/plugins/araneadev.shared/qmldir"
test -f "$repo_root/design/templates/integrations/terminal/alacritty.toml.in"
test -f "$repo_root/design/templates/integrations/developer/btop.theme.in"
grep -Fq 'cursor_shadow' "$repo_root/design/tokens.toml"
grep -Fq '#3bff9e' "$repo_root/integrations/cursor/cursors/crosshair.svg"
for cursor_role in left_ptr hand2 crosshair watch xterm sb_v_double_arrow sb_h_double_arrow bd_double_arrow fd_double_arrow fleur grab grabbing not-allowed question_arrow copy; do
  test -f "$repo_root/design/templates/assets/cursor-$cursor_role.svg.in"
  test -f "$repo_root/integrations/cursor/cursors/$cursor_role.svg"
  test -f "$repo_root/integrations/cursor/hyprcursor/hyprcursors/$cursor_role/meta.hl"
  test -f "$repo_root/integrations/cursor/hyprcursor/hyprcursors/$cursor_role/$cursor_role.svg"
done
echo "token generation contract passed"
