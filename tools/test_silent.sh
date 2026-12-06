#!/bin/sh
# A silent sub can't hide forever (tools/emu/silenttest.lua): in each cave
# of SEEDS, the sub still and silent at the start, the hunter from its own
# start; it must catch the sub within 3 minutes, never in rock, never a
# jump.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/silent"
mkdir -p "$OUT"
SEEDS=${SEEDS:-"0427 9150 1234 5555 2026 7800"}
fail=0
for SEED in $SEEDS; do
  python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world.txt"
  R=$(cd "$(dirname "$A7800")" && SEED=$SEED WORLD="$OUT/world.txt" LIMIT=180 "$A7800" a7800 -cart "$ROOT/build/sonar.a78" \
    -video none -sound none -nothrottle -seconds_to_run 400 -autoboot_script "$ROOT/tools/emu/silenttest.lua" \
    -skip_gameinfo -nomouse 2>&1 | sed -n 's/^result //p')
  set -- $R
  echo "cave $SEED: $1 at $2 s (frames in rock $3, jumps $4)"
  if [ "$1" != caught ] || [ "$3" != 0 ] || [ "$4" != 0 ]; then fail=1; fi
done
if [ $fail = 0 ]; then echo "silent test: PASS"; else echo "silent test: FAIL"; exit 1; fi
