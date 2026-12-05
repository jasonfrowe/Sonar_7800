# Sonar: Design

*(Started 2026-12-05, from the MathUnit game brainstorm.)*

## The idea

A small submarine in a pitch-black underwater cave. The map is invisible.
Press fire and a sonar ping casts rays outward; the walls they hit light up
and fade. Creatures move in the dark, and you only learn they're there from
the echo's bearing and delay. Each ping makes a noise that draws them
toward you.

Atmospheric, tense, original, and cheap to draw: the screen is mostly
black. The sound does most of the work, which plays to POKEY.

## Decisions

| | |
|---|---|
| **The goal** | Reach the cave's exit. (Black boxes to collect, optional, later.) |
| **What a ping costs** | Noise: hunters head for where you last pinged. No cooldown or meter. |
| **What stays on screen** | Nothing for long: a lit wall is bright for about a second, dotted for another, then a faint trace for a few seconds, then dark again. You have to keep pinging (and keep being heard). Anything that moves is only seen in a fresh ping. |
| **Passive sonar** | Hold button 2 to listen: the bearings of nearby noises, without making one. |
| **The hunter** | Blind, hunts by sound: slow while searching, fast once it hears you. |
| **The world** | Interconnected caves, a screen each, joined where the water reaches a screen's edge: a big world to explore (flip-screen). Hand-made, drawn as text. |
| **Cartridge** | 144K SuperGame from the start: bank 1 the code ($4000), banks 2-8 the world, creatures and music ($8000, switched), bank 9 the graphics ($C000). |
| **Display** | 320A, one colour: green phosphor on black, like a real sonar scope. |

## How it draws

**The cave is a tile map in RAM** (40 x 24 cells of 8 x 8 pixels, $2200,
960 bytes), drawn with 7800basic's `plotmap`: MARIA reads the map live, so
changing a byte changes the screen, and the screen costs the same however
many cells are lit.

**Wall tiles follow the rock.** Each rock cell next to water gets an
outline on its sides that face water, with rounded corners where two such
sides meet (and a small corner for rock that only touches water
diagonally): 19 shapes, from `tools/cave.py`.

**Brightness is dot density.** 320A has one colour per object, and a map
row is one object, so a cell's brightness is its tile: 3 a thick solid
outline, 2 a dotted one, 1 a sparse speckle, 0 nothing. A tile code is
`shape * 4 + level`, so lighting a cell is `code | 3` and fading it is
`code - 1`. Fading walks the map a row at a time (a pass is 48 frames):
levels 3 and 2 dim every pass, level 1 every fourth (`FADE_OUT`), to dark.

**The ping is a ring.** 64 rays leave the sub together, a step (4 pixels)
a frame, so the ping spreads outward and near walls light first, far ones
later: the echo's delay for free. A ray that reaches a wall lights it, and
brightens the wall cells beside it a little (it fills the gaps between
rays). The fan of rays is turned by a random angle each ping, so pings
fill in different cells.

## The math unit's part

(docs/MATHUNIT.md: every result is ready by the next instruction.)

- **The ping:** the 64 rays' steps are a vector (4 pixels, 0) turned by
  each ray's angle in the trig block (XR, YR).
- **The echo:** how far the ring has gone sets the echo's pitch; later,
  each hit's distance (LEN) times its sound.
- **The hunters (to come):** the bearing to a noise (ANG) to turn toward
  it, the distance (LEN) for how loud it was; steering is a vector turned
  by the angle to the target.
- **Passive listening (to come):** the bearing to a sound, without pinging.
- **RND:** the ping's random turn; later, creature behaviour.

## Plan

1. **Prototype** *(done)*: one cave as a tile map with its edge tiles, the
   sub with a little momentum, the ping ring lighting the walls, the fade,
   the ping and echo sounds, a headless test.
2. **The world.** Interconnected caves, flip-screen:
   - Drawn as one big text map (`caves/world.txt`, a grid of 40 x 24
     screens), so the openings between screens always line up: water at a
     screen's edge is a way through. `tools/cave.py` cuts it into screens
     and works out each cell's tile shape (edge cells see their neighbours
     in the next screen).
   - Each screen's shapes (960 bytes, or packed: most cells are water or
     solid rock) in banks 2-8. Entering a screen copies it to the map in
     RAM, dark; the sub comes in at the opposite edge.
   - Rays stop at the screen's edge; the next cave is a mystery until you
     go through.
   - Later: a chart of the screens you've visited (Select), and sealed
     passages that open.
3. **Something to find, something hunting.** A goal across the world (the
   way out to the surface, black boxes from a lost sub, ...), and the
   hunter that heads for your pings. The exit as a single cell goes.
4. **Feel** *(to revisit)*: the fade's and the ring's speeds, the sub's
   handling, the hunter's hearing; passive listening.
5. **The game** *(to revisit)*: the world's caves, more creatures that hunt
   differently (drawn to light; still until touched), air or hull damage,
   a light story.
6. **Finish** *(to revisit)*: POKEY music (`musicgen`), the title, a
   manual, real hardware, the web page (already publishing).

**Memory, later:** 144K SuperGame has no RAM beyond the console's. If the
world needs more (what you've charted in every cave, many creatures), the
SuperGame with 16K of RAM at $4000 (7800basic's `128kRAM`) is the
alternative, at the cost of the fixed bank there.

## RAM

| | |
|---|---|
| `$2200-$25BF` | the cave's tile map (40 x 24), read by MARIA |
| `$25C0-$27BF` | the ping's 64 rays: x, y, dx, dy (8.8 each) |
| `$27C0-$27FF` | the sub, the ping, the fade, the sound |

(The 144K cart adds no RAM: see "Memory, later".)
| zero page `w`-`z` | the assembly's pointers (BASIC must not use them) |
