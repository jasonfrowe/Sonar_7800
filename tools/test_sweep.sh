#!/bin/sh
# The hunter searches: the sub silent, it pings screen by screen until it
# finds the sub (tools/emu/sweeptest.lua). Wants 3 pings or more, 3
# screens searched or more, and the sub found before its air would run out
# (150 seconds).
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
cd "$(dirname "$A7800")"
LOG=$("$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none -nothrottle -seconds_to_run 240 \
  -autoboot_script "$ROOT/tools/emu/sweeptest.lua" -skip_gameinfo -nomouse 2>&1 | grep -E "^ping|^result")
echo "$LOG" | grep -v "^result"
set -- $(echo "$LOG" | sed -n 's/^result //p')
if [ -n "$1" ] && [ "$1" -ge 3 ] && [ "$2" -ge 3 ] && [ "$3" = 1 ]; then
  echo "sweep test: PASS (found in $4 s, $1 pings, $2 screens)"
else
  echo "sweep test: FAIL ($*)"; exit 1
fi
