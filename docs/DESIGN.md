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
| **The goal** | Dive from the surface, find the prizes hidden in the caves, and bring them back up: a prize counts when the sub carries it to the surface. |
| **What a ping costs** | Noise: hunters head for where you last pinged. No cooldown or meter. |
| **What stays on screen** | Nothing for long: a lit wall is bright for about a second, dotted for another, then a faint trace for a few seconds, then dark again. You have to keep pinging (and keep being heard). Anything that moves is only seen in a fresh ping. |
| **Passive sonar** | Hold button 2 to listen: the bearings of nearby noises, without making one. |
| **The hunter** | Blind, hunts by sound: slow while searching. Hearing you, it either chases, fast and noisy (you hear its clicks, and the hunt's music), or lies in ambush, silent, a few cells short of where you were. |
| **The strategy** | Pinging shows you the walls and the prizes, but it tells the hunter where you are: near (by water) it comes straight there, chasing or in ambush; far, it gets a direction. Not pinging, you're found by the hunter's own pings: it roams screen to screen and pings as it comes into each. Found, it tracks your engine (slower than you); drift silent and it loses the trail, listens, and pings again. Decoys pull it away. Air runs out, so you can't hide forever. The sub has no weapons. |
| **The engine** | Holding the stick runs the engine: the walls right round the sub glow, and anything within a few cells shows; but a hunter that near hears it, and strikes. Let go and you drift silent, and blind. |
| **Prizes** | Gold gems: a ping's ring always shows the prizes it reaches, through rock or not, and the engine's glow shows the ones close by. |
| **The hunter, seen** | A red sub, facing the way it swims: a ping's ring always shows it (in the sub's screen), and within a few cells it's always seen, the blip following it. |
| **Air** | 10 minutes of it, refilled at the surface or in an air pocket (air trapped under the rock, deep in the caves: a ping's ring reveals them, like the prizes); out of air, the dive's over. An 8-block gauge on the status line, and a pip when it's low. Not pinging keeps you safe from the hunter, so the challenge is finding air. |
| **Countermeasures** | Decoys (button 2): three for the whole dive. Each pings for about 25 seconds where it was dropped (in its screen, whether the sub's there or not), lighting the walls round it and drawing the hunter. A hunter that reaches one is destroyed, and comes back far away (the screen farthest from the sub). More to come. |
| **Where it is** | The hunter's ping from another screen shows its bearing: red dots by the sub, pointing the way (the trig block's ANG, then a turn of (R, 0)), for a second and a half; the nearer it is, the more dots (LEN: 4 within 40 cells, 3 within 80, 2 within 120, else 1). |
| **Where you are** | The status line's sector: the screen's column a letter (A west to J east), its row a digit (0 at the surface to 9 deepest). |
| **Endings** | Caught, or out of air: the dive is over (the reason, the prizes brought home). All the prizes home: the theme, and the caves are quiet again. Fire: the title. |
| **The world** | Interconnected caves, flip-screen, 10 x 10 screens: a new cave each dive, built from a library of rooms by a seed, or one of 10,000 chosen by its number on the title (to play again, or share). |
| **Cartridge** | 128K SuperGame with 16K of RAM at $4000 (the AstroCart does SuperGame with RAM up to 512K) and two POKEYs ($0450, $0440; the music plays on one too): the RAM is the sound field; banks 1-6 the room library ($8000, switched); bank 7 the music and its player; bank 8 the code and the graphics ($C000, fixed). |
| **Music** | A theme on the title; one dive song whose voices open as the sub goes deeper; a hunt song once the hunter has heard the sub, its voices opening as the hunter closes in. |
| **Sound** | Travels through the water: a ping spreads as a wave through the passages, so the hunter hears by the way through, not through rock. |
| **Display** | 320A, one colour: green phosphor on black, like a real sonar scope. |

## How it draws

**The world is a grid of screens** (10 x 10, 100 screens, 40 prizes),
each screen two rooms side by side: a seed builds it at the start of a dive
(below, *The cave a seed makes*). A world column is 16-bit (400 of them:
h_wx with h_wxh, h_t0 with h_t0h, the decoys' and the window's too), a row
8-bit (230). A column's screen and its column in it come from tables by the
column / 8 (40 is 8 x 5: `w_scr`); its room is the screen's left or right
(from column 20 on), room screen * 2 + 1.

**The cave a seed makes** (`asm/gen.asm`; `tools/seedlib.py` makes the
same, step for step, for the tools and the tests). The world is 20 x 10
rooms of 20 x 23 cells. A room's border is rock but for its openings, at
fixed places (north and south columns 7-12, east and west rows 8-14), so
rooms that agree on an opening join up, and their wall outlines too: each
room's tiles are worked out on its own, an edge cell taking the next
room's cell beside it to be its own (rock, or the opening both have). The
library (`caves/rooms.txt`, `tools/rooms.py`: seeded cellular-automaton
caves with the openings tunnelled to the middle, kept to what the sub can
reach) has 13 rooms for each pattern of openings (N, E, S, W: 15
patterns), and an entrance room for each (the surface's shaft through its
top): 202 rooms of 464 bytes (460 cells, then the prize's place and the
air pocket's), 35 to a bank. The seed is four digits: written to the
MathUnit's random generator (a 32-bit xorshift: a write shifts a byte in;
$FF first, so what was there doesn't matter), 32 bytes thrown away, then:
- **the maze:** a random walk over the 20 x 10 grid; each room it comes to
  first, the way it came opened (Aldous-Broder: every maze as likely;
  about 3,600 steps);
- **loops:** in each room, a 64 in 256 chance of a way east, and as much
  of one south, besides the maze's;
- **dead ends:** most (230 in 256) get a second way out (the first way
  round from a random one that's open and new): 2 dead-end rooms in 200,
  where a maze has 47, and the way from the entrance about 11 rooms on
  average, not 16;
- **the rooms:** the entrance in a random top-row room; elsewhere a random
  room of the 13 with that room's openings (`g_map`, a byte a room);
- **the air pockets:** one in each block of 4 x 2 rooms (2 x 2 screens: 25),
  in a random room of the block, at its pocket's place;
- **the prizes:** one in each of the 24 other blocks (not the entrance's),
  in a random room of the block, at its prize's place; and a second, in
  another of its rooms, in 16 of them (each block as likely): 40.
So the prizes spread over the whole world (about 2 dives in 5 have a prize
in any given screen; s_got, a bit a prize, holds up to 64). The generator's state from before the seed goes back
after: the hunter's start, and the rest, stay random whatever the cave.
It takes about half a second, while the screen's dark. `tools/seedworld.py
--check 300` checks 300 seeds: every room's outline as the whole world's,
every prize and pocket in the sub's reach.

**The screen is a tile map in RAM** (40 x 23 cells of 8 x 8 pixels, $2200),
drawn with 7800basic's `plotmap`: MARIA reads the map live, so changing a
byte changes the screen, and the screen costs the same however many cells
are lit. Entering a screen copies its 920 bytes from its bank (`son_load`),
dark: its two rooms from their banks, then the prizes not yet collected
and the air pockets laid over. The map holds everything
the game tests (rock, prizes, the surface), so the world's ROM is only read
on the way in. Row 23 is the status line, an icon each (the font's glyphs
1-7, drawn by `tools/gfx.py`): the prizes held, those home of all, the
decoys, the sector (A0 to J9), and the air's 8 blocks.

**Wall tiles follow the rock.** Each rock cell next to water gets an
outline on its sides that face water, with rounded corners where two such
sides meet (and a small corner for rock that only touches water
diagonally): 19 shapes. Then a prize (blank: prizes are sprites), the
surface (a wave, always lit: it's daylight) and solid rock (never drawn).

**Prizes are sprites, in gold** (a map row is one colour; a sprite has its
own). Entering a screen gives each prize there not yet taken a slot (up to
4). A ping works out, with the trig block's LEN, how far from it each prize
is, in the ring's steps; when the ring gets there the gem shows for PRIZE_T
frames, through rock or not, with a ting. The engine's glow shows the
prizes within a few cells too (as it lights the walls).

**Brightness is dot density.** 320A has one colour per object, and a map
row is one object, so a cell's brightness is its tile: 3 a thick solid
outline, 2 a dotted one, 1 a sparse speckle, 0 nothing. A tile code is
`shape * 4 + level`, so lighting a cell is `code | 3` and fading it is
`code - 1`. Fading walks the map a row at a time (a pass is 46 frames):
levels 3 and 2 dim every pass, level 1 every fourth (`FADE_OUT`), to dark.

**The ping is a ring.** 64 rays leave the sub together, a step (4 pixels)
a frame, so the ping spreads outward and near walls light first, far ones
later: the echo's delay for free. A ray that reaches a wall lights it, and
brightens the wall cells beside it a little (it fills the gaps between
rays); a prize glints as the ring passes over it. The fan of rays is turned
by a random angle each ping, so pings fill in different cells. Rays stop at
the screen's edge: the next cave is a mystery until you go through.

## Sound and the hunter

**Sound travels through the water** (`asm/wave.asm`). The sound field is
the cart's RAM: a byte a cell of a window of the world, 4 x 3 screens (160
x 69 cells, 11K) round the sub, the sub's screen with a screen of the world
on each side where there is one (`asm/waveinit.asm`). Entering a screen may
move the window: the field is rebuilt from the screens, 6 rows a frame (a
window in about 48 frames, no slowdown); a sound that comes meanwhile waits
till it's ready. Outside the window the hunter reads rock and water from
the world's ROM (`son_romcell`), and no sound goes. The sub's own
collisions read the screen's map, and the ROM just past its edge. In the
field,
rock 254, quiet water 255, and water a wave has reached its distance from
the sound, by the way through. A ping starts a wave at the sub: first the
last wave's cells are cleared (only the box it reached, 8 rows a frame),
then the new one spreads breadth first, 20 cells a frame, out to 48 cells.
So sound bends round corners, rock muffles it, and far water hears it
later. The field is built from the screens at the start of a dive (rock or
water). A wave only starts if the hunter is within 48 cells as the crow
flies (the trig block's LEN): sound can't carry farther by the way round.

**The hunter** (`asm/hunter.asm`) lives in the whole world, swimming a world
cell at a time. It starts in a random screen at least 5 screens (columns
plus rows) from the sub's, at open water there (from the random generator
the title stirred: the same cave plays differently), and wanders slowly
between random cells (round the rock by the bug algorithm: head for the
target; blocked, follow the wall until nearer than where it met it). When a
wave reaches its cell, it has heard: it swims fast down the wave's
distances, a cell nearer the sound each step, the shortest way to where the
sub pinged. Finding nothing there, it wanders again. In trials from 20-46
cells away, every hunter the sound reached caught the sub (14 of 16; the
other 2 were out of earshot by water). The sub only sees it in a ping: a
red blip where a ray crossed it, which stays while the hunter moves on. The
first contact plays a sting; the hunter coming into the sub's screen, a low
rumble. Touching the sub ends the dive.

**The sub between screens.** Its position carries straight across a
screen's edge (the world doesn't jump), and its collisions are tested
against the world (the sound field marks every cell's rock), so just past
an edge it meets the next screen's real cells. Only its leading edge is
tested, the side it's moving toward, so it can always back away from a
wall. `tools/test_world.sh` crosses every passage between screens, both
ways.

**How it hunts.** A wave reaching it (a ping, a decoy, the engine) and a
coin toss (the math unit's RND): the chase, fast down the wave to the
sound (6 frames a cell: a little faster than the sub, so a ping costs you), clicking (sonar.bas: faster as it nears) with the hunt's music; or
the ambush, creeping down the wave (9 frames a cell), silent (the dive's music plays on),
stopping 6 cells short to wait about 20 seconds. The engine (the stick
held) lights the walls round the sub (the 3 x 3 cells to level 2, the 5 x 5
to 1) and shows the hunter within a few cells; a hunter within 7 cells (as
the crow flies) hears it and strikes, fast, out of an ambush with a sting.
Drifting (the stick let go) is silent, and dark.

**Seeing the hunter.** A ping works out when its ring reaches the hunter
(the trig block's LEN, as for the prizes), and it shows then, if it's in
the sub's screen; within 3 cells across and 2 down of the sub it's always
seen, the blip following it (no ping, no engine needed). It's drawn as a
red sub facing the way it swims.

**Its states** (`asm/hunter.asm`): 0 roaming, 1 the chase, 2 an ambush, 3
tracking the engine, 4 listening.
- **Roaming.** Screen to screen (9 frames a cell): next, the way toward a
  far sound (h_goal); else, half the time (DRIFT_P), the way toward the
  sub's screen, even with the sub silent (so silence slows it, but it
  comes); else the neighbouring screen it saw longest ago (a visit stamp
  per screen); its way there a search wave (`wave_search`: a wave from the
  cell that isn't a sound, all of it as far as 120 cells, so wherever the
  hunter goes in it the way's there; done without reaching the hunter,
  it's a miss and it picks another target). It pings as it comes into a screen if the sub hasn't pinged for
  5 seconds (QUIET_T), and every 5 seconds while the sub's quiet.
- **The sub's ping pulls it.** Each ping of the sub's (not a decoy's)
  puts the hunter a screen nearer (the longer way, columns or rows), at
  open water there (`hun_closer`: 16 tries, as a decoy's respawn), roaming
  (then it hears the ping from there, if it's near enough). Never into the
  sub's screen: next door, it stays. Every water cell of the cave is in
  reach, so it's never cut off. Pinging away, it's on you in a few pings.
- **A ping heard** (a fresh wave reaching it: an old wave's distances stay
  in the field but aren't heard after WAVE_FRESH frames): a coin toss, the
  chase or the ambush, as before. **Too far to follow** (48 cells as the
  crow flies), it gets a direction: the sound's screen becomes its goal.
- **Its ping** (a long, low "bwoong", lower and longer than the sub's: loud
  in the sub's screen, clearly heard from elsewhere; its own flag, h_psnd,
  so no other news drowns it): in the sub's screen it finds the sub: its
  rays light the walls round it, it shows itself, and it tracks. It looks
  round every 5 seconds while the sub's quiet, and always as it comes into
  the screen a far ping came from.
- **Tracking.** While the stick's held it has a fix every 24 frames (a wave
  from the sub) and follows, 9 frames a cell, slower than the sub; the
  engine heard within 7 cells finds the sub too (a strike, out of an
  ambush). The trail's lost when the engine's off 2 seconds, when the sub
  gets past 24 cells (TRACK_RANGE: out of earshot), or when its fixes stop
  reaching it (TRACK_DEAF: far by water, round the rock), but not while
  it's still on its way down a fix's wave. So you can outrun it, engine
  and all: it's slower than you. **In the sub's screen it never loses the
  trail:** its first fix (where its ping found the sub) and then one every
  4 seconds (NEAR_FIX), engine or not, spread as far as a search wave (120
  cells by water: `wave_far`), so it comes round however the rock lies;
  till a wave reaches it, it heads for the sub round the rock (the bug
  algorithm); and after 3 such fixes in the screen with no catch (the sub
  too far round for the wave), it's put at open water the last wave
  reached, 16-96 cells from the sub (`hr_placew`), and comes from there.
  Sitting still in its screen isn't safe: leave the screen, or drop a
  decoy. `tools/test_onscreen.sh`: the hunter at the water in the start
  screen farthest from the sub by water (41-169 cells, six caves), the
  sub silent: caught in 4-23 seconds.
- **Listening.** Still for 3 seconds, then it pings: the sub there, it
  tracks it again; not, it roams on.
- **In the sub's screen** it's half as fast again, whatever it's doing
  (ONSCR_MASK: every other frame counts twice): tracking, 6 frames a cell,
  about the sub's top speed; the chase faster than the sub. Out of the
  screen you can outrun it; in it, it's on you.

`tools/test_sweep.sh`: a dive with no input, and the hunter roams, pinging,
and finds the sub, the air kept full so the time is the search's, within
15 minutes (cave 0427, the hunter starting 15 screens off: 699 seconds,
53 screens, 177 pings).

**Air.** AIR_MAX (250) units, one every 144 frames: 10 minutes (room to ping,
get lost and find the way back). The surface
fills it at once; out of air (s_event 13) the dive is over.

**Air pockets** (tile shape 23, three cells along a ceiling: one in each
block of 2 x 2 screens, at a room's pocket place, laid over the map by
son_load). Water to the sub and the sound, but lit like the walls: like a
prize, the ping's ring shows one when it reaches it, through rock or not
(pk_scr/pk_cx/pk_cy from gen.asm, up to 4 a screen), and the rays
and the engine's glow show them too (a rippled line, bubbles over it), and
they fade in the dark. In one, the sub's air comes back a unit a frame
(about 4 seconds from empty; s_fill: bubbles on TIA 1), the gauge
redrawn every 8 units, and the pocket shows; no air's used in one, as at
the surface. The status line shows 8
blocks (32 units each), and a pip sounds every half second under 40.

**Decoys** (`asm/decoy.asm`): three for the dive. Button 2 drops one where
the sub is (up to three out at once). 45 frames on it pings, 15 times, 100
frames apart (about 25 seconds), in its own screen whether the sub's there
or not: the rays go out from it (son_ping takes its origin, s_ox and s_oy),
lighting the walls round it, and the sound goes out from it as a wave, so
the hunter goes after it. A hunter within a cell of one is destroyed
(`hun_respawn`: a boom; the decoy goes; the hunter comes back at open water
in the screen farthest from the sub's).

## Music

Two POKEYs (`asm/sound.asm`: the player from Man Yells at Cloud and Cosmic
Arc II, six voices; on one POKEY it plays the lead, the bass and the
drums). The songs are generated (`tools/music.py`, `tools/musicgen`): a
seed, a style and a mood each.

| | |
|---|---|
| `MUS_TITLE` | the theme: synthwave, D minor, slow |
| `MUS_DIVE` | the dive: minimal techno, A minor. One song for every depth: as the sub goes deeper its voices open (`divemask`: the shallows bass and hats, then pad and drums, then everything) and its key falls (`divekey`: as written, down a minor third, down a fourth) |
| `MUS_HUNT` | the hunt: drum and bass, E minor, fast. While the hunter's after the sub (the chase, tracking), and 8 seconds after (so it doesn't flicker); its voices open as the hunter closes in (`huntmask`, by the straight line between them: far drums, bass and hats, then harmony, then everything) |

**At the bar line.** The game never changes the voices or the key mid-bar:
it sets the driver's next mask and key (`mus_pmask`, `mus_ptrans`), and they
take effect at the next bar line (16 sixteenths at the song's speed) or at
a song's start. The key transposes the melodic voices (not the drums); a
note that would fall below the bottom goes up an octave.

When the hunter gives up, the dive comes back; when it catches the sub, the
music stops (the sting and the rumble are the TIA's); all the prizes home,
the theme. The music, its player and its tables are bank 7 (12K free):
7800basic's `userinterrupt` switches bank 7 in at $8000 to play a frame and
puts back the bank that was in; the game's calls (`mus_call`) do the same.
The player's RAM is the cart's ($7100 up). Layering one song by depth is
cheap, and it grows with the world: more depth bands, the same song.

## The title

A logo, SONAR, 256 x 40 (`tools/gfx.py`: chunky letters with a scanline gap
every fourth row, like a sonar scope), in 40 sprite pieces of 32 x 8 (8 a
zone), its greens pulsing. Below it a sub pings: a ring of 16 dots grows
from it (`asm/title.asm`: each the trig block's turn of (r, 0) by k/16 of a
turn), and the red sub lurking to one side shows as the ring passes it.
A line that turns (press fire, the goal, the buttons, "every ping is
heard", how to choose a cave), the cave (`CAVE: RANDOM`, or its four
digits), the best dive this session (kept in the cart's RAM), the credits;
the theme. The stick's first push shows the last cave's number (to play it
again); then left and right pick a digit and up and down change it (it
blinks a while); button 2 makes it RANDOM again. RANDOM draws the digits
as the dive starts, from the generator the title stirs each frame (so the
cave is the press's). The ending shows the cave's number. The title and the endings are BASIC in bank 7, the logo's
graphics there too (shown while bank 7 is in); jumping there, currentbank
is set first, so the NMI's music puts bank 7 back.

## The math unit's part

(docs/MATHUNIT.md: every result is ready by the next instruction.)

- **The ping:** the 64 rays' steps are a vector (4 pixels, 0) turned by
  each ray's angle in the trig block (XR, YR).
- **The echo:** how far the ring has gone sets the echo's pitch; later,
  each hit's distance (LEN) times its sound.
- **The hunter:** the straight-line distance to a ping (LEN): too far even
  so, and no wave; the divider places it between cells as it swims.
- **Passive listening (to come):** the bearing to a sound, without pinging.
- **RND:** the ping's random turn; later, creature behaviour.

## Plan

1. **Prototype** *(done)*: one cave as a tile map with its edge tiles, the
   sub with a little momentum, the ping ring lighting the walls, the fade,
   the ping and echo sounds, a headless test.
2. **The world** *(started)*: 4 x 3 screens, flip-screen, prizes to
   collect and return to the surface, the status line. Next: a chart of
   the screens visited (Select); sealed passages that open; packing the
   screens (most cells are water or solid rock) on the way to 100 screens.
3. **Something hunting** *(started)*: the hunter far away, wandering,
   drawn by pings it hears, seen only in a ping, the end if it reaches you.
   Sound travels through the water, and the hunter follows it; the chase
   or the ambush; the engine's glow and noise; decoys; its own sonar,
   roaming and pinging; tracking the engine; air. Next: tuning the
   strategy, more countermeasures, more hunters.
4. **Feel** *(to revisit)*: the fade's and the ring's speeds, the sub's
   handling, the hunter's hearing; passive listening.
5. **The game** *(to revisit)*: the world's caves, more creatures that hunt
   differently (drawn to light; still until touched), air or hull damage,
   a light story.
6. **Finish** *(started)*: the music (the theme, the dive by depth, the
   hunt). To come: the title, a manual, real hardware, the web page
   (already publishing).

**Room, later.** Bank 8 holds the game's code, 7800basic's runtime and
the game's graphics, about 2.9K left; bank 7 the music, the hunter, the
wave, the decoys, the ping and a frame's work (`asm/screen.asm`), the
title and the endings and the logo, about 1.8K left. More room: banks 3-6
are empty (world screens fill 1-2), so code and data can move there the
same way, or a 256K cart; bank 7 the music, the hunter, the wave's
spreading and the decoys (they run from there: sonar.asm's `far_` calls),
10K left. More
creatures will need room: data can go in banks 1-6 and be copied or
switched in, code can run from a switched bank the way the music does; a
256K or 512K cart (with RAM) gives more banks. The sound
field is a byte a cell of the whole world: past 12K of cells (about 4 x 3
screens' worth more) it becomes a window round the sub.

## RAM

| | |
|---|---|
| `$2200-$2597` | the screen's tile map (40 x 23), read by MARIA |
| `$2598-$25BF` | the status line (40 character codes), read by MARIA |
| `$25C0-$27BF` | the ping's 64 rays: x, y, dx, dy (8.8 each) |
| `$27C0-$27E2` | the sub, the ping, the fade, the screen, a test's warp |
| `$27E3-$27FF` | the hunter |
| zero page `w`-`z` | the assembly's pointers (BASIC must not use them) |
| **the cart's RAM** | |
| `$4000-$6B1F` | the sound field (a byte a cell of its window: 160 x 69) |
| `$6C00-$6E18` | the cave: its rooms (a byte each), the start, the seed, the generator's and the title's cave line's state, the prizes collected (a bit each, `$6CE8`), the prizes' places (`$6D00`), the air pockets' (`$6DC0`) |
| `$7300-$7AFF` | the wave's queue (1024 cells, a ring) |
| `$7000-$701B` | the wave's state, the hunter's, the music's bank switch, son_solid's |
| `$7019-$702B` | the hunter's ambush and engine, decoys, a ping's origin |
| `$7030-$7043` | the prizes in the sub's screen (gems: places, timers, ids, ring steps) |
| `$7050-$706E` | the decoys (three), the hunter's facing and ping step |
| `$70E0-$70E8` | the bearing's dots (up to 4) and how many |
| `$706F-$7081` | the time since the sub's ping, the hunter's sonar, roaming, goal and tracking, the wave's kind, reach and age, the air |
| `$7200-` | the hunter's visit stamps (a byte a screen) |
| `$7100-$7183` | the music player |
