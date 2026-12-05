#!/bin/sh
# Run Sonar 7800 in the a7800 emulator fork (cordic branch: the math unit).
# A7800 points at the emulator binary (default: ~/Software/a7800/mame64).
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
EMU="${A7800:-$HOME/Software/a7800/mame64}"
ROM="$ROOT/build/sonar.a78"

if [ ! -f "$ROM" ]; then
    "$ROOT/tools/build.sh"
fi

exec "$EMU" a7800 -cart "$ROM" -nomouse "$@"
