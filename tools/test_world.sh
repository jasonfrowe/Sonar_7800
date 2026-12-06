#!/bin/sh
# The world works: the start screen, a passage to the next screen, a prize
# picked up and returned at the surface (tools/emu/worldtest.lua).
# Screenshots in build/world/a7800/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/world"
rm -rf "$OUT"; mkdir -p "$OUT"
SEED=${SEED:-0427}
python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world.txt"
cd "$(dirname "$A7800")"
LOG=$(SEED="$SEED" WORLD="$OUT/world.txt" "$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none \
  -nothrottle -seconds_to_run 1500 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/worldtest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^frame|^check|^result|LUA")
echo "$LOG" | grep -v "^result"
R=$(echo "$LOG" | sed -n 's/^result //p')
set -- $R
if [ -n "$1" ] && [ "$1" = "$2" ]; then echo "world test: PASS ($1 checks)"; else echo "world test: FAIL ($R)"; exit 1; fi
