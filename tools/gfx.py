#!/usr/bin/env python3
"""Sonar's graphics, drawn in code: writes src/gfx/*.png (320A: palette index
1 is the ink, 0 the background). Standard library only, so the build needs
nothing installed.

  tiles.png   the cave's wall tiles, one 8x8 glyph each: code = shape * 4 +
              level (docs/DESIGN.md). Shape 0 is water (blank); 1-15 a rock
              cell's sides that face water (1 top, 2 right, 4 bottom, 8
              left), with rounded corners where two such sides meet; 16-19
              rock touching water only at a corner (top-right, bottom-right,
              bottom-left, top-left); 20 a prize (blank: prizes are
              sprites, gem.png); 21 the surface (always lit); 22 solid rock
              or air (never drawn); 23 an air pocket (air trapped under
              the rock: a rippled line, bubbles over it). Level 3 a thick
              solid outline, 2 a dotted one, 1 a sparse speckle, 0 nothing.
  sub_r.png   the submarine, facing right (16x8): its bow rounded, the
              tower forward, the fins and the propeller at the stern
  sub_l.png   and left
  hunter_r.png the hunter: another sub (red, a taller tower and a pointed
              bow), facing right (16x8)
  hunter_l.png and left
  gem.png     a prize, as a ping finds it (8x8, its own colour)
  decoy.png   a decoy (8x8)
  pip.png     a dot of the hunter's bearing (8x8)
  menufont.png the font (ASCII, a glyph each): its glyphs 1-7 drawn here,
              the status line's icons (ICONS: held, home, decoys, the
              sector, air, and the air gauge's full and empty blocks)
  logoNN.png  the title's logo, SONAR, 256 x 40 (scanlines through it, like
              a sonar scope), cut into 40 pieces of 32 x 8 (8 across, 5
              down: NN = row * 8 + column)
"""

from __future__ import annotations

import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GFX = ROOT / "src" / "gfx"

T, R, B, L = 1, 2, 4, 8
NSHAPES = 24          # 0 water, 1-15 sides, 16-19 inner corners, 20 a prize,
                      # 21 the surface, 22 rock (blank)


def png(path, rows):
    """rows of 0/1 pixels to a 1-bit palette PNG (0 black, 1 green: the ink)"""
    h, w = len(rows), len(rows[0])
    raw = b""
    for r in rows:
        bits = "".join(str(p) for p in r) + "0" * (-w % 8)
        raw += b"\0" + bytes(int(bits[i:i + 8], 2) for i in range(0, len(bits), 8))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    data = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 1, 3, 0, 0, 0))
            + chunk(b"PLTE", bytes([0, 0, 0, 0, 255, 0])) + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b""))
    path.write_bytes(data)


def rock_mask(shape):
    """8x8: 1 where the cell is rock (water at rounded corners), and which
    sides outside the cell are water"""
    m = [[1] * 8 for _ in range(8)]
    if 1 <= shape <= 15:
        water = shape
        r = 5.5
        for (s1, s2, cx, cy) in ((T, L, r, r), (T, R, 7 - r, r), (B, R, 7 - r, 7 - r), (B, L, r, 7 - r)):
            if water & s1 and water & s2:
                for y in range(8):
                    for x in range(8):
                        inx = x < cx if cx == r else x > cx
                        iny = y < cy if cy == r else y > cy
                        if inx and iny and (x - cx) ** 2 + (y - cy) ** 2 > r * r:
                            m[y][x] = 0
    else:
        water = 0
        # an inner corner: a small bite of water at that corner
        cx, cy = {16: (7.5, -0.5), 17: (7.5, 7.5), 18: (-0.5, 7.5), 19: (-0.5, -0.5)}[shape]
        for y in range(8):
            for x in range(8):
                if (x - cx) ** 2 + (y - cy) ** 2 < 2.6 ** 2:
                    m[y][x] = 0
    return m, water


def outline(shape):
    """the outline (1 pixel) and the thick outline (2) of a rock shape"""
    m, water = rock_mask(shape)

    def wet(x, y):
        if 0 <= x < 8 and 0 <= y < 8:
            return not m[y][x]
        return bool((y < 0 and water & T) or (x > 7 and water & R) or (y > 7 and water & B) or (x < 0 and water & L))
    near = {(x, y) for y in range(8) for x in range(8)
            if m[y][x] and any(wet(x + dx, y + dy) for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)))}
    thick = set(near) | {(x + dx, y + dy) for (x, y) in near for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0))
                         if 0 <= x + dx < 8 and 0 <= y + dy < 8 and m[y + dy][x + dx]}
    return near, thick


def beacon(level):
    """a prize: a diamond that grows with the level"""
    px = set()
    size = {1: 0, 2: 1, 3: 3}[level]
    for y in range(8):
        for x in range(8):
            d = abs(x - 3.5) + abs(y - 3.5)
            if (level == 1 and d < 1.1) or (level > 1 and abs(d - size - 0.5) < 0.6) or (level == 3 and d < 1.1):
                px.add((x, y))
    return px


def glyph(shape, level):
    g = [[0] * 8 for _ in range(8)]
    if shape in (0, 20, 22) or (level == 0 and shape != 21):
        return g
    if shape == 21:
        # the surface: a wave along the cell's top (any level: it's daylight)
        px = {(x, 1 + (0 if x % 8 in (2, 3, 4) else 1 if x % 8 in (1, 5) else 2)) for x in range(8)}
    elif shape == 20:
        px = beacon(level)
    elif shape == 23:
        # an air pocket: the rippled line where the air meets the water,
        # bubbles in the air above it
        line = {(x, 5 + (x % 4 == 1) - (x % 4 == 3)) for x in range(8)}
        bubbles = {(1, 1), (5, 2), (3, 3)}
        if level == 3:
            px = line | {(x, y + 1) for (x, y) in line} | bubbles
        elif level == 2:
            px = {p for p in line if p[0] % 2 == 0} | bubbles
        else:
            px = {p for p in line if p[0] % 4 == 0} | {(5, 2)}
    else:
        near, thick = outline(shape)
        if level == 3:
            px = thick
        elif level == 2:
            px = {(x, y) for (x, y) in near if (x + y) % 2 == 0}
        else:
            px = {(x, y) for (x, y) in near if (x + 2 * y) % 4 == 0}
        # (a small shape the pattern misses: every other pixel of it)
        if not px:
            px = set(sorted(near)[::2 if level == 2 else 4])
    for (x, y) in px:
        g[y][x] = 1
    return g


SUB = [
    "........##......",
    "........###.....",
    "#..############.",
    "##.#############",
    "################",
    "##.############.",
    "#...##########..",
    "................",
]

GEM = [
    "...##...",
    "..####..",
    ".##.###.",
    "########",
    ".######.",
    "..####..",
    "...##...",
    "........",
]

PIP = [
    "........",
    "........",
    "...##...",
    "..####..",
    "...##...",
    "........",
    "........",
    "........",
]

DECOY = [
    "........",
    "..####..",
    ".#....#.",
    ".#.##.#.",
    ".#.##.#.",
    ".#....#.",
    "..####..",
    "........",
]


HUNTER = [
    ".......###......",
    ".......####.....",
    "#.....######....",
    "##.############.",
    "################",
    "##.#############",
    "#..###########..",
    "................",
]


# the logo's letters, 11 x 10 (each square 4 x 4 pixels): S O N A R
LOGO_LETTERS = {
    "S": ["..#######..", ".#########.", "###.....##.", "###........", ".########..",
          "..########.", "........###", ".##.....###", ".#########.", "..#######.."],
    "O": ["..#######..", ".#########.", "###.....###", "###.....###", "###.....###",
          "###.....###", "###.....###", "###.....###", ".#########.", "..#######.."],
    "A": ["...#####...", "..#######..", ".###...###.", "###.....###", "###.....###",
          "###########", "###########", "###.....###", "###.....###", "###.....###"],
    "R": ["#########..", "##########.", "###.....###", "###.....###", "##########.",
          "#########..", "###...###..", "###....###.", "###.....###", "###.....###"],
}


def logo_letter_n():
    rows = []
    for r in range(10):
        row = ["."] * 11
        for c in (0, 1, 2, 8, 9, 10):
            row[c] = "#"
        d = 2 + round(r * 0.62)
        for c in range(d, min(d + 3, 11)):
            row[c] = "#"
        rows.append("".join(row))
    return rows


def logo():
    """SONAR, 256 x 40: the letters 44 wide with 8 between, a scanline gap
    every fourth row"""
    letters = dict(LOGO_LETTERS, N=logo_letter_n())
    img = [[0] * 256 for _ in range(40)]
    x0 = (256 - (5 * 44 + 4 * 8)) // 2
    for k, ch in enumerate("SONAR"):
        for r, row in enumerate(letters[ch]):
            for c, v in enumerate(row):
                if v == "#":
                    for dy in range(4):
                        for dx in range(4):
                            img[r * 4 + dy][x0 + k * 52 + c * 4 + dx] = 1
    for y in range(3, 40, 4):
        img[y] = [0] * 256
    return img


# the status line's icons: the font's glyphs 1-7 (sonar.asm's CH_ names)
ICONS = [
    [   # 1 held: a prize
        "...##...",
        "..####..",
        ".##.###.",
        "########",
        ".######.",
        "..####..",
        "...##...",
        "........",
    ],
    [   # 2 home: up to the surface
        "...#....",
        "..###...",
        ".#####..",
        "...#....",
        "...#....",
        "........",
        ".#...#..",
        "#.#.#.#.",
    ],
    [   # 3 decoys
        "........",
        "..####..",
        ".#....#.",
        ".#.##.#.",
        ".#.##.#.",
        ".#....#.",
        "..####..",
        "........",
    ],
    [   # 4 the sector: a compass rose
        "...#....",
        "...#....",
        "..###...",
        "###.###.",
        "..###...",
        "...#....",
        "...#....",
        "........",
    ],
    [   # 5 air: bubbles
        "......#.",
        ".....#.#",
        "......#.",
        "..##....",
        ".#..#...",
        ".#..#...",
        "..##....",
        "........",
    ],
    [   # 6 the air gauge: a full block
        "........",
        "######..",
        "######..",
        "######..",
        "######..",
        "######..",
        "######..",
        "........",
    ],
    [   # 7 and an empty one
        "........",
        "######..",
        "#....#..",
        "#....#..",
        "#....#..",
        "#....#..",
        "######..",
        "........",
    ],
]


def font():
    """the font (menufont.png, a 1-bit PNG, ink 1): ICONS into glyphs 1-7"""
    d = (GFX / "menufont.png").read_bytes()
    i, idat = 8, b""
    while i < len(d):
        n = struct.unpack(">I", d[i:i + 4])[0]
        t, c = d[i + 4:i + 8], d[i + 8:i + 8 + n]
        if t == b"IHDR":
            w, h, depth, ctype = struct.unpack(">IIBB", c[:10])
            assert depth == 1 and ctype == 3
        elif t == b"IDAT":
            idat += c
        i += 12 + n
    raw, stride = zlib.decompress(idat), (w + 7) // 8
    rows = []
    for y in range(h):
        line = raw[y * (stride + 1):(y + 1) * (stride + 1)]
        assert line[0] == 0, "menufont.png: a filtered row"
        rows.append([(line[1 + x // 8] >> (7 - x % 8)) & 1 for x in range(w)])
    for k, art in enumerate(ICONS, 1):
        for y in range(8):
            for x in range(8):
                rows[y][k * 8 + x] = 1 if art[y][x] == "#" else 0
    png(GFX / "menufont.png", rows)


def main():
    GFX.mkdir(parents=True, exist_ok=True)
    gl = [glyph(s, lv) for s in range(NSHAPES) for lv in range(4)]
    rows = [[p for g in gl for p in g[y]] for y in range(8)]
    png(GFX / "tiles.png", rows)
    sub = [[1 if c == "#" else 0 for c in r] for r in SUB]
    png(GFX / "sub_r.png", sub)
    png(GFX / "sub_l.png", [list(reversed(r)) for r in sub])
    for name, art in (("gem", GEM), ("decoy", DECOY), ("pip", PIP)):
        png(GFX / f"{name}.png", [[1 if c == "#" else 0 for c in r] for r in art])
    img = logo()
    for row in range(5):
        for col in range(8):
            png(GFX / f"logo{row * 8 + col:02d}.png", [r[col * 32:(col + 1) * 32] for r in img[row * 8:(row + 1) * 8]])
    hunter = [[1 if c == "#" else 0 for c in r] for r in HUNTER]
    png(GFX / "hunter_r.png", hunter)
    png(GFX / "hunter_l.png", [list(reversed(r)) for r in hunter])
    font()
    print(f"gfx: {len(gl)} tiles, the sub, the hunter, a gem, a decoy, the font's icons")


if __name__ == "__main__":
    main()
