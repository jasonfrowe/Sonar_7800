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

**Status:** prototype. Dive from the surface into a world of 10 x 10
interconnected caves, find the 20 prizes and bring them back up before the
air runs out (air pockets, hidden in the dark, refill it on the way). Button 1 pings: the ring lights the walls and shows the gold
prizes, but a red sub hunting by sound hears it, and comes (chasing, or
creeping in to wait in ambush). Not pinging, you'll be found by its own
pings as it roams the caves; then it tracks your engine (the stick), so
drift silent to lose it. Button 2 drops a decoy that pings in your place.
No weapons: just choices. The music builds as you go deeper and when
you've been heard. See [docs/DESIGN.md](docs/DESIGN.md).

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
tools/test_hunter.sh # the hunter: far, wandering, decoys, ambush, its sonar, caught
tools/test_sweep.sh  # no input: the hunter roams, pinging, and finds the sub
tools/makeworld.py  # a new draft of caves/world.txt (--seed N), to edit by hand
tools/play.sh       # run it in the a7800 fork
```

`tools/play.sh` runs `~/Software/a7800/mame64` (set `A7800` for another
path): the [a7800 fork](https://github.com/jasonfrowe/a7800)'s `cordic`
branch has the math unit and its trig block.

| Path | |
|---|---|
| `src/sonar.bas` | The game (7800basic): the title, the main loop, the sounds |
| `src/asm/sonar.asm` | The screen's tile map and loader, the sub, the ping's rays, the fade, the prizes, the status line |
| `src/asm/wave.asm` | Sound that travels through the water: the sound field (the cart's RAM), the wave |
| `src/asm/hunter.asm` | The hunter: swims the whole world, hears a wave, chases or lies in ambush; the engine's glow and noise |
| `src/asm/decoy.asm` | Decoys: dropped, they ping from where they lie, then come back aboard |
| `src/asm/waveinit.asm` | The sound field's window round the sub (rebuilt from the world's banks) |
| `src/asm/screen.asm` | The ping's rays, a frame's work (the fade, the prizes, the air), the status line (bank 7) |
| `src/asm/title.asm` | The title's ping ring and best dive |
| `src/asm/sound.asm` | The POKEY music player (from Man Yells at Cloud and Cosmic Arc II), in bank 7 |
| `src/gen/music.asm` | The songs, made by `tools/music.py` (`tools/musicgen`): the theme, the dive, the hunt |
| `tools/a78header.py` | Finishes the header: the math unit, two POKEYs |
| `src/gfx/` | Graphics, made by `tools/gfx.py` (committed) |
| `src/gen/world*.asm` | The world, made by `tools/cave.py`: the tables (bank 8), the screens (banks 1-7) |
| `caves/world.txt` | The world, drawn as text: a grid of 40 x 23 screens |
| `tools/makeworld.py` | A first draft of the world (seeded caves, a shaft from the surface, the prizes) |
| `tools/pockets.py` | Places the air pockets in the world (all the water within reach of air) |
| `tools/gfx.py` | The tiles (wall outlines at 4 brightness levels, a prize, the surface), the subs, the title's logo, drawn in code |
| `tools/cave.py` | The world to its screens and tiles |
| `tools/test_ping.sh`, `tools/emu/pingtest.lua` | Headless test: dive, ping, move, ping |
| `tools/test_world.sh`, `tools/emu/worldtest.lua` | Headless test: a prize picked up and returned; every passage between screens, both ways |
| `tools/test_hunter.sh`, `tools/emu/huntertest.lua` | Headless test: the hunter starts far, wanders, follows a decoy, waits in ambush until the engine wakes it, catches; the music for each |
| `tools/test_sweep.sh`, `tools/emu/sweeptest.lua` | Headless test: a silent dive, and the hunter's sonar finds the sub |
| `docs/DESIGN.md` | The design: the idea, open questions, the prototype |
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
