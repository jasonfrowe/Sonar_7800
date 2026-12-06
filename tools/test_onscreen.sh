#!/bin/sh
# The hunter in the sub's screen never gets stuck, however far round the
# rock the sub is (tools/emu/onscreentest.lua): in each cave of SEEDS, the
# hunter at the water in the start screen farthest from the sub by the way
# through, the sub silent; it must reach the sub within 60 seconds.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/onscreen"
mkdir -p "$OUT"
SEEDS=${SEEDS:-"0427 9150 1234 5555 2026 7800"}
fail=0
for SEED in $SEEDS; do
  python3 "$ROOT/tools/seedworld.py" "$SEED" "$OUT/world.txt"
  set -- $(python3 - "$OUT/world.txt" <<'PY'
import sys
from collections import deque
rows = [l.rstrip("\n") for l in open(sys.argv[1]) if not l.startswith(";")]
H, W = len(rows), len(rows[0])
sx, sy = next((x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "S")
d, q = {(sx, sy): 0}, deque([(sx, sy)])
while q:
    x, y = q.popleft()
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        n = (x + dx, y + dy)
        if 0 <= n[0] < W and 0 <= n[1] < H and n not in d and rows[n[1]][n[0]] in ".PSA~":
            d[n] = d[(x, y)] + 1
            q.append(n)
v, (x, y) = max((v, k) for k, v in d.items() if (k[0] // 40, k[1] // 23) == (sx // 40, sy // 23) and rows[k[1]][k[0]] == ".")
print(x, y, v)
PY
)
  R=$(cd "$(dirname "$A7800")" && SEED=$SEED HX=$1 HY=$2 "$A7800" a7800 -cart "$ROOT/build/sonar.a78" -video none -sound none \
    -nothrottle -seconds_to_run 200 -autoboot_script "$ROOT/tools/emu/onscreentest.lua" -skip_gameinfo -nomouse 2>&1 | sed -n 's/^result //p')
  echo "cave $SEED: the hunter $3 cells off by water: $R"
  case "$R" in caught*) ;; *) fail=1 ;; esac
done
if [ $fail = 0 ]; then echo "onscreen test: PASS"; else echo "onscreen test: FAIL"; exit 1; fi
