#!/bin/sh
# The hunter works, Pac-Man style: on its paths room to room, searching
# near the sub's pings (never moved by them), its own pings finding the sub
# in a line of water, drawn by a decoy, its bearing, the chase when it sees
# the sub, where it saw it last, giving up; never in rock, never a jump
# (tools/emu/huntertest.lua).
# Screenshots in build/hunter/a7800/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/hunter"
rm -rf "$OUT"; mkdir -p "$OUT"
SEED=${SEED:-0427}
python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world.txt" "$OUT/hubs.txt"
cd "$(dirname "$A7800")"
LOG=$(SEED="$SEED" WORLD="$OUT/world.txt" HUBS="$OUT/hubs.txt" "$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none \
  -nothrottle -seconds_to_run 500 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/huntertest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^frame|^check|^result|LUA")
echo "$LOG" | grep -v "^result"
R=$(echo "$LOG" | sed -n 's/^result //p')
set -- $R
if [ -n "$1" ] && [ "$1" = "$2" ]; then echo "hunter test: PASS ($1 checks)"; else echo "hunter test: FAIL ($R)"; exit 1; fi
