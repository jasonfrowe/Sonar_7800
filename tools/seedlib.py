"""The cave a seed makes: the same steps as asm/gen.asm, step for step (the
MathUnit's random generator, a 32-bit xorshift, seeded with the cave's
four digits), so the tools and the tests can see any seed's cave.

  rooms()            caves/rooms.txt: [(mask, entrance, rows)]
  generate(digits)   the cave: the room in each place, the prizes, the air
                     pockets, the start
  world(cave)        it as a world (the characters of caves/world.txt)
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RW, RH = 20, 23                  # a room, in cells
RC, RR = 20, 10                  # the world, in rooms
N, E, S, W = 1, 2, 4, 8
NPRIZES = 40                     # (24-48: one in each block but the entrance's, and
                                 # a second in NPRIZES - 24 of them)
BLOCK_C, BLOCK_R = 4, 2          # a block of rooms (2 x 2 screens): a pocket each,
NBLOCKS = (RC // BLOCK_C) * (RR // BLOCK_R)   # and a prize or two
LOOP_P = 64                      # (of 256) a room's chance of a way east, and south,
                                 # besides the maze's
DEAD_P = 230                     # (of 256) a dead end's chance of a second way out
WARMUP = 32                      # random bytes thrown away after seeding


def rooms(path=ROOT / "caves" / "rooms.txt"):
    out, lines = [], [l for l in path.read_text().splitlines() if not l.startswith(";")]
    i = 0
    while i < len(lines):
        l = lines[i].split(";")[0].split()
        if l and l[0] == "room":
            rows = lines[i + 1:i + 1 + RH]
            if len(rows) != RH or any(len(r) != RW for r in rows):
                raise SystemExit(f"rooms.txt: room {len(out)} isn't {RW} x {RH}")
            out.append((int(l[1]), len(l) > 2 and l[2] == "entrance", rows))
            i += 1 + RH
        else:
            i += 1
    return out


def places(rows):
    """a room's prize place, its air pocket's middle cell, its start"""
    p = a = s = None
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == "p":
                p = (x, y)
            elif c == "a" and a is None:
                a = (x + 1, y)
            elif c == "S":
                s = (x, y)
    return p, a, s


def tables(lib):
    """the rooms for each mask (first, count), and the entrance room for each"""
    first, count, ent = [0] * 16, [0] * 16, [0] * 8
    for i, (mask, entrance, _) in enumerate(lib):
        if entrance:
            if not ent[mask >> 1]:
                ent[mask >> 1] = i
        else:
            if not count[mask]:
                first[mask] = i
            count[mask] += 1
    return first, count, ent


class Rnd:
    """the MathUnit's random byte ($043E): writes shift the seed in"""
    def __init__(self, digits):
        self.x = 0xFF                     # ($FF first: nothing before matters)
        for d in digits:
            self.x = ((self.x << 8) | d) & 0xFFFFFFFF
            if self.x == 0:
                self.x = 1
        for _ in range(WARMUP):
            self.byte()

    def byte(self):
        x = self.x
        x ^= (x << 13) & 0xFFFFFFFF
        x ^= x >> 17
        x ^= (x << 5) & 0xFFFFFFFF
        self.x = x
        return x & 0xFF

    def mod(self, n):
        r = self.byte()
        while r >= n:
            r -= n
        return r


def generate(digits, lib=None):
    lib = lib or rooms()
    first, count, ent = tables(lib)
    rnd = Rnd(digits)
    mask = [0] * (RC * RR)
    # the maze: a random walk; each room it comes to first, the way it came
    # opened (Aldous-Broder: every maze as likely)
    cur = rnd.mod(RC * RR)
    col = cur % RC
    mask[cur] = 0x80
    left = RC * RR - 1
    while left:
        d = rnd.byte() & 3
        if d == 0:
            if cur < RC:
                continue
            nb, back = cur - RC, S
        elif d == 1:
            if col == RC - 1:
                continue
            nb, back = cur + 1, W
        elif d == 2:
            if cur >= RC * (RR - 1):
                continue
            nb, back = cur + RC, N
        else:
            if col == 0:
                continue
            nb, back = cur - 1, E
        if not mask[nb] & 0x80:
            mask[cur] |= (N, E, S, W)[d]
            mask[nb] |= back | 0x80
            left -= 1
        cur = nb
        col = cur % RC
    # more ways through (east, south), so the cave has loops
    for r in range(RC * RR):
        if rnd.byte() < LOOP_P and r % RC != RC - 1:
            mask[r] |= E
            mask[r + 1] |= W
        if rnd.byte() < LOOP_P and r < RC * (RR - 1):
            mask[r] |= S
            mask[r + RC] |= N
    # and most dead ends a second way out (the first way round from a
    # random one that's open and new)
    for r in range(RC * RR):
        m = mask[r] & 15
        if m & (m - 1) or rnd.byte() >= DEAD_P:
            continue
        d0 = rnd.byte() & 3
        for k in range(4):
            d = (d0 + k) & 3
            ok = (r >= RC, r % RC != RC - 1, r < RC * (RR - 1), r % RC != 0)[d]
            if ok and not m & (N, E, S, W)[d]:
                mask[r] |= (N, E, S, W)[d]
                mask[r + (-RC, 1, RC, -1)[d]] |= (S, W, N, E)[d]
                break
    # the entrance, in the top row; then a room for each place
    c0 = rnd.mod(RC)
    rmap = [0] * (RC * RR)
    for r in range(RC * RR):
        m = mask[r] & 15
        if r == c0:
            rmap[r] = ent[m >> 1]
        else:
            rmap[r] = first[m] + rnd.mod(count[m])
    # an air pocket in each block (a room of its 8); a prize in each block
    # but the entrance's, and a second (another of its rooms) in NPRIZES -
    # 24 of them, each as likely
    meta = [places(rows) for _, _, rows in lib]

    def room(k):
        return (br * BLOCK_R + (k >> 2)) * RC + bc * BLOCK_C + (k & 3)
    pockets, prizes = [], []
    for b in range(NBLOCKS):
        bc, br = b % (RC // BLOCK_C), b // (RC // BLOCK_C)
        r = room(rnd.byte() & 7)
        pockets.append((r, meta[rmap[r]][1]))
    need, left, sb = NPRIZES - (NBLOCKS - 1), NBLOCKS - 1, c0 // BLOCK_C
    for b in range(NBLOCKS):
        if b == sb:
            continue
        bc, br = b % (RC // BLOCK_C), b // (RC // BLOCK_C)
        k = rnd.byte() & 7
        r = room(k)
        prizes.append((r, meta[rmap[r]][0]))
        if rnd.mod(left) < need:
            r = room(k ^ (1 + rnd.mod(7)))
            prizes.append((r, meta[rmap[r]][0]))
            need -= 1
        left -= 1
    return {"mask": mask, "rmap": rmap, "start": (c0, meta[rmap[c0]][2]),
            "pockets": pockets, "prizes": prizes, "lib": lib}


def cell(r, xy):
    """room r's cell (x, y) as a world cell"""
    return (r % RC) * RW + xy[0], (r // RC) * RH + xy[1]


def world(cave):
    lib = cave["lib"]
    g = [[""] * (RC * RW) for _ in range(RR * RH)]
    for r, i in enumerate(cave["rmap"]):
        for y, row in enumerate(lib[i][2]):
            for x, c in enumerate(row):
                g[(r // RC) * RH + y][(r % RC) * RW + x] = "." if c in "paS" else c
    for r, (x, y) in cave["pockets"]:
        wx, wy = cell(r, (x, y))
        for d in (-1, 0, 1):
            g[wy][wx + d] = "A"
    for r, xy in cave["prizes"]:
        wx, wy = cell(r, xy)
        g[wy][wx] = "P"
    c0, s = cave["start"]
    wx, wy = cell(c0, s)
    g[wy][wx] = "S"
    return ["".join(r) for r in g]


PRIZE, SURFACE, SOLID, POCKET = 80, 87, 88, 92
T_, R_, B_, L_ = 1, 2, 4, 8


def codes(rows, wet):
    """each cell's tile code at level 0 (tools/gfx.py's shapes), the rock's
    outline from wet(x, y) of its neighbours"""
    out = []
    for y, r in enumerate(rows):
        o = []
        for x, c in enumerate(r):
            if c == "P":
                o.append(PRIZE)
            elif c == "~":
                o.append(SURFACE)
            elif c == "A":
                o.append(POCKET)
            elif c == " ":
                o.append(SOLID)
            elif c == "#":
                sides = ((T_ if wet(x, y - 1) else 0) | (R_ if wet(x + 1, y) else 0)
                         | (B_ if wet(x, y + 1) else 0) | (L_ if wet(x - 1, y) else 0))
                if sides:
                    o.append(sides * 4)
                else:
                    corner = next((s for s, (dx, dy) in zip((16, 17, 18, 19), ((1, -1), (1, 1), (-1, 1), (-1, -1)))
                                   if wet(x + dx, y + dy)), None)
                    o.append(corner * 4 if corner else SOLID)
            else:
                o.append(0)
        out.append(o)
    return out


def room_codes(rows):
    """a room's codes on its own: off its edge, the next room's cell is
    taken to be its own edge cell there (rock but the openings, which
    rooms that join agree on)"""
    def wet(x, y):
        return rows[min(max(y, 0), RH - 1)][min(max(x, 0), RW - 1)] in ".~PSApa"
    return codes(rows, wet)
