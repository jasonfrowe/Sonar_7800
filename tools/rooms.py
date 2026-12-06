#!/usr/bin/env python3
"""The room library (caves/rooms.txt): the pieces a seed builds a cave from
(tools/seedlib.py, asm/gen.asm). A room is half a screen, 20 x 23 cells;
the world is a grid of them, 20 across and 10 down. Its border is rock but
for openings at fixed places, so rooms that agree on an opening join up:

  north and south  columns 7-12 (6 wide)
  east and west    rows 8-14 (7 tall)

Each pattern of openings (N 1, E 2, S 4, W 8: masks 1-15) has VARIANTS
rooms, seeded cellular-automaton caves with the openings tunnelled to the
middle, kept to one cave the sub fits through. An entrance room (masks
with E, S or W, one each) has the surface shaft through its top instead
of a north opening. Each room has a prize's place (p: water, far in from
the openings) and an air pocket's (aaa: water under rock, water below).

  tools/rooms.py [--variants 13] [--seed 7800]

The characters (tools/cave.py reads them):
  #  rock    .  water    ~  the surface    (space)  air above it
  p  the prize's place (water)    a  the air pocket's place (water)
  S  the sub's start (an entrance room's: water)
"""

from __future__ import annotations

import argparse
import random
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RW, RH = 20, 23
N, E, S, W = 1, 2, 4, 8
NS_COLS = range(7, 13)
EW_ROWS = range(8, 15)
SHAFT = range(6, 14)               # an entrance room's surface
START = (9, 2)                     # and the sub's start in it


def fits(g, x, y):
    """the sub (2 cells wide, 1 tall) fits here: a 3 x 2 block of water"""
    return all(0 <= x + dx < RW and 0 <= y + dy < RH and g[y + dy][x + dx] != "#"
               for dx in (0, 1, 2) for dy in (0, 1))


def room(rng, mask, entrance):
    for _ in range(200):
        g = make(rng, mask, entrance)
        if g:
            return g
    raise SystemExit(f"rooms.py: no room for mask {mask}")


def make(rng, mask, entrance):
    g = [["#"] * RW for _ in range(RH)]
    for y in range(1, RH - 1):
        for x in range(1, RW - 1):
            g[y][x] = "#" if rng.random() < 0.41 else "."
    for _ in range(4):
        n = [r[:] for r in g]
        for y in range(1, RH - 1):
            for x in range(1, RW - 1):
                c = sum(g[y + dy][x + dx] == "#" for dy in (-1, 0, 1) for dx in (-1, 0, 1))
                n[y][x] = "#" if c >= 5 else "."
        g = n

    def dig(x, y):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1, 2):
                if 1 <= x + dx < RW - 1 and 1 <= y + dy < RH - 1:
                    g[y + dy][x + dx] = "."

    def tunnel(x, y, x1, y1):
        while (x, y) != (x1, y1):
            dig(x, y)
            r = rng.random()
            if r < 0.6:
                if x != x1 and (y == y1 or rng.random() < 0.5):
                    x += 1 if x1 > x else -1
                elif y != y1:
                    y += 1 if y1 > y else -1
            elif r < 0.8 and 3 <= x <= RW - 5:
                x += rng.choice((-1, 1))
            elif 3 <= y <= RH - 4:
                y += rng.choice((-1, 1))
        dig(x, y)

    hub = (rng.randint(6, 12), rng.randint(7, 15))
    ends = []
    if mask & N or entrance:
        ends.append((9, 2))
    if mask & S:
        ends.append((9, RH - 3))
    if mask & E:
        ends.append((RW - 4, 11))
    if mask & W:
        ends.append((2, 11))
    for x, y in ends:
        tunnel(x, y, *hub)
    # the border: rock, but the openings
    for x in range(RW):
        g[0][x] = g[RH - 1][x] = "#"
    for y in range(RH):
        g[y][0] = g[y][RW - 1] = "#"
    def openings():
        for x in NS_COLS:
            if mask & N:
                g[0][x] = g[1][x] = "."
            if mask & S:
                g[RH - 1][x] = g[RH - 2][x] = "."
        for y in EW_ROWS:
            if mask & E:
                g[y][RW - 1] = g[y][RW - 2] = "."
            if mask & W:
                g[y][0] = g[y][1] = "."
    for x in NS_COLS:
        if mask & N:
            g[0][x] = g[1][x] = "."
        if mask & S:
            g[RH - 1][x] = g[RH - 2][x] = "."
    for y in EW_ROWS:
        if mask & E:
            g[y][RW - 1] = g[y][RW - 2] = "."
        if mask & W:
            g[y][0] = g[y][1] = "."
    if entrance:
        for x in range(SHAFT[0] - 1, SHAFT[-1] + 2):
            g[1][x] = g[2][x] = "#"
        for x in SHAFT:
            g[0][x] = " "
            g[1][x] = "~"
            g[2][x] = "."
            g[3][x] = "."

    # one cave: where the sub fits, from the first opening; every opening
    # reached, and the water it can't reach rock
    starts = {(9, 0) if mask & N else None, (9, 1) if entrance else None,
              (8, RH - 2) if mask & S else None, (RW - 3, 10) if mask & E else None,
              (0, 10) if mask & W else None} - {None}
    starts = sorted(starts)
    if not all(fits(g, *p) for p in starts):
        return None
    seen = {starts[0]}
    q = deque([starts[0]])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = (x + dx, y + dy)
            if nb not in seen and fits(g, *nb):
                seen.add(nb)
                q.append(nb)
    if not all(p in seen for p in starts):
        return None
    reach = {(x + dx, y + dy) for x, y in seen for dx in (0, 1, 2) for dy in (0, 1)}
    for y in range(RH):
        for x in range(RW):
            if g[y][x] == "." and (x, y) not in reach:
                g[y][x] = "#"
    openings()
    if entrance:
        g[START[1]][START[0]] = "S"

    # the prize's place: where the sub fits, far in from the openings
    dist = {p: 0 for p in starts}
    q = deque(starts)
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = (x + dx, y + dy)
            if nb in seen and nb not in dist:
                dist[nb] = dist[(x, y)] + 1
                q.append(nb)
    inner = [p for p in dist if 2 <= p[0] <= RW - 5 and 2 <= p[1] <= RH - 4]
    if not inner:
        return None
    far = sorted(inner, key=lambda p: dist[p], reverse=True)[:max(1, len(inner) // 4)]
    px, py = rng.choice(far)
    px += 1
    # the air pocket's place: three cells along a ceiling, water under them,
    # away from the prize
    sites = [(x, y) for y in range(3, RH - 3) for x in range(3, RW - 4)
             if all(g[y][x + d] == "." and g[y - 1][x + d] == "#" and g[y + 1][x + d] == "."
                    for d in (-1, 0, 1)) and abs(x - px) + abs(y - py) > 4]
    if not sites:
        return None
    ax, ay = rng.choice(sites)
    for d in (-1, 0, 1):
        g[ay][ax + d] = "a"
    g[py][px] = "p"
    return g


def names(mask, entrance):
    s = " ".join(n for b, n in ((N, "N"), (E, "E"), (S, "S"), (W, "W")) if mask & b)
    return ("entrance " + s) if entrance else s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--variants", type=int, default=13)
    ap.add_argument("--seed", type=int, default=7800)
    ap.add_argument("--out", default=str(ROOT / "caves" / "rooms.txt"))
    a = ap.parse_args()
    rng = random.Random(a.seed)
    out = [f"; The room library: tools/rooms.py --variants {a.variants} --seed {a.seed}; edit by hand.",
           "; tools/cave.py builds it. Each room: a line 'room <mask>' (N 1, E 2, S 4, W 8;",
           "; 'entrance' for the surface's), then 23 rows of 20.",
           "; # rock  . water  ~ the surface  (space) air  p the prize's place  a the air",
           "; pocket's (3 cells)  S the start", ""]
    count = 0
    for mask in range(1, 16):
        for v in range(a.variants):
            out.append(f"room {mask}   ; {names(mask, False)}, variant {v}")
            out += ["".join(r) for r in room(rng, mask, False)]
            out.append("")
            count += 1
    for m in range(1, 8):
        mask = m << 1
        out.append(f"room {mask} entrance   ; {names(mask, True)}")
        out += ["".join(r) for r in room(rng, mask, True)]
        out.append("")
        count += 1
    Path(a.out).write_text("\n".join(out))
    print(f"rooms: {count} -> {a.out}")


if __name__ == "__main__":
    main()
