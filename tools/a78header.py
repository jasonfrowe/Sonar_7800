#!/usr/bin/env python3
"""Finish the .a78 header that 7800basic wrote: add what it can't say.

  - the AstroCart math unit: "ACM" at bytes 59-61 (docs/MATHUNIT.md)
  - POKEYs at $0450 (cart type bit 6) and $0440 (bit 10, the AstroCart's
    second), and the v4 audio field (byte 67) = 3, $0440 + $0450 (as Cosmic
    Arc II and Man Yells at Cloud). The music plays on one POKEY too.

usage: a78header.py [--one] IN.a78 [OUT.a78]   (OUT defaults to IN)
  --one: declare only the POKEY at $0450 (to test the one-POKEY fallback)
"""
import sys

one = "--one" in sys.argv
if one:
    sys.argv.remove("--one")
src = sys.argv[1]
dst = sys.argv[2] if len(sys.argv) > 2 else src
h = bytearray(open(src, "rb").read())
assert h[1:10] == b"ATARI7800", "not an .a78 file"
cart = (h[53] << 8) | h[54]
assert cart & 0x0002, "expected SuperGame bank switching"
cart |= 0x0040
if not one:
    cart |= 0x0400
h[53], h[54] = cart >> 8, cart & 0xFF
if h[0] >= 4:
    h[67] = 1 if one else 3
h[59:62] = b"ACM"
open(dst, "wb").write(h)
size = (h[49] << 24) | (h[50] << 16) | (h[51] << 8) | h[52]
pokeys = "$0450" if one else "$0450+$0440"
print(f"{dst}: {size // 1024}K, cart type ${cart:04X}, POKEYs {pokeys}, math unit on")
