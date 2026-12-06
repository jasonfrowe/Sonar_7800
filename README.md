# Sonar 7800

A game for the Atari 7800 and the
[AstroCart V4](https://github.com/jasonfrowe/Atari_AstroCart_v4)'s math unit
(an FPGA cart with a fixed-point and CORDIC co-processor). A small
submarine in a pitch-black underwater cave. The map is invisible: press
fire and a sonar ping casts rays outward, and the walls they hit glow for a
moment and fade. Things move in the dark, and you only know them by the
echo. Every ping is a noise, and noises draw them in.

**[▶ Play it in your browser](https://jasonfrowe.github.io/Sonar_7800/)**
(keyboard or gamepad: the arrows, [Z] and [X]), from the main branch as it
grows. It runs in [js7800_astrocart](https://github.com/jasonfrowe/js7800_astrocart),
an Atari 7800 emulator with the AstroCart's math unit.

**[The manual](docs/manual/Sonar_Manual_5x7.pdf)** (a 5 x 7 inch booklet).

**Status:** prototype. Dive from the surface into a world of 10 x 10
interconnected caves (a new cave each dive, or one of 10,000 chosen by
number on the title), find the 40 prizes and bring them back up before the
air runs out (air pockets, hidden in the dark, refill it on the way). Button 1 pings: the ring lights the walls and shows the gold
prizes, but a red sub prowling the caves hears it, roughly, and comes to
search; its own pings find you if their rays reach you, and then it comes,
but you're faster. Out of its pings' line, it gives up; silent, it's only
exploring. Button 2 drops a decoy that pings in your place: the hunter
always goes for it (and is destroyed when it reaches it).
No weapons: just choices. The music builds as you go deeper and when
you've been found. See [docs/DESIGN.md](docs/DESIGN.md).

## Why the math unit

Each ping is 64 rays turned out from the sub by the trig block, a
divide for where each ray meets a wall, and a length for how late its echo
comes back (a POKEY ping that lands later for distant walls). The hunters
find you with atan2. The 7800 only draws dots and a few sprites; the
arithmetic is what it couldn't do alone. See
[docs/MATHUNIT.md](docs/MATHUNIT.md), a copy of the AstroCart's
[definition](https://github.com/jasonfrowe/Atari_AstroCart_v4/blob/main/docs/MATHUNIT.md).

## Building

Needs [wasmtime](https://wasmtime.dev) (7800basic is vendored in
`tools/7800basic` as WebAssembly) and Python 3 (standard library only):

```sh
tools/build.sh      # -> build/sonar.a78 (math unit header set)
tools/test_ping.sh  # a bot pings in the cave, headless (the a7800 fork)
tools/test_world.sh # through a passage, a prize picked up and returned
tools/test_hunter.sh # the hunter: its paths, searching near your pings, its pings finding you, decoys, the chase, giving up
tools/test_sweep.sh  # no input: the hunter roams, pinging, and finds the sub
tools/test_silent.sh # the sub silent at the start, six caves: it may stay hidden; never in rock
tools/seedworld.py 0427   # cave 0427 as text (--check N: N caves checked)
tools/rooms.py      # a new room library, caves/rooms.txt (to edit by hand)
tools/play.sh       # run it in the a7800 fork
tools/make_manual.py [--shots]  # the manual's images (--shots: the screenshots again) and its PDF
```

`tools/play.sh` runs `~/Software/a7800/mame64` (set `A7800` for another
path): the [a7800 fork](https://github.com/jasonfrowe/a7800)'s `cordic`
branch has the math unit and its trig block.

| Path | |
|---|---|
| `src/sonar.bas` | The game (7800basic): the title, the main loop, the sounds |
| `src/asm/sonar.asm` | The screen's tile map and loader, the sub, the ping's rays, the fade, the prizes, the status line |
| `src/asm/hunter.asm` | The hunter, Pac-Man style: along its paths room to room, straight for the sub when it sees it; its sonar, the engine's glow |
| `src/asm/nav.asm` | The world's cells from the rooms, the hunter's paths (each room's), the search over the rooms |
| `src/asm/decoy.asm` | Decoys: dropped, they ping from where they lie, then they're spent |
| `src/asm/gen.asm` | The cave a seed makes: a maze of rooms, the prizes, the air pockets, the start |
| `src/asm/screen.asm` | The ping's rays, a frame's work (the fade, the prizes, the air), the status line (bank 7) |
| `src/asm/title.asm` | The title's ping ring, best dive and the cave's number (the stick chooses it) |
| `src/asm/sound.asm` | The POKEY music player (from Man Yells at Cloud and Cosmic Arc II), in bank 7 |
| `src/gen/music.asm` | The songs, made by `tools/music.py` (`tools/musicgen`): the theme, the dive, the hunt |
| `tools/a78header.py` | Finishes the header: the math unit, two POKEYs |
| `src/gfx/` | Graphics, made by `tools/gfx.py` (committed) |
| `src/gen/world*.asm` | The rooms, made by `tools/cave.py`: the tables (bank 8), the rooms (banks 1-6) |
| `caves/rooms.txt` | The room library, drawn as text: 202 rooms of 20 x 23, by their openings |
| `tools/rooms.py` | Makes the room library (seeded caves, the openings tunnelled through) |
| `tools/navlib.py` | The hunter's paths through a room (its step rule, the hub, the waypoints, the lookouts) |
| `tools/seedlib.py`, `tools/seedworld.py` | The cave a seed makes, as `gen.asm` makes it: for the tests, a look, and a check of many seeds |
| `tools/gfx.py` | The tiles (wall outlines at 4 brightness levels, a prize, the surface), the subs, the title's logo, the status line's icons (in the font), drawn in code |
| `tools/cave.py` | The room library to its tiles and tables |
| `tools/test_ping.sh`, `tools/emu/pingtest.lua` | Headless test: dive, ping, move, ping |
| `tools/test_world.sh`, `tools/emu/worldtest.lua` | Headless test: a prize picked up and returned; every passage between screens, both ways |
| `tools/test_hunter.sh`, `tools/emu/huntertest.lua` | Headless test: the hunter on its paths, searching near the sub's pings (never moved by them), its pings finding the sub in a line of water, drawn by a decoy (in the chase too), its bearing, the chase (slower than the sub), where it saw the sub last, giving up, the catch; never in rock |
| `tools/test_silent.sh`, `tools/emu/silenttest.lua` | Headless test: a silent sub at the start, six caves, the air's 10 minutes: caught or not, the hunter never in rock, never a jump |
| `tools/test_sweep.sh`, `tools/emu/sweeptest.lua` | Headless test: a silent dive, and the hunter's sonar finds the sub |
| `docs/DESIGN.md` | The design: the idea, open questions, the prototype |
| `docs/manual/` | The manual: `manual.html` (a 5 x 7 inch booklet), its images (`img/`) and its PDF |
| `tools/make_manual.py`, `tools/emu/manualshots.lua` | The manual's screenshots (headless, cave 0427), its images and its PDF (Google Chrome prints it) |
| `docs/MATHUNIT.md` | The AstroCart math unit (version 2), for reference |
| `tools/build.sh`, `tools/play.sh` | Build and run |
| `tools/7800basic/` | 7800basic (Mike Saarna), vendored |
| `web/game.json`, `.github/workflows/web.yml` | The browser player on GitHub Pages (js7800_astrocart's shared workflow) |

## Hardware

- Atari 7800, joystick
- The AstroCart V4 with its math unit (version 2, with the trig block),
  as a 128K SuperGame cart with 16K of RAM at $4000 and two POKEYs
  ($0450, $0440; the music plays on one too)
- Tested in the a7800 fork; real hardware to come

## Related projects

- [Spacewar_7800](https://github.com/jasonfrowe/Spacewar_7800): the math unit's gravity and rotation
- [Super_Mega_Pinball_7800](https://github.com/jasonfrowe/Super_Mega_Pinball_7800): physics on the math unit
- [Atari_AstroCart_v4](https://github.com/jasonfrowe/Atari_AstroCart_v4): the cart and its math unit
- [js7800_astrocart](https://github.com/jasonfrowe/js7800_astrocart): an Atari 7800 emulator for the browser, with the AstroCart's math unit
- [a7800 fork](https://github.com/jasonfrowe/a7800): headless emulation and scripted testing

## License

GPL-3.0, as for the other projects in the series. See [LICENSE](LICENSE).
