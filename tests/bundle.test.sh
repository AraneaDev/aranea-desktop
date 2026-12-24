#!/usr/bin/env bash
# The release bundle: holds what the installed desktop uses and nothing else,
# and scripts/get-aranea installs it, refuses a damaged one and updates from it.
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

# Reports what is wrong and ends the test.
fail() {
  echo "bundle: $*" >&2
  exit 1
}

release="$TMPDIR/release"
"$repo_root/tools/build-bundle" "$release" >/dev/null
(cd "$release" && sha256sum --check --status aranea-desktop.tar.gz.sha256) || fail 'the checksum does not match'
tar -xzf "$release/aranea-desktop.tar.gz" -C "$TMPDIR"
bundle="$TMPDIR/aranea-desktop"

for unwanted in screenshots backgrounds/sources tests docs website design README.md node_modules scripts/capture-screenshots; do
  [[ ! -e "$bundle/$unwanted" ]] || fail "carries $unwanted"
done
# Omarchy refuses Lua from a cloned theme; the bundle may not slip any past it.
[[ -z "$(find "$bundle" -maxdepth 1 -name '*.lua')" ]] || fail 'carries Lua at the top level'
megabytes="$(du -m "$release/aranea-desktop.tar.gz" | cut -f1)"
((megabytes < 130)) || fail "is $megabytes MB; optimize new images or raise the limit"

# Every fixed path a bundled script builds from its own root is in the bundle.
while IFS= read -r path; do
  [[ -e "$bundle/$path" ]] || fail "lacks $path, which a bundled script uses"
done < <(grep -rhoP '\$\{?(repo_root|theme_root|installed_theme)\}?/\K[\w./-]*\w(?=["\s])' \
  "$bundle/scripts" "$bundle/hooks" "$bundle/installer" | sort -u)
while IFS= read -r path; do
  [[ -f "$bundle/$path" ]] || fail "lacks wallpaper $path"
done < <(sed -n 's/^\(path\|alias\) = "\(.*\)"$/\2/p' "$bundle/wallpapers/manifest.toml")
python3 - "$bundle" <<'PY' || fail 'a screensaver is not available from the bundle'
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
from tools.screensaver.catalog import load_catalog  # noqa: E402

# A missing program is the host's; a missing path is the bundle's.
missing = [scene.reason for scene in load_catalog(Path(sys.argv[1])) if sys.argv[1] in (scene.reason or "")]
if missing:
    sys.exit("\n".join(missing))
PY

mkdir -p "$TMPDIR/bin"
cat >"$TMPDIR/bin/omarchy" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$HOME/omarchy-calls"
current="$HOME/.local/state/omarchy/current/background"
case "$*" in
  "theme current") cat "$HOME/current-theme" 2>/dev/null || true ;;
  # Like Omarchy, setting the active theme again shows its next wallpaper.
  "theme set aranea") mkdir -p "${current%/*}" && ln -nsf /next/wallpaper.jpg "$current" ;;
  "theme bg set "*) ln -nsf "$4" "$current" ;;
esac
SH
printf '#!/usr/bin/env bash\nexit 1\n' >"$TMPDIR/bin/gum"
# The sandbox has no network: "downloads" by copying a file:// address.
cat >"$TMPDIR/bin/curl" <<'SH'
#!/usr/bin/env bash
while (($#)); do
  [[ "$1" != -o ]] || output="$2"
  address="$1"
  shift
done
if [[ -n "${output:-}" ]]; then cp -- "${address#file://}" "$output"; else cat -- "${address#file://}"; fi
SH
chmod +x "$TMPDIR/bin/"*
export PATH="$TMPDIR/bin:$PATH" ARANEA_BUNDLE_URL="file://$release"
themes="$HOME/.config/omarchy/themes"
mkdir -p "$themes/aranea"
printf 'old\n' >"$themes/aranea/stale-file"

# Piped, as people run it.
bash -s -- --yes --profile minimal <"$repo_root/scripts/get-aranea" >/dev/null 2>&1 || fail 'the piped installer failed'
[[ -f "$themes/aranea/.bundle" && ! -e "$themes/aranea/stale-file" ]] || fail 'the bundle did not replace the old theme'
[[ -f "$themes/aranea/backgrounds/00-default.jpg" ]] || fail 'the default wallpaper is missing'
grep -Fxq 'theme set aranea' "$HOME/omarchy-calls" || fail 'the theme was not activated'
if grep -q '^theme install' "$HOME/omarchy-calls"; then fail 'the theme was downloaded a second time'; fi
[[ -z "$(find "$themes" -maxdepth 1 -name '.aranea-new*')" ]] || fail 'left a staging folder behind'
[[ -z "$(find "$TMPDIR" -maxdepth 1 -name 'aranea-download.*')" ]] || fail 'left the download behind'

# The installed copy updates itself from the next release.
printf 'old\n' >"$themes/aranea/stale-file"
"$themes/aranea/scripts/install.sh" --json --yes --profile minimal </dev/null 2>/dev/null | grep '^{' |
  jq -es 'last.event == "completed" and last.status == "ok"' >/dev/null || fail 'the installed copy could not update'
[[ ! -e "$themes/aranea/stale-file" ]] || fail 'the update did not fetch the bundle'

# An update keeps the wallpaper, also when the picture became a JPEG.
wallpaper="$HOME/.local/state/omarchy/current/background"
printf 'Aranea\n' >"$HOME/current-theme"
ln -nsf "$themes/aranea/backgrounds/background-night.png" "$wallpaper"
bash "$repo_root/scripts/get-aranea" --yes --profile minimal >/dev/null 2>&1 || fail 'the update failed'
[[ "$(readlink "$wallpaper")" == "$themes/aranea/backgrounds/background-night.jpg" ]] || fail 'the update changed the wallpaper'

# Before the newest release has its bundle, the one before it is used.
jq -n --arg base "file://$release" '[
  {assets: [{name: "aranea-desktop.tar.gz", browser_download_url: "file:///half/aranea-desktop.tar.gz"}]},
  {assets: ["", ".sha256"] | map("aranea-desktop.tar.gz" + . | {name: ., browser_download_url: ($base + "/" + .)})}
]' >"$TMPDIR/releases.json"
rm "$themes/aranea/.bundle"
ARANEA_BUNDLE_URL="file:///missing" ARANEA_RELEASES_URL="file://$TMPDIR/releases.json" \
  bash "$repo_root/scripts/get-aranea" --yes --profile minimal >/dev/null 2>&1 || fail 'no older release was used'
[[ -f "$themes/aranea/.bundle" ]] || fail 'the older release was not installed'

# A folder that is no bundle never replaces the theme.
mkdir "$TMPDIR/not-a-theme"
if "$repo_root/scripts/install.sh" --source "$TMPDIR/not-a-theme" --yes --profile minimal >/dev/null 2>&1; then
  grep -Fq "theme install $TMPDIR/not-a-theme" "$HOME/omarchy-calls" || fail 'took a plain folder for a bundle'
fi
[[ -f "$themes/aranea/.bundle" ]] || fail 'a plain folder replaced the theme'

# A damaged download changes nothing.
printf 'x' >>"$release/aranea-desktop.tar.gz"
printf 'kept\n' >"$themes/aranea/stale-file"
if bash "$repo_root/scripts/get-aranea" --yes --profile minimal >/dev/null 2>&1; then fail 'installed a damaged download'; fi
[[ -e "$themes/aranea/stale-file" ]] || fail 'a damaged download replaced the theme'

echo "release bundle contract passed ($megabytes MB)"
