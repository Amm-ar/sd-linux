#!/bin/bash
# How much memory the shell keeps each time a panel opens and closes: leak.sh PANEL… ("dashboard", "settings"…)
set -u
V=$(cd "$(dirname "$0")" && pwd)/virtual-display.sh; tmp=$(mktemp -d); export SD_VIRTUAL=$tmp/v
trap '"$V" stop >/dev/null 2>&1; rm -rf "$tmp"' EXIT
"$V" start >/dev/null 2>&1; "$V" run kitty >/dev/null 2>&1 & sleep 3
anon() { awk '/RssAnon/{print int($2/1024)}' "/proc/$(cat "$SD_VIRTUAL/shell.pid")/status"; }
cycle() { for ((n = 0; n < $2; n++)); do "$V" ipc "$1" toggle >/dev/null 2>&1; sleep 0.6; "$V" ipc "$1" toggle >/dev/null 2>&1; sleep 0.3; done; sleep 4; }
for p in "$@"; do
    cycle "$p" 5; a=$(anon); cycle "$p" 12; b=$(anon); cycle "$p" 12; c=$(anon)
    echo "$p: $a MB, after 12 more $b, after 24 $c"
done
