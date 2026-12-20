#!/bin/bash
# Starts the shell on an invisible display, opens every panel and every settings page, and fails on any error it logs.
#   smoke.sh            with a copy of your settings
#   CONFIG=default smoke.sh    with the repo's
set -u
here=$(cd "$(dirname "$0")" && pwd); V=$here/virtual-display.sh
export SD_VIRTUAL=${SD_VIRTUAL:-$(mktemp -d "${TMPDIR:-/tmp}/sd-smoke.XXXXXX")/v}; L=$SD_VIRTUAL/shell.log; bad=0
fail() { echo "FAIL $*"; bad=1; }
finish() { cp "$L" "${SMOKE_LOG:-/dev/null}" 2>/dev/null; "$V" stop >/dev/null 2>&1; rm -rf "$(dirname "$SD_VIRTUAL")"; }
trap finish EXIT
plain() { sed 's/\x1b\[[0-9;]*m//g' "$L"; }
"$V" start 1920x1080 >/dev/null 2>&1
# A slow start gives up waiting for "desktop still" after 8 seconds, and is still a start.
plain | grep -q "Plugins\] family .* loaded" || { fail "the shell did not come up"; plain | tail -20; exit 1; }
"$V" run kitty >/dev/null 2>&1 & sleep 2
ipc() { out=$("$V" ipc "$@" 2>&1) || fail "$*: $out"; }
for p in "dashboard toggle" "controlPanel toggle" "taskview toggle" "overview toggle" "clipboard toggle" "allWindows toggle" "cheatsheet toggle" \
    "session toggle" "osk toggle" "wallpaperSelector toggle" "mediaControls toggle" "sidebarLeft toggle" "sidebarRight toggle" "altSwitcher toggle" "overlay toggle"; do
    # shellcheck disable=SC2086
    ipc $p; sleep 0.9
    # shellcheck disable=SC2086
    ipc $p; sleep 0.3
done
for key in edgeTop edgeTop edgeRight edgeRight edgeBottom edgeBottom pinch4 pinch4; do echo "$key" >> "$SD_VIRTUAL/home/.touch"; sleep 0.7; done
"$V" ipc touch status | grep -q "last allWindows" || fail "touch gestures do not reach the shell"
pages=$(sed -n '/readonly property var sections: \[/,/^    \]/s/^ *{ id: "\([a-zA-Z]*\)".*/\1/p' "$here/../plugins/iris/settings/IrisOptions.qml")
for page in $pages hub; do [ "$page" = hub ] && ipc settingsNav open hub || ipc settingsNav open "iris/$page"; sleep 0.6; [ -z "${SHOTS:-}" ] || "$V" shot "$SHOTS/$page.png"; done
ipc settings toggle
ipc battery simulate "77 discharging"; ipc iris tap battery; sleep 1; ipc battery-care toggle; sleep 1; ipc battery-care toggle
ipc clean start; sleep 1.5; [ "$("$V" ipc clean status)" != off ] || fail "cleaning mode did not start"; [ -z "${SHOTS:-}" ] || "$V" shot "$SHOTS/clean.png"
ipc clean stop; sleep 0.5; [ "$("$V" ipc clean status)" = off ] || fail "cleaning mode did not end"
"$V" run "$(cd "$(dirname "$0")/.." && pwd)/scripts/inir-last-good" status 2>/dev/null | grep -q "^kept" || fail "the shell did not keep itself as working"
ipc lock activate; sleep 1.5
kill -0 "$(cat "$SD_VIRTUAL/shell.pid")" 2>/dev/null || fail "the shell ended"
# Nothing inside can give these: no power service, sound server or internet is expected there.
errors=$(plain | grep -E "^ *(WARN|ERROR|FATAL)" | grep -E "ERROR|FATAL|TypeError|ReferenceError|RangeError|SyntaxError|is not (a type|a function|defined|installed)|Unable to assign|Cannot (read|assign|call)|[Bb]inding loop|failed to load|non-existent" \
    | grep -vEf "$here/smoke-ignore.txt" | sed -E 's/0x[0-9a-f]+/0x…/g' | sort | uniq -c | sort -rn)
[ -z "$errors" ] || { fail "errors in the log:"; echo "$errors" | cut -c1-400 | head -30; }
((bad)) || echo "ok: ${CONFIG:-your} settings, $(wc -w <<<"$pages") settings pages, $(($(awk '/VmRSS/{print $2}' "/proc/$(cat "$SD_VIRTUAL/shell.pid")/status") / 1024)) MB"
exit $bad
