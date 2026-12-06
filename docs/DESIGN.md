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
| **What a ping costs** | Noise: each ping tells the hunter where you are, and it makes for there. No cooldown or meter. |
| **What stays on screen** | Nothing for long: a lit wall is bright for about a second, dotted for another, then a faint trace for a few seconds, then dark again. You have to keep pinging (and keep being heard). Anything that moves is only seen in a fresh ping. |
| **Passive sonar** | Hold button 2 to listen: the bearings of nearby noises, without making one. |
| **The hunter** | Pac-Man style: along defined paths through the caves, room to room; when it can get straight to you, it comes (the chase: its clicks, the hunt's music). |
| **The strategy** | Pinging shows you the walls and the prizes, but each ping tells the hunter where you are, and it makes for there: ping in one place and it comes. Keep moving and it finds an empty spot. Silent, it patrols, now and then your way, and its own pings find you in its screen. Seen, it chases, but you're faster. Decoys always draw it (and destroy it). Air runs out, so you can't hide forever. The sub has no weapons. |
| **The engine** | Holding the stick runs the engine: the walls right round the sub glow, and anything within a few cells shows; but a hunter that near hears it, and hunts you. Let go and you drift silent, and blind. |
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
| **Sound** | Heard from anywhere: the sub's every ping, a decoy's; each gives it the place to make for. |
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

## The hunter

**Pac-Man style** (`asm/hunter.asm`, `asm/nav.asm`, `tools/navlib.py`). It
lives in the whole world, a world cell at a time (h_wx 16-bit, h_wy), h_n
frames a cell (the divider places it between cells as it swims), and goes
along defined paths. Each room has a hub (its middle: the water whose
farthest is nearest), and from each opening's mouth a few waypoints to the
hub; and lookouts, more paths from the hub, so that from its paths it sees
every cell of the room. Each cell it takes is a step by one rule (hu_step:
the longer way first; blocked, the other way, if it has one to go), and
every leg of its paths is checked (tools/navlib.py, in the build) to get
there by that rule both ways: on its paths it never sticks. The paths are
built into the rooms (the hub, then each opening's waypoints, then the
lookouts': 2-18 bytes a room). Room to room it goes the way a
breadth-first search over the rooms (by the cave's openings, g_mask: about
a frame's work) says is shortest to the room it's making for: through each
room, in at one opening, by the hub, out at the next.

**It sees the sub** when that same walk from it reaches the sub, within
40 cells while the sub's moving (hu_sees: VIS_MAX; in the sub's screen
from the map, elsewhere from the rooms), but the sub still (the stick let
go) only within 12 cells as the crow flies (VIS_STILL). Then it comes straight for it (the chase, state 1: the
hunt's music and its clicks), remembering each step (up to 96: n_bc). So
what it sees it can reach, and it can't see through a gap it can't swim
through. The chase is 9 frames a cell; the sub flat out is about 6.4: the
sub's speed is its advantage, so a blind sub that sees it coming (the
ring, the bearing, the music) can get away, or drop a decoy.

**Like a ghost, it has a place it makes for:** where it last knew the sub
was (n_tx). Out of sight in the chase, that's where it saw it last. The
sub's ping tells it anew (only that: it never moves the hunter); so do
the engine heard within 3 cells (ENGINE_HEAR, s_event 10) and its own
ping finding the sub in its screen, if the sub's moving (still, it's a
rock among rocks to it). It goes room to room to the place's room,
tours its paths there (out to each opening's mouth and back, then to each
lookout: from them it sees all the room) until it sees the place, and
goes straight there. Nothing there: it patrols. Off its path, it goes back
the way it came, step by step (farther than it could remember, it's put
back at its room's hub).

- **Patrolling** (state 0, 10 frames a cell): a random room, or 1 time in
  32 (DRIFT_P) the sub's. Silent and still, the sub's hard to find: that's
  the point. But the prizes want pings, and wandering blind gets you lost.
- **Making for where the sub was** (state 3, 8 frames a cell; the hunt's
  music and its clicks only once it's within 60 cells of the sub, so the
  music means it's near, not just that it heard).
- **After a decoy** (state 2, 8 frames a cell): a decoy's ping is a ping
  like the sub's, from anywhere, and the hunter goes for it whatever it was doing, the chase too, the sub in
  sight or not; nothing else turns it. A hunter within a cell of one is
  destroyed.

**Its sonar.** While the sub's been quiet 5 seconds (no ping: QUIET_T) it
pings as it comes into a screen, and every 5 seconds (not in the chase): a
long, low "bwoong" (loud in the sub's screen, faint from elsewhere; its own
flag, h_psnd). In the sub's screen its rays light the walls round it, it
shows, and where the sub is is the place it makes for. From elsewhere the sub sees its
bearing: red dots by the sub, pointing the way, more the nearer it is.

**Seeing the hunter.** A ping works out when its ring reaches the hunter
(the trig block's LEN, as for the prizes), and it shows then, if it's in
the sub's screen; within 6 cells across and 4 down of the sub (SEE_X, SEE_Y)
it's always seen, from farther than the sub's seen still, so there's time
to flee: the blip following it (no ping, no engine needed); and in the
engine's glow. It's drawn as a red sub facing the way it swims. Touching
the sub ends the dive.

**The sub between screens.** Its position carries straight across a
screen's edge (the world doesn't jump), and just past an edge its
collisions are tested against the next room's cells (son_romread). Only
its leading edge is tested, the side it's moving toward, so it can always
back away from a wall. `tools/test_world.sh` crosses every passage between
screens, both ways.

**The tests.** `tools/test_hunter.sh`: it starts far off at a room's hub
and patrols; a ping doesn't move it, but it makes for the sub's room (far
off, the dive's music still); a decoy draws it and it's destroyed;
its bearing (4 dots next door, 1 far off); seen up close; its ping in the
sub's screen shows it, but the sub still isn't found; near, it sees it and chases (the hunt's music), slower than the sub,
the ring shows it; out of sight it makes for where it saw the sub last,
and there, nothing, patrols; in the chase a decoy's ping turns it, and
it's destroyed; pinging every 3 seconds in one place, it comes from the
far corner and catches the sub (about 94 seconds); never in rock, never a
jump. `tools/test_silent.sh`: the sub silent and still at the start, six caves,
the 10 minutes of air: caught or not (now from about 2.5 minutes to never),
never in rock, never a jump. `tools/test_sweep.sh`: a
dive with no input, the air kept full: it pings screen by screen, its
pings heard (cave 0427: 64 screens in 15 minutes, the sub not found).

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
lighting the walls round it, and a hunter within 6 rooms of it (by the
openings) goes after it. A hunter within a cell of one is destroyed
(`hun_respawn`: a boom; the decoy goes; the hunter comes back at the hub of
a room in the screen farthest from the sub's).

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
- **The hunter:** the straight-line distance to the sub (LEN: how far it
  looks, its bearing's dots); the divider places it between cells as it
  swims.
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
3. **Something hunting** *(started)*: the hunter far away, Pac-Man style
   along its paths, drawn by pings, seen in a ping, the end if it reaches
   you; the chase when it sees you; the engine's glow and noise; decoys;
   its own sonar; air. Next: tuning the strategy, more countermeasures,
   more hunters.
4. **Feel** *(to revisit)*: the fade's and the ring's speeds, the sub's
   handling, the hunter's hearing; passive listening.
5. **The game** *(to revisit)*: the world's caves, more creatures that hunt
   differently (drawn to light; still until touched), air or hull damage,
   a light story.
6. **Finish** *(started)*: the music (the theme, the dive by depth, the
   hunt). To come: the title, a manual, real hardware, the web page
   (already publishing).

**Room, later.** Bank 8 holds the game's code, 7800basic's runtime, the
cave's generator and the world's tables and the game's graphics, about
0.9K left; bank 7 the music, the hunter, the decoys, the ping and a
frame's work (`asm/screen.asm`), the title and the endings and the logo,
about 2.3K left; banks 1-6 the room library (a little left in each). More
creatures will need room: data can go in banks 1-6 and be switched in,
code can run from a switched bank the way the music does; a 256K or 512K
cart (with RAM) gives more banks. The cart's RAM at $4000 (once the sound
field) is mostly free now: the hunter's paths use 0.8K of it.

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
| `$4000-$4335` | the hunter's paths: its route's points, its steps off them, the rooms' distances (and their search's queue), each room's openings, its route's state (`asm/nav.asm`) |
| `$6C00-$6E18` | the cave: its rooms (a byte each), the start, the seed, the generator's and the title's cave line's state, the prizes collected (a bit each, `$6CE8`), the prizes' places (`$6D00`), the air pockets' (`$6DC0`) |
| `$7017-$702B` | the hunter's, the music's bank switch, son_solid's, a ping's origin |
| `$7030-$7043` | the prizes in the sub's screen (gems: places, timers, ids, ring steps) |
| `$7050-$706E` | the decoys (three), the hunter's facing and ping step |
| `$706F-$7082` | the time since the sub's ping, the hunter's sonar, the air |
| `$70E0-$70F4` | the bearing's dots (up to 4) and how many; the hunter's walk's |
| `$7100-$7183` | the music player |
