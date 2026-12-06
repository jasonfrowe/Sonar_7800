#!/usr/bin/env python3
"""A first draft of the world (caves/world.txt), to edit by hand after:
seeded cellular-automaton caves over a grid of screens, kept to one
connected cave the sub fits through, an entrance shaft down from the
surface, and prizes spread over the other screens.

  tools/makeworld.py [--seed N] [--cols 4] [--rows 3] [--prizes 8]

The world's characters (tools/cave.py reads them):
  #  rock           .  water          ~  the surface (water: return prizes here)
  (space)  air above the surface (solid, never drawn)
  P  a prize (water)                 S  the sub's start (water)
"""

from __future__ import annotations

import argparse
import random
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SW, SH = 40, 23          # a screen, in cells (row 23 is the status line)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=7800)
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--rows", type=int, default=3)
    ap.add_argument("--prizes", type=int, default=8)
    ap.add_argument("--out", default=str(ROOT / "caves" / "world.txt"))
    a = ap.parse_args()
    rng = random.Random(a.seed)
    W, H = SW * a.cols, SH * a.rows
    g = [[1] * W for _ in range(H)]          # 1 rock, 0 water

    # random rock, then smoothed into caves
    for y in range(3, H - 1):
        for x in range(1, W - 1):
            g[y][x] = 1 if rng.random() < 0.46 else 0
    for it in range(5):
        n = [row[:] for row in g]
        for y in range(3, H - 1):
            for x in range(1, W - 1):
                c = sum(g[y + dy][x + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1))
                n[y][x] = 1 if c >= 5 else 0
        g = n

    # where the sub fits: a 3 x 2 block of water (it's 2 cells wide, 1 tall)
    def fits(x, y):
        return all(0 <= x + dx < W and 0 <= y + dy < H and g[y + dy][x + dx] == 0 for dx in (0, 1, 2) for dy in (0, 1))

    def regions():
        seen, out = {}, []
        for y in range(H):
            for x in range(W):
                if (x, y) in seen or not fits(x, y):
                    continue
                reg, q = [], deque([(x, y)])
                seen[(x, y)] = len(out)
                while q:
                    p = q.popleft()
                    reg.append(p)
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nb = (p[0] + dx, p[1] + dy)
                        if nb not in seen and fits(*nb):
                            seen[nb] = len(out)
                            q.append(nb)
                out.append(reg)
        return out

    def carve(x0, y0, x1, y1):
        """a wiggly tunnel, 3 wide and 3 tall"""
        x, y = x0, y0
        while (x, y) != (x1, y1):
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1, 2):
                    if 1 <= x + dx < W - 1 and 3 <= y + dy < H - 1:
                        g[y + dy][x + dx] = 0
            if rng.random() < 0.7:
                x += (x1 > x) - (x1 < x) if x != x1 else 0
                y += (y1 > y) - (y1 < y) if x == x1 or rng.random() < 0.4 else 0
            else:
                y += rng.choice((-1, 0, 1)) if 4 <= y <= H - 3 else 0

    # one cave: join every region big enough to matter to the largest
    for _ in range(40):
        regs = sorted(regions(), key=len, reverse=True)
        small = [r for r in regs[1:] if len(r) >= 12]
        if not small:
            break
        main_r = set(regs[0])
        r = small[0]
        a0 = rng.choice(r)
        b0 = min(main_r, key=lambda p: abs(p[0] - a0[0]) + abs(p[1] - a0[1]))
        carve(a0[0], a0[1], b0[0], b0[1])

    # the entrance: a shaft down from the surface, in the second top screen
    ex = SW + SW // 2 - 3
    regs = sorted(regions(), key=len, reverse=True)
    main_r = set(regs[0])
    target = min((p for p in main_r if SW <= p[0] < 2 * SW), key=lambda p: abs(p[0] - ex) + p[1])
    carve(ex, 2, ex, target[1])
    carve(ex, target[1], target[0], target[1])

    # water too narrow for the sub, cut off from the cave: rock
    regs = sorted(regions(), key=len, reverse=True)
    reach = set()
    for (x, y) in regs[0]:
        for dx in (0, 1, 2):
            for dy in (0, 1):
                reach.add((x + dx, y + dy))
    for y in range(H):
        for x in range(W):
            if g[y][x] == 0 and (x, y) not in reach:
                g[y][x] = 1

    out = [["#" if c else "." for c in row] for row in g]
    # the surface and the air above it, over the shaft
    for x in range(ex - 4, ex + 9):
        out[0][x] = " "
        out[1][x] = "~"
        out[2][x] = "."
    out[2][ex + 1] = "S"

    # prizes: one each in the screens farthest from the entrance
    dist = {}
    q = deque([(ex, 2)])
    dist[(ex, 2)] = 0
    while q:
        p = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = (p[0] + dx, p[1] + dy)
            if nb not in dist and nb in set(regs[0]) | {(ex, 2)} or (nb not in dist and fits(*nb)):
                dist[nb] = dist[p] + 1
                q.append(nb)
    best = {}
    for (x, y), d in dist.items():
        s = (x // SW, y // SH)
        if s == (1, 0) or not fits(x, y) or x % SW in (0, 1, SW - 3, SW - 2, SW - 1):
            continue
        if s not in best or d > best[s][0]:
            best[s] = (d, x + 1, y)
    # (the farthest screens, for a few prizes; spread from the farthest in,
    # for many: a big world has prizes near and far)
    ranked = sorted(best.values(), reverse=True)
    if a.prizes * 2 <= len(ranked):
        picks = [ranked[i * len(ranked) // a.prizes] for i in range(a.prizes)]
    else:
        picks = ranked[:a.prizes]
    for _, x, y in picks:
        out[y][x] = "P"

    head = [f"; The world: {a.cols} x {a.rows} screens of {SW} x {SH} cells. A first draft by",
            f"; tools/makeworld.py --seed {a.seed}; edit it by hand. tools/cave.py builds it.",
            "; # rock  . water  ~ the surface  (space) air  P a prize  S the start"]
    Path(a.out).write_text("\n".join(head + ["".join(r) for r in out]) + "\n")
    print(f"world: {a.cols} x {a.rows} screens, {len(picks)} prizes, seed {a.seed} -> {a.out}")


if __name__ == "__main__":
    main()
