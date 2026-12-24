#!/usr/bin/env bash
# Contract for scripts/aranea-login-screen: it builds Aranea's login screen
# beside Omarchy's, points greetd at it and back, never edits Omarchy's files,
# and leaves Omarchy's screen as the fallback. Everything is a sandbox copy.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_root/tests/lib/sandbox.sh"

export ARANEA_LOGIN_STOCK="$ARANEA_TEST_SANDBOX/splash"
export ARANEA_LOGIN_TARGET="$ARANEA_TEST_SANDBOX/lib/aranea-login"
export ARANEA_LOGIN_CONFIG="$ARANEA_TEST_SANDBOX/config.toml"
login="$repo_root/scripts/aranea-login-screen"

# Fails the test with the message $1.
fail() {
  printf 'login screen: %s\n' "$1" >&2
  exit 1
}

mkdir -p "$ARANEA_LOGIN_STOCK/ui"
for file in greeter Logo Lock Eye Keyboard Password Layouts SplashColors Splash shell; do
  printf '// stock %s\n' "$file" >"$ARANEA_LOGIN_STOCK/ui/$file.qml"
done
printf '#!/usr/bin/env bash\necho Hyprland --config %s/greeter.lua "$@"\n' "$ARANEA_LOGIN_STOCK" >"$ARANEA_LOGIN_STOCK/greeter"
chmod +x "$ARANEA_LOGIN_STOCK/greeter"
printf 'exec("QT_QPA_PLATFORM=wayland quickshell --path %s/ui/greeter.qml; exit")\n' "$ARANEA_LOGIN_STOCK" >"$ARANEA_LOGIN_STOCK/greeter.lua"
cat >"$ARANEA_LOGIN_CONFIG" <<EOF
[default_session]
command = "$ARANEA_LOGIN_STOCK/greeter someone"
user = "greeter"

[initial_session]
command = "$ARANEA_LOGIN_STOCK/login-session"
EOF
cp "$ARANEA_LOGIN_CONFIG" "$ARANEA_TEST_SANDBOX/config.before"
cp -r "$ARANEA_LOGIN_STOCK" "$ARANEA_TEST_SANDBOX/splash.before"

"$login" status | grep -Fxq 'login screen: Omarchy' || fail 'starts as Omarchy'
"$login" install >/dev/null
"$login" status | grep -Fxq 'login screen: Aranea' || fail 'is Aranea after install'
grep -Fxq "command = \"$ARANEA_LOGIN_TARGET/greeter someone\"" "$ARANEA_LOGIN_CONFIG" || fail 'greetd keeps the user'
grep -Fxq "command = \"$ARANEA_LOGIN_STOCK/login-session\"" "$ARANEA_LOGIN_CONFIG" || fail 'autologin is untouched'
cmp -s "$ARANEA_LOGIN_TARGET/ui/Splash.qml" "$repo_root/integrations/login/Splash.qml" || fail "uses Aranea's screen"
cmp -s "$ARANEA_LOGIN_TARGET/ui/Password.qml" "$ARANEA_LOGIN_STOCK/ui/Password.qml" || fail "uses Omarchy's password field"
grep -Fq "greeter.qml || QT_QPA_PLATFORM=wayland quickshell --path $ARANEA_LOGIN_STOCK/ui/greeter.qml;" "$ARANEA_LOGIN_TARGET/greeter.lua" || fail "falls back to Omarchy's screen"
[[ "$("$ARANEA_LOGIN_TARGET/greeter" someone)" == "Hyprland --config $ARANEA_LOGIN_TARGET/greeter.lua someone" ]] || fail 'the greeter starts the built screen'
"$login" install >/dev/null || fail 'installs twice'
diff -r "$ARANEA_LOGIN_STOCK" "$ARANEA_TEST_SANDBOX/splash.before" >/dev/null || fail "Omarchy's files are untouched"

# An Omarchy update turns it off until it is built again.
echo '// updated' >>"$ARANEA_LOGIN_STOCK/ui/Password.qml"
"$login" status | grep -Fq 'run install again' || fail 'says an update turned it off'
[[ "$(sed "s|/usr/share/omarchy/default/splash|$ARANEA_LOGIN_STOCK|" "$ARANEA_LOGIN_TARGET/greeter" >"$ARANEA_LOGIN_TARGET/greeter-test" && bash "$ARANEA_LOGIN_TARGET/greeter-test" someone)" == "Hyprland --config $ARANEA_LOGIN_STOCK/greeter.lua someone" ]] ||
  fail "an update brings Omarchy's screen back"

"$login" remove >/dev/null
[[ ! -e "$ARANEA_LOGIN_TARGET" ]] || fail 'remove deletes the folder'
cmp -s "$ARANEA_LOGIN_CONFIG" "$ARANEA_TEST_SANDBOX/config.before" || fail 'remove restores greetd'

# An Omarchy that starts its screen differently is left alone.
echo 'exec("other")' >"$ARANEA_LOGIN_STOCK/greeter.lua"
! "$login" install 2>/dev/null || fail 'refuses an unknown launch file'
cmp -s "$ARANEA_LOGIN_CONFIG" "$ARANEA_TEST_SANDBOX/config.before" || fail 'a refused install changes nothing'

echo 'login screen contract passed'
