 rem ** Sonar 7800
 rem ** A submarine in a pitch-black cave: each sonar ping casts rays that
 rem ** light up the walls they hit. Dive from the surface, find the prizes
 rem ** across the caves, bring them back up. See docs/DESIGN.md.
 rem ** Needs the AstroCart math unit and its trig block ($0420-$043F,
 rem ** docs/MATHUNIT.md).
 rem **
 rem ** The world is a grid of screens, a cave a seed builds from a library
 rem ** of rooms (asm/gen.asm; caves/rooms.txt, tools/cave.py: gen/world*.asm),
 rem ** chosen on the title (asm/title.asm); asm/sonar.asm has the screen's tile map, the sub, the
 rem ** ping ring, the fade and the status line; asm/wave.asm sound that
 rem ** travels through the water; asm/hunter.asm the hunter, far away at
 rem ** first, that hunts by sound, chasing noisily or lying in ambush;
 rem ** asm/decoy.asm the decoys. The music (asm/sound.asm, tools/music.py:
 rem ** two POKEYs, or one) lives in bank 7: the theme, the dive (it builds
 rem ** as the sub goes deeper) and the hunt (it builds as the hunter closes
 rem ** in). The effects are the TIA's.

 rem ** 128K SuperGame with 16K of RAM at $4000 (the sound field: wave.asm).
 rem ** Banks 1-6 switched in at $8000: the room library (gen_world, son_load
 rem ** and nav.asm switch them in). Bank 7: the music and its player (the NMI
 rem ** switches it in to play a frame, and back), the hunter, the wave and
 rem ** the decoys (asm/sonar.asm's far_ calls switch it in). Bank 8, fixed at $C000:
 rem ** all the code (it switches $8000 itself) and the graphics (where MARIA
 rem ** can always read them). Bank 1 starts the program: it goes straight
 rem ** to bank 8.
 set romsize 128kRAM
 displaymode 320A
 set zoneheight 8
 set screenheight 192

 characterset menufont
 alphachars ASCII

 goto start

 rem ** (w, x, y, z belong to asm/sonar.asm: its zero-page pointers)
 dim tmp = a
 dim frm = b
 dim sy = c
 dim pingv = d
 dim pingf = e
 dim echov = f
 dim echof = g
 dim fireheld = h
 dim jj = i
 dim chirp = j
 dim gover = k
 dim dread = l
 dim sting = m
 dim won = n
 dim fire2held = o
 dim click = p
 dim slot = q
 dim hpv = r
 dim hpf = s
 dim linger = u
 dim gtimer = t
 dim why = v

 rem ** asm/sonar.asm's RAM (docs/DESIGN.md)
 dim cavemap = $2200
 dim hudl = $2598
 dim hudr = $25AC
 dim shits = $27C2
 dim subx = $27C4
 dim suby = $27C6
 dim sjoy = $27CB
 dim sdist = $27D2
 dim sface = $27D4
 dim sevent = $27DD
 dim hblipx = $27EF
 dim hblipy = $27F0
 dim hblipt = $27F1
 dim ssy = $27DA
 dim hstate = $27ED
 dim hlen = $7019
 dim musmask = $7186
 dim mustrans = $7185
 dim hpsnd = $7082
 dim bt = $7085
 dim bxs = $70E0
 dim bys = $70E4
 dim bn = $70E8
 dim boom = $708A
 dim sbest = $7096
 dim sback = $27DC
 dim tr = $7097
 dim tdx = $70A0
 dim tdy = $70B0
 dim tline = $70C0
 dim dleft = $7050
 dim don = $7051
 dim dscr = $7054
 dim dx = $7057
 dim dy = $705A
 dim dflash = $7069
 dim hblipf = $706C
 dim honscr = $27FB
 dim sair = $707E
 dim sfill = $70CB
 dim trand = $6CE4
 dim sscr = $27D8
 dim px = $7030
 dim py = $7034
 dim pt = $7038

 rem =====================================================================
 rem ** Banks 1-6: the room library (tools/cave.py: 35 to a bank)
 rem =====================================================================
 inline world1.asm
 bank 2
 inline world2.asm
 bank 3
 inline world3.asm
 bank 4
 inline world4.asm
 bank 5
 inline world5.asm
 bank 6
 inline world6.asm

 rem =====================================================================
 rem ** Bank 7: the music and its player (asm/sound.asm, gen/music.asm)
 rem =====================================================================
 bank 7
 inline sound.asm
 inline music.asm
 inline sfx.asm
 inline hunter.asm
 inline decoy.asm
 inline screen.asm
 inline title.asm

 rem =====================================================================
 rem ** The title (bank 7, with its logo's graphics): the logo, its greens
 rem ** pulsing; a sub pinging, its ring (asm/title.asm) showing the red
 rem ** sub lurking by it; a line that turns (fire, the goal, the
 rem ** controls); the best dive; fire dives
 rem =====================================================================
titlescr
 drawwait
 characterset menufont
 BACKGRND = $00
 P0C2 = $C8 : P1C2 = $0E : P2C2 = $46 : P3C2 = $1C
 P5C2 = $C8 : P6C2 = $BA
 clearscreen
 rem ** the logo: 40 pieces of 32 x 8 (8 across, 5 down), drawn once
 for slot = 0 to 39
 tmp = slot & 7 : tmp = tmp * 16 : tmp = tmp + 16
 sy = slot / 8 : sy = sy * 8 : sy = sy + 8
 plotsprite logo00 5 tmp sy slot
 next
 plotchars 'A PING IN THE DARK' 1 44 7
 asm
 jsr t_best
end
 plotchars hudl 3 40 22 20
 plotchars hudr 1 56 21 12
 plotchars 'JASON ROWE 2026 - FOR THE ASTROCART' 0 10 23
 savescreen
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_TITLE
 jsr mus_call
end
 fireheld = 1 : tr = 0 : gtimer = 0 : chirp = 0 : pingv = 0 : tline = 0
titleloop
 restorescreen
 frm = frm + 1
 rem ** the logo's greens, pulsing
 tmp = frm / 8 : tmp = tmp & 7
 P5C2 = logocol[tmp]
 rem ** the ping: the ring grows (a line a frame), then a pause
 if tr = 0 && gtimer = 0 then pingv = 8 : pingf = 5
 if tr < 72 then tr = tr + 1 : goto tring
 gtimer = gtimer + 1
 if gtimer >= 70 then gtimer = 0 : tr = 0
 goto tsub
tring
 asm
 jsr t_ring
end
 tmp = frm & 1
 if tr > 52 && tmp then goto tsub
 for slot = 0 to 15
 tmp = tdx[slot] - 2 : sy = tdy[slot] - 4
 plotsprite pip 6 tmp sy
 next
 rem ** the ring reaching the red sub (about 50 lines off): it shows
 if tr = 50 then chirp = 60
tsub
 plotsprite sub_r 1 76 108
 if chirp = 0 then goto tline
 chirp = chirp - 1
 tmp = frm & 2
 if chirp < 20 && tmp then goto tline
 plotsprite hunter_l 2 100 116
tline
 rem ** the line that turns, every 2 seconds or so (frm is a byte: its
 rem ** own count, a step every 128 frames)
 tmp = frm & 127 : if tmp = 0 then tline = tline + 1
 if tline > 4 then tline = 0
 tmp = tline
 if tmp = 0 then jj = frm & 32 : if jj then plotchars 'PRESS FIRE TO DIVE' 0 44 20
 if tmp = 1 then plotchars 'FIND THE PRIZES, BRING THEM UP' 1 20 20
 if tmp = 2 then plotchars 'BUTTON 1: PING   BUTTON 2: DECOY' 1 16 20
 if tmp = 3 then plotchars 'EVERY PING IS HEARD' 2 42 20
 if tmp = 4 then plotchars 'STICK: CHOOSE A CAVE  BUTTON 2: RANDOM' 1 4 20
 rem ** the cave: the stick chooses, button 2 makes it RANDOM
 if joy0fire0 then trand = 1
 asm
 jsr t_cave
end
 rem ** its ping's sound (TIA 0)
 if pingv then AUDC0 = 4 : AUDF0 = pingf : AUDV0 = pingv : jj = frm & 3 : if jj = 0 then pingv = pingv - 1 : pingf = pingf + 1
 if pingv = 0 then AUDV0 = 0
 drawscreen
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then AUDV0 = 0 : goto tdive
 goto titleloop
tdive
 asm
 jsr t_go
end
 goto game

 data logocol
 $C4, $C6, $C8, $CA, $CC, $CA, $C8, $C6
end

 rem =====================================================================
 rem ** The ending (bank 7): lost (caught, or out of air) or won (all the
 rem ** prizes home), the prizes brought home, the best dive kept; fire
 rem ** goes back to the title
 rem =====================================================================
finale
 drawwait
 AUDV0 = 0 : AUDV1 = 0
 characterset menufont
 P1C2 = $0E
 clearscreen
 if sback > sbest then sbest = sback
 if why = 3 then goto finwon
 asm
 jsr mus_off
end
 plotchars 'THE DIVE IS OVER' 2 48 6
 if why = 1 then plotchars 'SOMETHING IN THE DARK FOUND YOU' 1 18 9
 if why = 2 then plotchars 'YOUR AIR RAN OUT' 1 48 9
 goto finstats
finwon
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_TITLE
 jsr mus_call
end
 plotchars 'ALL THE PRIZES ARE HOME!' 0 32 6
 plotchars 'THE CAVES ARE QUIET AGAIN' 1 30 9
finstats
 asm
 jsr son_endstats
end
 plotchars hudl 1 40 12 20
 asm
 jsr t_cavedig
end
 plotchars hudr 1 56 14 12
 savescreen
 fireheld = 1
finloop
 restorescreen
 frm = frm + 1
 tmp = frm & 32
 if tmp then plotchars 'PRESS FIRE' 0 60 18
 drawscreen
 if switchreset then goto title
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then goto title
 goto finloop

 rem ** the logo's pieces (tools/gfx.py), in order: plotsprite's frames
 incgraphic gfx/logo00.png 320A
 incgraphic gfx/logo01.png 320A
 incgraphic gfx/logo02.png 320A
 incgraphic gfx/logo03.png 320A
 incgraphic gfx/logo04.png 320A
 incgraphic gfx/logo05.png 320A
 incgraphic gfx/logo06.png 320A
 incgraphic gfx/logo07.png 320A
 incgraphic gfx/logo08.png 320A
 incgraphic gfx/logo09.png 320A
 incgraphic gfx/logo10.png 320A
 incgraphic gfx/logo11.png 320A
 incgraphic gfx/logo12.png 320A
 incgraphic gfx/logo13.png 320A
 incgraphic gfx/logo14.png 320A
 incgraphic gfx/logo15.png 320A
 incgraphic gfx/logo16.png 320A
 incgraphic gfx/logo17.png 320A
 incgraphic gfx/logo18.png 320A
 incgraphic gfx/logo19.png 320A
 incgraphic gfx/logo20.png 320A
 incgraphic gfx/logo21.png 320A
 incgraphic gfx/logo22.png 320A
 incgraphic gfx/logo23.png 320A
 incgraphic gfx/logo24.png 320A
 incgraphic gfx/logo25.png 320A
 incgraphic gfx/logo26.png 320A
 incgraphic gfx/logo27.png 320A
 incgraphic gfx/logo28.png 320A
 incgraphic gfx/logo29.png 320A
 incgraphic gfx/logo30.png 320A
 incgraphic gfx/logo31.png 320A
 incgraphic gfx/logo32.png 320A
 incgraphic gfx/logo33.png 320A
 incgraphic gfx/logo34.png 320A
 incgraphic gfx/logo35.png 320A
 incgraphic gfx/logo36.png 320A
 incgraphic gfx/logo37.png 320A
 incgraphic gfx/logo38.png 320A
 incgraphic gfx/logo39.png 320A

 rem =====================================================================
 rem ** Bank 8 (fixed at $C000): the code and the graphics
 rem =====================================================================
 bank 8
start
 BACKGRND = $00
 rem ** P0: the cave and the title (sonar green), P1: the sub and text,
 rem ** P2: warnings and the hunter (red)
 P0C2 = $C8
 P1C2 = $0E
 P2C2 = $46
 rem ** P3: the prizes (gold), P4: the decoy (cyan)
 P3C2 = $1C
 P4C2 = $AC

 rem ** The math unit ($043F reads $A1) and its trig block ($042F, $A2)
 asm
 lda $043F
 sta tmp
end
 if tmp <> $A1 then goto nomath
 asm
 lda $042F
 sta tmp
end
 if tmp <> $A2 then goto nomath
 asm
 jsr mus_boot
end
 sbest = 0
 rem ** the cave: RANDOM, and some digits for the stick's first push
 trand = 1
 asm
 jsr t_roll
end

title
 rem ** (the title, bank 7: currentbank first, so the NMI's music puts bank
 rem ** 7 back, not some other)
 asm
 lda #MUSIC_BANK
 sta currentbank
end
 goto titlescr bank7

 rem =====================================================================
 rem ** The dive: the stick moves the sub, button 1 pings
 rem =====================================================================
game
 drawwait
 characterset tiles
 P1C2 = $0E
 clearscreen
 asm
 jsr son_init
 jsr far_hud
end
 rem ** (plotmap and plotchars take up to 32 columns: the map's 40 and the
 rem ** status line's in two halves of 20; a column is 4 of MARIA's 160ths)
 plotmap cavemap 0 0 0 20 23 0 0 40
 plotmap cavemap 0 80 0 20 23 20 0 40
 plotchars hudl 1 0 23 20
 plotchars hudr 1 80 23 20
 savescreen
 fireheld = 1 : fire2held = 1 : click = 0
 pingv = 0 : echov = 0 : chirp = 0
 gover = 0 : dread = 0 : sting = 0 : won = 0 : hpv = 0 : linger = 0 : boom = 0
 why = 0 : gtimer = 0
 gosub music
gameloop
 restorescreen
 frm = frm + 1
 if gover then goto caught
 jj = 0
 if joy0up then jj = jj | 1
 if joy0down then jj = jj | 2
 if joy0left then jj = jj | 4
 if joy0right then jj = jj | 8
 sjoy = jj
 asm
 jsr son_move
 jsr far_frame
end
 if sevent then gosub event
 if hpsnd then gosub hping
 tmp = frm & 15
 if tmp = 0 && won = 0 then gosub music
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then fireheld = 1 : gosub ping
 rem ** button 2: a decoy
 if !joy0fire0 then fire2held = 0
 if joy0fire0 && fire2held = 0 then fire2held = 1 : gosub drop
 gosub sounds
 rem ** the sub (its sprite's corner: 4 left of and 4 above its centre)
 tmp = subx - 4 : sy = suby - 4
 if sface then plotsprite sub_l 1 tmp sy else plotsprite sub_r 1 tmp sy
 rem ** the hunter's blip, where a ping caught it (flickering as it fades)
 if hblipt = 0 then goto drawn
 tmp = frm & 2
 if hblipt < 20 && tmp then goto drawn
 tmp = hblipx - 4 : sy = hblipy - 4
 if hblipf then plotsprite hunter_l 2 tmp sy else plotsprite hunter_r 2 tmp sy
drawn
 rem ** the hunter's bearing, its ping from elsewhere: red dots by the
 rem ** sub, pointing the way, more the nearer it is (flickering as they
 rem ** fade)
 if bt = 0 then goto drawb
 tmp = frm & 2
 if bt < 30 && tmp then goto drawb
 for slot = 0 to 3
 if slot < bn then tmp = bxs[slot] - 2 : sy = bys[slot] - 4 : plotsprite pip 2 tmp sy
 next
drawb
 rem ** the prizes the ring has reached (gold, flickering as they fade)
 for slot = 0 to 3
 if pt[slot] = 0 then goto drawp
 tmp = frm & 2
 if pt[slot] < 25 && tmp then goto drawp
 tmp = px[slot] - 2 : sy = py[slot] - 4
 plotsprite gem 3 tmp sy
drawp
 next
 rem ** the decoys out in this screen: a dim blink, bright as they ping
 for slot = 0 to 2
 if don[slot] = 0 || dscr[slot] <> sscr then goto drawd
 tmp = frm & 16
 if dflash[slot] = 0 && tmp then goto drawd
 tmp = dx[slot] - 2 : sy = dy[slot] - 4
 plotsprite decoy 4 tmp sy
drawd
 next
 drawscreen
 if switchreset then goto title
 goto gameloop

 rem ** the end of a dive (why: 1 caught, 2 out of air, 3 all the prizes
 rem ** home): the sub where it was (caught: the hunter on it), the
 rem ** sounds dying (no clicks, no pips), and 2.5 seconds on, the ending
caught
 gosub sounds
 tmp = subx - 4 : sy = suby - 4
 if sface then plotsprite sub_l 1 tmp sy else plotsprite sub_r 1 tmp sy
 jj = frm & 4
 if jj && why = 1 then plotsprite hunter_r 2 tmp sy
 drawscreen
 if switchreset then goto title
 gtimer = gtimer + 1
 if gtimer < 150 then goto gameloop

 asm
 lda #MUSIC_BANK
 sta currentbank
end
 goto finale bank7

ping
 asm
 jsr far_ping
end
 pingv = 12 : pingf = 5
 return
drop
 asm
 jsr far_drop
end
 return

 rem ** the news: the status line, and a sound (1 a prize, 2 prizes
 rem ** returned, 3 all of them; 4 a new screen: just the status line;
 rem ** the hunter's: 5 caught, 6 it came into the sub's screen, 7 the first
 rem ** contact)
event
 if sevent = 5 then goto evcaught
 if sevent = 13 then goto evnoair
 asm
 jsr far_hud
end
 if sevent = 1 then chirp = 16
 if sevent = 2 then chirp = 40
 if sevent = 3 then chirp = 60 : won = 1 : why = 3 : gover = 1 : gtimer = 0 : fireheld = 1
 if sevent = 6 then dread = 90
 if sevent = 7 then sting = 40
 if sevent = 8 then chirp = 6
 if sevent = 9 then pingv = 6 : pingf = 3
 if sevent = 10 then sting = 40 : dread = 60
 if sevent = 14 then boom = 45
 sevent = 0
 return
evnoair
 asm
 jsr far_noair
end
 why = 2
 goto evover
evcaught
 asm
 jsr far_caught
end
 why = 1
evover
 gover = 1 : fireheld = 1 : sting = 60 : dread = 120 : pingv = 0 : gtimer = 0
 hblipt = 0
 asm
 jsr mus_off
end
 sevent = 0
 return

 rem ** the hunter's ping: loud in the sub's screen, faint from elsewhere
hping
 hpf = 12 : hpv = 9
 if hpsnd = 2 then hpv = 15
 hpsnd = 0
 return

 rem ** the music, every 16 frames: the dive, its voices opening and its
 rem ** key falling with the depth (the screen's row: divemask, divekey);
 rem ** once the hunter's near and after the sub (the chase; making for
 rem ** where the sub was, within 60 cells), the hunt, its voices
 rem ** opening as the hunter closes in (the straight line between them, in
 rem ** cells: huntmask). The hunt lingers 8 seconds after the
 rem ** hunter stops (linger: 30 x 16 frames), so it doesn't flicker. The
 rem ** voices and the key change at the next bar line (asm/sound.asm).
 rem ** Voices: 1 lead, 2 bass, 4 harmony, 8 pad, 16 drums, 32 hats.
music
 if hstate = 1 then linger = 30 : goto musichunt
 if hstate = 3 && hlen < 60 then linger = 30 : goto musichunt
 if linger then linger = linger - 1 : goto musichunt
 tmp = ssy
 if tmp > 2 then tmp = 2
 musmask = divemask[tmp] : mustrans = divekey[tmp]
 asm
 lda #MUS_DIVE
 jsr mus_call
end
 return
musichunt
 asm
 jsr far_len
end
 tmp = 0
 if hlen < 32 then tmp = 1
 if hlen < 16 then tmp = 2
 musmask = huntmask[tmp] : mustrans = 0
 asm
 lda #MUS_HUNT
 jsr mus_call
end
 return
 rem ** all the prizes home: the theme, all of it
musichome
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_TITLE
 jsr mus_call
end
 return

 rem ** the shallows: bass and hats (a pulse and a tick); deeper: the pad
 rem ** and the drums too; the deep: everything (one POKEY: bass, then bass
 rem ** and drums, then the lead too)
 data divemask
 $22, $3A, $3F
end
 rem ** and down a key as it goes: the shallows as written, then down a
 rem ** minor third, then down a fourth (negative: 256 - n)
 data divekey
 0, 253, 251
end
 rem ** heard, far: drums, bass, hats; nearer: harmony; close: everything
 data huntmask
 $32, $36, $3F
end

 rem ** the ping: a pure tone that falls and fades (TIA 0); the echo: a
 rem ** low click for the walls the ring reaches this frame, lower the
 rem ** farther the ring has gone (TIA 1); a chirp (TIA 0, over the ping):
 rem ** a rising tone for a prize, a warble for prizes returned. The
 rem ** hunter's: a sting (TIA 0, over everything), a harsh falling buzz;
 rem ** the dread (TIA 1, over the echo), a low rumble that swells and fades
sounds
 if sting = 0 then goto sounds0
 sting = sting - 1
 tmp = sting / 2
 AUDC0 = 3 : AUDF0 = 31 - tmp : AUDV0 = 12
 if sting = 0 then AUDV0 = 0
 goto sounds2
sounds0
 rem ** a decoy got the hunter: a deep boom (TIA 0, over the rest)
 if boom = 0 then goto sounds0a
 boom = boom - 1
 tmp = boom / 3
 AUDC0 = 8 : AUDF0 = 31 - tmp : AUDV0 = tmp
 if boom = 0 then AUDV0 = 0
 goto sounds2
sounds0a
 rem ** the hunter's ping (TIA 0, over the chirps and the sub's ping): a
 rem ** long, low "bwoong" that falls and fades (lower and longer than the
 rem ** sub's: TIA's low pure tone, 3 frames a step)
 if hpv = 0 then goto sounds0b
 AUDC0 = 12 : AUDF0 = hpf : AUDV0 = hpv
 tmp = frm & 3
 if tmp = 0 then hpv = hpv - 1 : hpf = hpf + 1
 if hpv = 0 then AUDV0 = 0
 goto sounds2
sounds0b
 if chirp = 0 then goto sounds1
 chirp = chirp - 1
 tmp = chirp & 7
 AUDC0 = 12 : AUDF0 = tmp + 4 : AUDV0 = 10
 if chirp = 0 then AUDV0 = 0
 goto sounds2
sounds1
 if pingv = 0 then AUDV0 = 0 : goto sounds2
 AUDC0 = 4 : AUDF0 = pingf : AUDV0 = pingv
 tmp = frm & 1
 if tmp then pingv = pingv - 1 : pingf = pingf + 1
sounds2
 if dread = 0 then goto sounds3
 dread = dread - 1
 tmp = dread / 8
 if tmp > 8 then tmp = 15 - tmp
 AUDC1 = 15 : AUDF1 = 31 : AUDV1 = tmp
 return
sounds3
 rem ** the chase: the hunter's clicks, faster as it nears (TIA 1, over
 rem ** the echo)
 if gover then goto sounds5
 if hstate = 1 then goto clicks
 if hstate <> 3 || hlen >= 60 then goto sounds4
clicks
 if click then click = click - 1
 if click > 1 then goto sounds4
 AUDC1 = 8 : AUDF1 = 1 : AUDV1 = 10
 if click = 0 then click = hlen / 2 : click = click + 6
 return
sounds4
 rem ** an air pocket filling the sub's air: bubbles (TIA 1, over the pip)
 if !sfill then goto sounds4a
 tmp = rand & 7
 AUDC1 = 4 : AUDF1 = tmp + 6 : AUDV1 = 0
 tmp = frm & 2
 if tmp then AUDV1 = 7
 return
sounds4a
 rem ** the air low: a pip every half second (TIA 1, over the echo)
 if sair >= 40 then goto sounds5
 tmp = frm & 31
 if tmp > 2 then goto sounds5
 AUDC1 = 4 : AUDF1 = 6 : AUDV1 = 8
 return
sounds5
 if shits then echov = shits : echof = sdist / 8 : echof = echof + 12
 if echov > 6 then echov = 6
 AUDC1 = 12 : AUDF1 = echof : AUDV1 = echov
 if echov then echov = echov - 1
 return

nomath
 clearscreen
 plotchars 'SONAR NEEDS THE ASTROCART' 2 30 9
 plotchars 'MATH UNIT (VERSION 2)' 2 38 11
 drawscreen
nomathloop
 drawscreen
 goto nomathloop

 rem ** the NMI's: a frame of music, bank 7 switched in to play it, and the
 rem ** bank that was in put back
userinterrupt
 asm
 lda currentbank
 pha
 lda #MUSIC_BANK
 sta $8000
 jsr snd_tick
 pla
 sta $8000
 rts
end

 inline sonar.asm
 inline nav.asm
 inline gen.asm
 inline world.asm

 rem ** The graphics. The tiles first: a map's codes count from the start
 rem ** of the graphics block, so tile codes 0-91 are the tiles
 rem ** (tools/gfx.py), and the font's follow
 incgraphic gfx/tiles.png 320A
 incgraphic gfx/menufont.png 320A
 incgraphic gfx/sub_r.png 320A
 incgraphic gfx/sub_l.png 320A
 incgraphic gfx/hunter_r.png 320A
 incgraphic gfx/hunter_l.png 320A
 incgraphic gfx/gem.png 320A
 incgraphic gfx/decoy.png 320A
 incgraphic gfx/pip.png 320A
