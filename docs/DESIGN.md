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
| **What stays on screen** | Walls fade to their dimmest step and stay there: you build a faint map of where you've been, but anything that moves is only seen in a fresh ping. |
| **Passive sonar** | Hold button 2 to listen: the bearings of nearby noises, without making one. |
| **The hunter** | Blind, hunts by sound: slow while searching, fast once it hears you. |
| **Caves** | Hand-made, drawn as text (`caves/*.txt`). One screen first, then flip-screen. |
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
`code - 1`. Fading walks the map a row at a time and stops at 1: the faint
map.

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

1. **Prototype: is it tense?** The cave as a tile map with its edge tiles,
   the sub with a little momentum, the ping ring lighting the walls and
   fading, the ping and echo sounds. Then one hunter and the exit (a way to
   lose and a way to win), and a headless test bot. Measure the cycles a
   ping costs and MARIA's DMA per line (the a7800 fork's profiler and DMA
   log).
2. **Feel** *(to revisit)*: the fade's and the ring's speeds, the sub's
   handling, the hunter's hearing; passive listening.
3. **The game** *(to revisit)*: flip-screen caves, a set of hand-made
   levels, more creatures that hunt differently (drawn to light; still until
   touched), air or hull damage, a light story.
4. **Finish** *(to revisit)*: POKEY music (`musicgen`), the title, a
   manual, real hardware, the web page (already publishing).

## RAM

| | |
|---|---|
| `$2200-$25BF` | the cave's tile map (40 x 24), read by MARIA |
| `$25C0-$27BF` | the ping's 64 rays: x, y, dx, dy (8.8 each) |
| `$27C0-$27FF` | the sub, the ping, the fade, the sound |
| zero page `w`-`z` | the assembly's pointers (BASIC must not use them) |
