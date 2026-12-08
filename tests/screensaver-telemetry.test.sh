#!/usr/bin/env bash
# Runs the screensaver telemetry, shuffle-group, HUD, and audio-reactive unit tests.
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"
PYTHONPATH="$repo_root" python3 "$repo_root/tests/screensaver-telemetry.test.py"
