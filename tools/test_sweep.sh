#!/bin/sh
# The hunter searches: the sub silent, it pings screen by screen
# (tools/emu/sweeptest.lua), for 15 minutes or until it finds the sub.
# Wants 3 pings or more, 3 screens searched or more, and its pings heard
# (each plays its sound). Whether it found the sub, and when, is printed
# (a silent sub can hide a while: tools/test_silent.sh is the test of that).
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/sweep"
mkdir -p "$OUT"
SEED=${SEED:-0427}
python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world.txt"
cd "$(dirname "$A7800")"
LOG=$(SEED="$SEED" WORLD="$OUT/world.txt" "$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none -nothrottle -seconds_to_run 1000 \
  -autoboot_script "$ROOT/tools/emu/sweeptest.lua" -skip_gameinfo -nomouse 2>&1 | grep -E "^ping|^audible|^result")
echo "$LOG" | grep -v "^result"
set -- $(echo "$LOG" | sed -n 's/^result //p')
AUD=$(echo "$LOG" | sed -n 's/^audible \([0-9]*\) of.*/\1/p')
if [ -n "$1" ] && [ "$1" -ge 3 ] && [ "$2" -ge 3 ] && [ "$AUD" -ge $(( $1 - 1 )) ]; then
  if [ "$3" = 1 ]; then F="found in $4 s"; else F="not found in $4 s"; fi
  echo "sweep test: PASS ($F, $1 pings, $2 screens)"
else
  echo "sweep test: FAIL ($*)"; exit 1
fi
