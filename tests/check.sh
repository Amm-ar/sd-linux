#!/bin/bash
# Everything that runs before a push (.githooks/pre-push), about a minute. A tree that passed is not run again.
set -u
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; bad=0
for f in setup $(git ls-files 'sdata/*.sh' 'scripts/*.sh' 'tests/*.sh') scripts/inir-last-good; do bash -n "$f" || bad=1; done
python3 - <<'P' || bad=1
import json, pathlib, subprocess, tomllib
for name in subprocess.run(["git", "ls-files", "*.json"], capture_output=True, text=True).stdout.split():
    if pathlib.Path(name).exists():
        json.loads(pathlib.Path(name).read_bytes())
tomllib.loads(pathlib.Path("sdata/deps.toml").read_text())
P
for t in tests/test_*.py; do python3 "$t" >"$tmp/unit" 2>&1 || { cat "$tmp/unit"; bad=1; }; done
((bad)) && { echo "check: failed before the shell was tried"; exit 1; }
if ! command -v Xvfb >/dev/null || ! command -v xdotool >/dev/null; then echo "check: no xvfb and xdotool, so the shell itself was not tried"; exit 0; fi
tests/smoke.sh >"$tmp/yours" 2>&1 & yours=$!
sleep 2 # each picks a free display number
CONFIG=default tests/smoke.sh >"$tmp/default" 2>&1 || bad=1
wait $yours || bad=1
cat "$tmp/yours" "$tmp/default"
exit $bad
