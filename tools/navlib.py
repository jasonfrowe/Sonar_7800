"""The hunter's paths through a room (tools/cave.py builds them into the
rooms; asm/hunter.asm walks them), Pac-Man style: from each opening's
mouth to the room's hub, a few waypoints. The hunter steps a cell at a time
toward its next point by one rule (hunter.asm's hu_step, step for step):

  the longer way first (x when |dx| >= |dy|); blocked, the other way, if
  it has one to go; both blocked: stuck

and each leg between waypoints is checked to get there by that rule, both
ways, so on its paths it never sticks. The same rule is its sight: it sees
the sub when that walk from it reaches the sub (so what it sees, it can get
to).
"""

from __future__ import annotations

from collections import deque

RW, RH = 20, 23
N, E, S, W = 1, 2, 4, 8
MOUTH = {N: (9, 0), E: (RW - 1, 11), S: (9, RH - 1), W: (0, 11)}
OPEN = ".~pa S"     # (the room's characters the hunter swims through: not rock or air)


def walkable(rows, x, y):
    return 0 <= x < RW and 0 <= y < RH and rows[y][x] in ".~paS"


def step(free, p, t):
    """one step from p toward t by the rule: the new cell, or None (stuck)"""
    (px, py), (tx, ty) = p, t
    dx, dy = tx - px, ty - py
    sx = (dx > 0) - (dx < 0)
    sy = (dy > 0) - (dy < 0)
    if abs(dx) >= abs(dy):
        first, second = (px + sx, py), ((px, py + sy) if dy else None)
    else:
        first, second = (px, py + sy), ((px + sx, py) if dx else None)
    if free(*first):
        return first
    if second and free(*second):
        return second
    return None


def reaches(free, a, b, limit=200):
    p = a
    for _ in range(limit):
        if p == b:
            return True
        p = step(free, p, b)
        if p is None:
            return False
    return p == b


def bfs(rows, src):
    d, prev, q = {src: 0}, {src: None}, deque([src])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if n not in d and walkable(rows, *n):
                d[n] = d[(x, y)] + 1
                prev[n] = (x, y)
                q.append(n)
    return d, prev


def pull(free, cells):
    """the cells of a path (far end first, hub last) to waypoints: the
    farthest cell each leg gets to both ways (the first cell not among
    them)"""
    pts, i = [], 0
    while i < len(cells) - 1:
        j = len(cells) - 1
        while j > i + 1 and not (reaches(free, cells[i], cells[j]) and reaches(free, cells[j], cells[i])):
            j -= 1
        pts.append(cells[j])
        i = j
    return pts


def leg_cells(free, seq):
    """every cell the hunter passes along seq, both ways"""
    out = set(seq)
    for a, c in zip(seq, seq[1:]):
        for s_, t in ((a, c), (c, a)):
            p = s_
            while p != t:
                p = step(free, p, t)
                out.add(p)
    return out


def seen_from(free, cells, water, reach=40):
    """the water the hunter sees from any of cells (its walk gets there)"""
    out = set()
    for c in water:
        for n in cells:
            if abs(c[0] - n[0]) + abs(c[1] - n[1]) <= reach and reaches(free, n, c, reach + 2):
                out.add(c)
                break
    return out


LOOKOUTS = 3       # at most, a room
COVER = 1.0        # all of the room seen (from its paths and lookouts)


def nav(rows, mask):
    """the hub (the room's middle: the water whose farthest is nearest), for
    each opening the waypoints from its mouth to the hub (not the mouth; the
    hub the last), and lookouts: up to LOOKOUTS more paths from the hub (each
    its far end first, the hub the last) so its paths see the room"""
    free = lambda x, y: walkable(rows, x, y)
    d0, _ = bfs(rows, MOUTH[next(b for b in (N, E, S, W) if mask & b)])
    water = sorted(d0)
    ecc = {}
    for c in water:
        d, _ = bfs(rows, c)
        ecc[c] = max(d.values())
    hub = min(water, key=lambda c: (ecc[c], c))
    _, prev = bfs(rows, hub)

    def cells_to_hub(c):
        out = []
        while c is not None:
            out.append(c)
            c = prev[c]
        return out
    paths = {}
    net = {hub}
    for b in (N, E, S, W):
        if mask & b:
            cells = cells_to_hub(MOUTH[b])
            paths[b] = pull(free, cells)
            net |= leg_cells(free, [MOUTH[b]] + paths[b])
    seen = seen_from(free, net, water)
    looks = []
    while len(looks) < LOOKOUTS and len(seen) < COVER * len(water):
        best = None
        for c in water:
            if c in seen:
                continue
            pts = [c] + pull(free, cells_to_hub(c))
            gain = seen_from(free, leg_cells(free, pts), [w for w in water if w not in seen])
            if best is None or len(gain) > len(best[1]):
                best = (pts, gain)
        if not best or not best[1]:
            break
        looks.append(best[0])
        seen |= best[1]
    return hub, paths, looks, len(seen) / len(water)


