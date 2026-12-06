#!/bin/sh
# The ping works: a bot goes into the cave, pings, moves, pings again.
# Screenshots in build/ping/a7800/; prints what's lit at each.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/ping"
rm -rf "$OUT"; mkdir -p "$OUT"
SEED=${SEED:-0427}
python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world.txt"
cd "$(dirname "$A7800")"
LOG=$(SEED="$SEED" WORLD="$OUT/world.txt" "$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none -nothrottle \
  -seconds_to_run 60 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/pingtest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^frame|^result")
echo "$LOG" | grep -v "^result"
R=$(echo "$LOG" | sed -n 's/^result //p')
N=${R%% *}
if [ -n "$N" ] && [ "$N" -gt 40 ]; then echo "ping test: PASS ($N cells lit)"; else echo "ping test: FAIL ($R)"; exit 1; fi
