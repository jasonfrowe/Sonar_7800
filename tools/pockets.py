#!/usr/bin/env python3
"""Air pockets for a world (caves/world.txt, in place): air trapped under the
rock, 3 cells (AAA) along a ceiling, where the sub refills its air. Placed
until every cell of water is within REACH cells of air (a pocket or the
surface), by the way through: each time, the water farthest from any air
gets a pocket at the ceiling nearest it.

  tools/pockets.py [--reach 130] [caves/world.txt]

(Pockets already in the world stay; run it again after editing by hand.)
"""

from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SW, SH = 40, 23
WATER = ".PSA"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reach", type=int, default=130)
    ap.add_argument("world", nargs="?", default=str(ROOT / "caves" / "world.txt"))
    a = ap.parse_args()
    path = Path(a.world)
    lines = path.read_text().splitlines()
    head = [r for r in lines if r.startswith(";")]
    g = [list(r) for r in lines if not r.startswith(";")]
    H, W = len(g), len(g[0])

    def bfs(sources):
        d = {p: 0 for p in sources}
        q = deque(sources)
        while q:
            x, y = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (x + dx, y + dy)
                if n not in d and 0 <= n[0] < W and 0 <= n[1] < H and g[n[1]][n[0]] in WATER:
                    d[n] = d[(x, y)] + 1
                    q.append(n)
        return d

    def site(x, y):
        """a pocket's place: 3 cells of water under 3 of rock, the water
        below them too (the sub can rise into it), inside a screen"""
        if not (1 <= x % SW <= SW - 4 and 1 <= y % SH <= SH - 2):
            return False
        return all(g[y][x + i] == "." and g[y - 1][x + i] == "#" and g[y + 1][x + i] in ".PS" for i in range(3))

    added = 0
    while True:
        air = [(x, y) for y in range(H) for x in range(W) if g[y][x] in "~A"]
        d = bfs(air)
        far = max(d, key=d.get)
        if d[far] <= a.reach:
            break
        near = bfs([far])
        best = min((p for p in near if site(*p)), key=near.get, default=None)
        if best is None:
            raise SystemExit(f"pockets.py: no ceiling near {far} for a pocket")
        x, y = best
        for i in range(3):
            g[y][x + i] = "A"
        added += 1
    total = sum(r.count("A") for r in g) // 3
    note = "; A an air pocket (tools/pockets.py)"
    if note not in head:
        head.append(note)
    path.write_text("\n".join(head + ["".join(r) for r in g]) + "\n")
    print(f"pockets: {added} added, {total} in all; all the water within {a.reach} cells of air")


if __name__ == "__main__":
    main()
