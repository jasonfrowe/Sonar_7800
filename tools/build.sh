#!/bin/sh
# Build Sonar 7800 with the vendored 7800basic (needs wasmtime on the PATH),
# and finish its header: the AstroCart math unit, two POKEYs.
#
#   tools/build.sh   -> build/sonar.a78 (and .bin)
#
# 7800basic writes its intermediate files next to the source, so the build
# runs in a copy of src/ under build/work and copies the results out.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BASDIR="$ROOT/tools/7800basic"
WORK="$ROOT/build/work"
PATH="$HOME/.wasmtime/bin:$PATH"

# the graphics (src/gfx), the world (src/gen/world*.asm) and the music
# (src/gen/music.asm, sfx.asm), from their tools
python3 "$ROOT/tools/gfx.py"
python3 "$ROOT/tools/cave.py"
python3 "$ROOT/tools/music.py"

rm -rf "$WORK"
mkdir -p "$WORK" "$ROOT/build"
cp -R "$ROOT/src/." "$WORK/"
# 7800basic turns an inline file's path into a symbol name, so a "/" in
# it breaks the assembly: assembly files go flat into the work directory.
cp "$ROOT"/src/asm/*.asm "$ROOT"/src/gen/*.asm "$WORK/"

cd "$WORK"
bas7800dir="$BASDIR" PATH="$BASDIR:$PATH" sh "$BASDIR/7800basic.sh" sonar.bas > build.log 2>&1 || true
if [ ! -f sonar.bas.a78 ] || grep -q -i -E "Fatal assembly error|Compilation failed|unresolved" build.log; then
    grep -i -E -B2 -A2 "error|unresolved|failed" build.log | head -40
    echo "BUILD FAILED (full log: build/work/build.log)"
    exit 1
fi
cp sonar.bas.a78 "$ROOT/build/sonar.a78"
cp sonar.bas.bin "$ROOT/build/sonar.bin"
python3 "$ROOT/tools/a78header.py" "$ROOT/build/sonar.a78"
grep -E "bytes of ROM space left|used as zone memory|bytes left in the 7800basic reserved area" build.log || true
echo "built build/sonar.a78"
