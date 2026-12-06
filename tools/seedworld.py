#!/usr/bin/env python3
"""A seed's cave as a world (caves/world.txt's characters), for the tests
and a look; or a check of many seeds.

  tools/seedworld.py SEED [OUT [HUBS]]   the cave of SEED (4 digits) to OUT
                                  (stdout); and to HUBS, each room's hub
                                  and openings (for the tests: "room x y
                                  mask", world cells)
  tools/seedworld.py --check N    N seeds: the rooms' outlines join up (their
                                  codes, each room on its own, as the
                                  whole world's), the sub reaches every
                                  prize and air pocket, and where the
                                  prizes are
"""

from __future__ import annotations

import sys
from collections import deque

import navlib as nv
import seedlib as sl


def digits(s):
    s = s.zfill(4)
    return [int(c) for c in s[-4:]]


def check(n):
    lib = sl.rooms()
    rc = [sl.room_codes(rows) for _, _, rows in lib]
    per_screen = [[0] * 10 for _ in range(10)]
    bad = 0
    for k in range(n):
        seed = [k // 1000 % 10, k // 100 % 10, k // 10 % 10, k % 10]
        cave = sl.generate(seed, lib)
        w = sl.world(cave)
        H, W = len(w), len(w[0])
        g = sl.codes(w, lambda x, y: 0 <= x < W and 0 <= y < H and w[y][x] in ".~PSA")
        # (the cart's: the rooms' codes, the prizes and pockets laid over)
        for r, i in enumerate(cave["rmap"]):
            for y in range(sl.RH):
                for x in range(sl.RW):
                    wx, wy = sl.cell(r, (x, y))
                    c = w[wy][wx]
                    want = sl.PRIZE if c == "P" else sl.POCKET if c == "A" else rc[i][y][x]
                    if g[wy][wx] != want:
                        print(f"seed {k:04d}: room {r} ({i}) cell ({x}, {y}): {want}, the world's {g[wy][wx]}")
                        bad += 1
                        break
        # the sub reaches them all (where it fits: 3 x 2 of water)
        def fits(x, y):
            return all(0 <= x + dx < W and 0 <= y + dy < H and w[y + dy][x + dx] in ".~PSA" for dx in (0, 1, 2) for dy in (0, 1))
        sx, sy = next((x, y) for y, r in enumerate(w) for x, c in enumerate(r) if c == "S")
        st = next(p for p in ((sx - dx, sy) for dx in (0, 1, 2)) if fits(*p))
        seen, q = {st}, deque([st])
        while q:
            x, y = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nb = (x + dx, y + dy)
                if nb not in seen and fits(*nb):
                    seen.add(nb)
                    q.append(nb)
        reach = {(x + dx, y + dy) for x, y in seen for dx in (0, 1, 2) for dy in (0, 1)}
        for y, r in enumerate(w):
            for x, c in enumerate(r):
                if c in "PA" and (x, y) not in reach:
                    print(f"seed {k:04d}: {c} at ({x}, {y}) out of the sub's reach")
                    bad += 1
                if c == "P":
                    per_screen[y // sl.RH][x // 40] += 1
    print(f"{n} seeds: {bad} faults. Prizes per screen, all seeds (per 100 dives):")
    for r in per_screen:
        print("  " + " ".join(f"{v * 100 // n:3d}" for v in r))
    return bad


def main():
    if len(sys.argv) > 2 and sys.argv[1] == "--check":
        sys.exit(1 if check(int(sys.argv[2])) else 0)
    seed = sys.argv[1]
    cave = sl.generate(digits(seed))
    w = sl.world(cave)
    if len(sys.argv) > 3:
        lines, memo = [], {}
        for r, i in enumerate(cave["rmap"]):
            mask, _, rows = cave["lib"][i]
            if i not in memo:
                memo[i] = nv.nav(rows, mask)[0]
            hx, hy = sl.cell(r, memo[i])
            lines.append(f"{r} {hx} {hy} {cave['mask'][r] & 15}")
        open(sys.argv[3], "w").write("\n".join(lines) + "\n")
    text = "\n".join([f"; The cave of seed {seed.zfill(4)} (tools/seedworld.py)"] + w) + "\n"
    if len(sys.argv) > 2:
        open(sys.argv[2], "w").write(text)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
