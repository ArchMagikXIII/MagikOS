#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

export HOME="$tmp/home"
export PATH="$tmp/bin:$PATH"
export TEST_LOG="$tmp/log"

apps="$HOME/.local/share/applications"
icons="$HOME/.local/share/icons/hicolor/256x256/apps"
legacy_icons="$apps/icons"

mkdir -p "$apps" "$icons" "$legacy_icons" "$tmp/bin"

cat >"$tmp/bin/magikos-notification-send" <<'SCRIPT'
#!/bin/bash
printf 'notify:%s\n' "$*" >>"$TEST_LOG"
SCRIPT
chmod +x "$tmp/bin/magikos-notification-send"

cat >"$tmp/bin/update-desktop-database" <<'SCRIPT'
#!/bin/bash
printf 'database:%s\n' "$*" >>"$TEST_LOG"
SCRIPT
chmod +x "$tmp/bin/update-desktop-database"

command_under_test="$ROOT/bin/magikos-webapp-remove-multi"

write_app() {
  local name="$1"
  local exec_line="$2"

  printf '[Desktop Entry]\nName=%s\nExec=%s\n' "$name" "$exec_line" >"$apps/$name.desktop"
}

# Three web apps, covering both Exec shapes the remover recognises, plus a TUI
# launcher it must leave alone.
reset_apps() {
  rm -rf "${apps:?}"/*.desktop "$icons"/* "$legacy_icons"/*
  : >"$TEST_LOG"

  write_app "Anime Nexus" "magikos-launch-webapp https://anime.nexus"
  write_app "Basecamp" "magikos-launch-webapp https://example.com"
  write_app "Chat" "magikos-webapp-handler --url https://chat.example"
  write_app "Docker" "xdg-terminal-exec --app-id=TUI.tile -e lazydocker"

  touch "$icons/anime-nexus.png" "$icons/Anime Nexus.png" \
    "$icons/basecamp.png" "$icons/Chat.png" \
    "$legacy_icons/Anime Nexus.png" "$legacy_icons/Chat.png"
}

reset_apps
rm -f "$apps"/*.desktop
if printf '1\n' | "$command_under_test" >"$tmp/empty" 2>&1; then
  fail "multi remove exits nonzero when there is nothing to remove"
fi
grep -q 'No web apps to remove.' "$tmp/empty" ||
  fail "multi remove says when there is nothing to remove" "$(cat "$tmp/empty")"
pass "multi remove exits nonzero and explains when there is nothing to remove"

# Selection reads a line of 1-based indices and must honour every one of them.
reset_apps
printf '1 3\n' | "$command_under_test" >"$tmp/select" 2>&1 ||
  fail "multi remove accepts a list of indices" "$(cat "$tmp/select")"
[[ ! -e $apps/"Anime Nexus.desktop" ]] || fail "multi remove deletes the first selected web app"
[[ ! -e $apps/Chat.desktop ]] || fail "multi remove deletes the last selected web app"
[[ -f $apps/Basecamp.desktop ]] || fail "multi remove keeps unselected web apps"
[[ -f $apps/Docker.desktop ]] || fail "multi remove leaves non-web-app launchers alone"
pass "multi remove deletes exactly the selected web apps"

[[ ! -e $icons/anime-nexus.png && ! -e "$icons/Anime Nexus.png" && ! -e "$legacy_icons/Anime Nexus.png" ]] ||
  fail "multi remove deletes every icon shape for a removed web app"
[[ -e $icons/basecamp.png ]] || fail "multi remove keeps icons of web apps it did not remove"
pass "multi remove deletes icons for the removed apps only"

[[ $(grep -c '^database:' "$TEST_LOG") == 1 ]] ||
  fail "multi remove refreshes the desktop database once" "$(cat "$TEST_LOG")"
[[ $(grep -c '^notify:' "$TEST_LOG") == 2 ]] ||
  fail "multi remove sends one notification per removed app" "$(cat "$TEST_LOG")"
grep -q 'notify:.*Anime Nexus' "$TEST_LOG" ||
  fail "multi remove names the removed app in the notification" "$(cat "$TEST_LOG")"
pass "multi remove refreshes the desktop database once and notifies per app"

# A bad index must be reported without discarding the valid ones beside it, and
# without tripping `set -e` in the command.
reset_apps
printf '0 9 2\n' | "$command_under_test" >"$tmp/invalid" 2>&1 ||
  fail "multi remove survives invalid indices" "$(cat "$tmp/invalid")"
grep -q 'Invalid selection: 0' "$tmp/invalid" || fail "multi remove reports index 0 as invalid"
grep -q 'Invalid selection: 9' "$tmp/invalid" || fail "multi remove reports an out-of-range index as invalid"
[[ ! -e $apps/Basecamp.desktop ]] || fail "multi remove still removes the valid selection"
[[ -f $apps/"Anime Nexus.desktop" ]] || fail "multi remove does not remove unselected apps"
pass "multi remove reports invalid indices and still removes the valid ones"

reset_apps
printf 'q\n' | "$command_under_test" >"$tmp/quit" 2>&1 ||
  fail "multi remove exits zero when the selection is cancelled" "$(cat "$tmp/quit")"
grep -q 'Operation cancelled.' "$tmp/quit" || fail "multi remove says when the selection is cancelled"
[[ -f $apps/"Anime Nexus.desktop" && -f $apps/Basecamp.desktop && -f $apps/Chat.desktop ]] ||
  fail "multi remove removes nothing when the selection is cancelled"
pass "multi remove cancels without removing anything"

reset_apps
MAGIKOS_REMOVE_NOTIFY=false "$command_under_test" <<<"1" >"$tmp/silent" 2>&1 ||
  fail "multi remove honours MAGIKOS_REMOVE_NOTIFY=false" "$(cat "$tmp/silent")"
[[ ! -e $apps/"Anime Nexus.desktop" ]] || fail "multi remove removes the app with notifications disabled"
if grep -q 'notify:' "$TEST_LOG"; then
  fail "multi remove stays silent when notifications are disabled" "$(cat "$TEST_LOG")"
fi
pass "multi remove honours MAGIKOS_REMOVE_NOTIFY=false"
