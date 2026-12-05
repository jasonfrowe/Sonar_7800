#!/bin/sh
# The hunter works: it starts far away, it wanders, a ping nearby draws it,
# a ray shows it, and it reaches the sub (tools/emu/huntertest.lua).
# Screenshots in build/hunter/a7800/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/hunter"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$(dirname "$A7800")"
LOG=$(WORLD="$ROOT/caves/world.txt" "$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none \
  -nothrottle -seconds_to_run 60 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/huntertest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^frame|^check|^result|LUA")
echo "$LOG" | grep -v "^result"
R=$(echo "$LOG" | sed -n 's/^result //p')
set -- $R
if [ -n "$1" ] && [ "$1" = "$2" ]; then echo "hunter test: PASS ($1 checks)"; else echo "world test: FAIL ($R)"; exit 1; fi
