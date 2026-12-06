#!/bin/sh
# A silent sub can hide a while, not for ever (tools/emu/silenttest.lua):
# in each cave of SEEDS (run side by side), the sub still and silent at the
# start, the hunter from its own start; within the dive's air (10 minutes)
# it must catch the sub in half the caves at least, and never be in rock,
# never jump.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/silent"
mkdir -p "$OUT"
SEEDS=${SEEDS:-"0427 9150 1234 5555 2026 7800"}
for SEED in $SEEDS; do
  python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world$SEED.txt"
  (cd "$(dirname "$A7800")" && SEED=$SEED WORLD="$OUT/world$SEED.txt" LIMIT=600 "$A7800" a7800 -cart "$ROOT/build/sonar.a78" \
    -video none -sound none -nothrottle -seconds_to_run 1100 -autoboot_script "$ROOT/tools/emu/silenttest.lua" \
    -skip_gameinfo -nomouse 2>&1 | sed -n 's/^result //p' > "$OUT/result$SEED.txt") &
done
wait
fail=0 n=0 caught=0
for SEED in $SEEDS; do
  set -- $(cat "$OUT/result$SEED.txt")
  echo "cave $SEED: $1 at $2 s (frames in rock $3, jumps $4)"
  n=$((n + 1))
  if [ "$1" = caught ]; then caught=$((caught + 1)); fi
  if [ "$3" != 0 ] || [ "$4" != 0 ]; then fail=1; fi
done
if [ $((caught * 2)) -lt $n ]; then fail=1; fi
if [ $fail = 0 ]; then echo "silent test: PASS ($caught of $n caught)"; else echo "silent test: FAIL ($caught of $n caught)"; exit 1; fi
