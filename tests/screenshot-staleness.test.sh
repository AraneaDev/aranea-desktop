#!/usr/bin/env bash
# Contract for tools/screenshot-staleness: a branch that changes how the
# desktop looks must carry recaptured screenshots, or say in a commit trailer
# that the look is unchanged. Tests, docs and other files never count.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

staleness="$repo_root/tools/screenshot-staleness"
repo="$ARANEA_TEST_SANDBOX/repo"

# Prints a failure and stops the contract.
fail() {
  printf 'screenshot-staleness: %s\n' "$*" >&2
  exit 1
}

# Starts a fresh repository with a master holding one file of each kind.
fresh_repo() {
  rm -rf "$repo"
  mkdir -p "$repo"
  cd "$repo"
  git init -q -b master
  git config user.email test@example.invalid
  git config user.name test
  mkdir -p plugins/araneadev.bar design screenshots tests/qml docs
  printf 'a\n' >plugins/araneadev.bar/Bar.qml
  printf 'a\n' >plugins/araneadev.bar/README.md
  printf 'a\n' >design/tokens.toml
  printf 'a\n' >screenshots/bar.png
  printf 'a\n' >tests/qml/bar.qml
  printf 'a\n' >docs/notes.md
  git add -A
  git commit -qm base
  git switch -qc topic
}

# Commits a change to each named file with an optional message body.
change() {
  local body="$1"
  shift
  for file in "$@"; do
    printf 'b\n' >>"$file"
  done
  git add -A
  git commit -qm "change" -m "$body"
}

# Runs the check against master; succeeds when it passes.
passes() {
  "$staleness" master HEAD >"$ARANEA_TEST_SANDBOX/out" 2>&1
}

fresh_repo
change "" plugins/araneadev.bar/Bar.qml
if passes; then fail "a visual change without screenshots must fail"; fi
grep -Fq 'plugins/araneadev.bar/Bar.qml' "$ARANEA_TEST_SANDBOX/out" || fail "the failure names the visual file"
grep -Fq 'Screenshots: unchanged' "$ARANEA_TEST_SANDBOX/out" || fail "the failure says how to declare no visual change"

change "" screenshots/bar.png
passes || fail "recaptured screenshots satisfy it: $(cat "$ARANEA_TEST_SANDBOX/out")"

fresh_repo
change "" design/tokens.toml
if passes; then fail "a token change is visual"; fi
change "Screenshots: unchanged" docs/notes.md
passes || fail "a Screenshots: unchanged trailer satisfies it"

# A trailer in the newest of many commits: the check stops reading the log
# early, which must not count as "no trailer" (SIGPIPE under pipefail).
fresh_repo
change "" design/tokens.toml
body="$(head -c 20000 /dev/zero | tr '\0' 'x')"
for i in $(seq 1 60); do
  printf '%s\n' "$i" >>docs/notes.md
  git add -A
  git commit -qm "padding $i" -m "$body"
done
change "Screenshots: unchanged" docs/notes.md
passes || fail "a trailer in the newest of many commits satisfies it"

fresh_repo
change "" tests/qml/bar.qml docs/notes.md plugins/araneadev.bar/README.md
passes || fail "tests, docs and READMEs are not visual: $(cat "$ARANEA_TEST_SANDBOX/out")"

fresh_repo
passes || fail "a branch with no changes passes"

echo "screenshot staleness contract passed"
