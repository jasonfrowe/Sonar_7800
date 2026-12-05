# Sonar: Design

*(Started 2026-12-05, from the MathUnit game brainstorm.)*

## The idea

A small submarine in a pitch-black underwater cave. The map is invisible.
Press fire and a sonar ping casts rays outward; the walls they hit appear as
glowing dots that fade. Creatures move in the dark, and you only learn
they're there from the echo's bearing and delay. Each ping makes a noise
that draws them toward you.

Atmospheric, tense, original, and cheap to draw: the screen is mostly
black, a few dots and sprites. The sound does most of the work, which plays
to POKEY.

## The math unit's part

(docs/MATHUNIT.md: every result is ready by the next instruction.)

- **The ping:** about 32 rays, each the sub's position plus a unit vector
  turned by the trig block (X = range, Y = 0, T = the ray's angle: XR, YR
  are the ray's end).
- **Where a ray meets a wall:** step along the ray through the cave's grid,
  or intersect it with the wall segments: a divide per hit.
- **The echo:** the hit's distance (LEN) sets when its dot lights and when
  its sound comes back: near walls answer first, far ones later. The ping
  sweeps outward like a real sonar.
- **The hunters:** the bearing to a noise (ANG) to turn toward it, and the
  distance (LEN) for how loud it was. Steering is a vector turned by the
  angle to the target.
- **Passive listening (maybe):** the bearing to a sound, without pinging.
- **RND:** cave generation, creature behaviour.

## Open questions

- **The goal of a cave:** find the way out, rescue divers, recover black
  boxes, map it, or a mix?
- **What a ping costs:** the noise (it draws hunters), a cooldown, power,
  air?
- **What stays on screen:** dots that fade over seconds, a faint
  remembered map, or nothing remembered?
- **What lives in the dark,** and how each hunts: by sound, by light, by
  touch? Something that's harmless until you ping it?
- **Passive sonar:** hold a button to listen (no ping, no noise) and hear
  bearings?
- **The sub:** how it moves (momentum, buoyancy), what hurts it (walls,
  creatures, pressure), any light of its own?
- **Caves:** hand-made, generated, or both? How big (one screen, or
  scrolling)?
- **Sound:** the ping and its echoes, the creatures, the hull creaking.
  One POKEY or two?

## First prototype

What it has to prove: **does pinging in the dark feel tense?**

1. One cave, one screen, its walls as a grid the code can test rays against.
2. The sub moves with the stick (a little momentum).
3. Fire pings: 32 rays, their hits as dots, lit nearest first and fading.
   The ping's sound, and an echo for the near walls.
4. One hunter that turns toward the last ping's position and closes in.
5. A way to lose (it reaches you) and a way to win (a marked exit).

Measure: the cost of a ping (cycles), dots per zone (MARIA's DMA), and
whether the fade reads on a CRT.
