#!/usr/bin/env bash
# Contract for repo assets: every background in the manifest and every link
# in the README exists, the hero showcase GIF has the right size and frame
# count, SVGs are well-formed XML, and images are readable.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

# Local URL fragments select content inside the linked file, not another file.
local_asset_exists() {
  local path="${1%%#*}"
  [[ -n "$path" && -f "$repo_root/$path" ]]
}

# Preserve file validation for anchored links, including missing-file rejection.
local_asset_exists 'docs/customize/integrations.md#check-that-it-worked'
if local_asset_exists 'README.md/missing#fragment' || local_asset_exists '#fragment'; then
  echo 'local asset validation accepted a missing file' >&2
  exit 1
fi

while IFS= read -r path; do
  test -n "$path"
  test -f "$repo_root/$path"
done < <(sed -n 's/^path = "\(.*\)"$/\1/p' "$repo_root/wallpapers/manifest.toml")

# Omarchy selects the first sorted top-level background on theme activation.
default_background="$(find -L "$repo_root/backgrounds" -maxdepth 1 -type f \( -name '*.png' -o -name '*.jpg' \) | sort | head -n1)"
[[ "$(readlink -f "$default_background")" == "$repo_root/backgrounds/variants/silken-vault.jpg" ]]

test -f "$repo_root/screenshots/hero-showcase.gif"
hero_dimensions="$(identify -format '%wx%h' "$repo_root/screenshots/hero-showcase.gif[0]")"
hero_frames="$(identify "$repo_root/screenshots/hero-showcase.gif" | wc -l)"
[[ "$hero_dimensions" == '1280x720' && "$hero_frames" -eq 33 ]] || {
  hero_info="$hero_dimensions $hero_frames"
  echo "unexpected hero showcase metadata: $hero_info" >&2
  exit 1
}

while IFS= read -r path; do
  local_asset_exists "$path"
done < <(rg -o '\]\([^)]*\)' "$repo_root/README.md" | sed 's/^](//; s/)$//' | rg -v '^(https?://|#)')

find "$repo_root/integrations" -type f -name '*.svg' -print0 |
  xargs -0 -n1 xmllint --noout

for path in \
  branding/brand.svg \
  branding/marks/aranea-primary.svg \
  branding/marks/aranea-glyph.svg \
  branding/marks/aranea-ceremony.svg \
  branding/glyphs/ready.svg \
  branding/glyphs/active.svg \
  branding/glyphs/attention.svg \
  branding/glyphs/warning.svg \
  branding/glyphs/error.svg \
  branding/glyphs/sleep.svg \
  branding/glyphs/power.svg \
  branding/motifs/node-divider.svg \
  branding/motifs/edge-trace.svg \
  branding/motifs/menu-network.svg \
  branding/motifs/node-halo.svg; do
  test -f "$repo_root/$path"
  xmllint --noout "$repo_root/$path"
done

find "$repo_root/backgrounds" "$repo_root/screenshots" -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.webp' \) -print0 |
  xargs -0 -n1 identify >/dev/null

# Omarchy's theme check (omarchy agent look theme) reads every file directly
# in backgrounds/ as a wallpaper: only images live there.
while IFS= read -r -d '' file; do
  case "${file,,}" in
    *.png | *.jpg | *.jpeg | *.webp) ;;
    *)
      echo "backgrounds/ holds a non-image: ${file#"$repo_root"/}" >&2
      exit 1
      ;;
  esac
done < <(find "$repo_root/backgrounds" -maxdepth 1 -type f -print0)

# Omarchy installs Aranea from git, and for such a theme it stages only
# top-level entries that run no code: any *.lua, the terminal configs and
# vscode.json are dropped, and so is any symlink (omarchy-theme-set).
while IFS= read -r entry; do
  case "$entry" in
    *.lua | alacritty.toml | foot.ini | ghostty.conf | kitty.conf | vscode.json)
      echo "Omarchy drops $entry from an installed theme" >&2
      exit 1
      ;;
  esac
  if [[ -L "$repo_root/$entry" ]]; then
    echo "Omarchy drops the top-level symlink $entry from an installed theme" >&2
    exit 1
  fi
done < <(git -C "$repo_root" ls-files --cached --others --exclude-standard | cut -d/ -f1 | sort -u)

echo "asset contract passed"
