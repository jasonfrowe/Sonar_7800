 rem ** Sonar 7800
 rem ** A submarine in a pitch-black cave: each sonar ping casts rays that
 rem ** light up the walls they hit. Dive from the surface, find the prizes
 rem ** across the caves, bring them back up. See docs/DESIGN.md.
 rem ** Needs the AstroCart math unit and its trig block ($0420-$043F,
 rem ** docs/MATHUNIT.md).
 rem **
 rem ** The world (caves/world.txt, tools/cave.py: gen/world*.asm) is a grid
 rem ** of screens; asm/sonar.asm has the screen's tile map, the sub, the
 rem ** ping ring, the fade and the status line; asm/wave.asm sound that
 rem ** travels through the water; asm/hunter.asm the hunter, far away at
 rem ** first, that hunts by sound, chasing noisily or lying in ambush;
 rem ** asm/decoy.asm the decoys. The music (asm/sound.asm, tools/music.py:
 rem ** two POKEYs, or one) lives in bank 7: the theme, the dive (it builds
 rem ** as the sub goes deeper) and the hunt (it builds as the hunter closes
 rem ** in). The effects are the TIA's.

 rem ** 128K SuperGame with 16K of RAM at $4000 (the sound field: wave.asm).
 rem ** Banks 1-6 switched in at $8000: the world's screens (son_load and
 rem ** wave_init switch them in). Bank 7: the music and its player (the NMI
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
 dim bx1 = $7086
 dim by1 = $7087
 dim bx2 = $7088
 dim by2 = $7089
 dim boom = $708A
 dim dleft = $7050
 dim don = $7051
 dim dscr = $7054
 dim dx = $7057
 dim dy = $705A
 dim dflash = $7069
 dim hblipf = $706C
 dim honscr = $27FB
 dim sair = $707E
 dim sscr = $27D8
 dim px = $7030
 dim py = $7034
 dim pt = $7038

 rem =====================================================================
 rem ** Banks 1-6: the world's screens (tools/cave.py: 17 to a bank)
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
 inline wave.asm
 inline hunter.asm
 inline decoy.asm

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

title
 drawwait
 characterset menufont
 P1C2 = $0E
 clearscreen
 plotchars 'S O N A R' 0 62 6
 plotchars 'A PING IN THE DARK' 1 44 9
 plotchars 'FIND THE PRIZES IN THE CAVES' 1 24 12
 plotchars 'AND BRING THEM TO THE SURFACE' 1 22 13
 savescreen
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_TITLE
 jsr mus_call
end
 fireheld = 1
titleloop
 restorescreen
 frm = frm + 1
 tmp = frm & 32
 if tmp then plotchars 'PRESS FIRE' 0 60 18
 drawscreen
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then goto game
 goto titleloop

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
 jsr son_hud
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
 jsr son_tick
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
 rem ** the hunter's bearing, its ping from elsewhere: two red dots by
 rem ** the sub, pointing the way (flickering as they fade)
 if bt = 0 then goto drawb
 tmp = frm & 2
 if bt < 30 && tmp then goto drawb
 tmp = bx1 - 2 : sy = by1 - 4
 plotsprite pip 2 tmp sy
 tmp = bx2 - 2 : sy = by2 - 4
 plotsprite pip 2 tmp sy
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

 rem =====================================================================
 rem ** The ending: lost (caught, or out of air) or won (all the prizes
 rem ** home), the prizes brought home; fire goes back to the title
 rem =====================================================================
finale
 drawwait
 AUDV0 = 0 : AUDV1 = 0
 characterset menufont
 P1C2 = $0E
 clearscreen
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
 jsr son_hud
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
 jsr son_noair
end
 why = 2
 goto evover
evcaught
 asm
 jsr son_caught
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
 rem ** once the hunter's after the sub (the chase, tracking), the hunt, its
 rem ** voices opening as the hunter closes in (the straight line between
 rem ** them, in cells: huntmask). The hunt lingers 8 seconds after the
 rem ** hunter stops (linger: 30 x 16 frames), so it doesn't flicker. The
 rem ** voices and the key change at the next bar line (asm/sound.asm).
 rem ** Voices: 1 lead, 2 bass, 4 harmony, 8 pad, 16 drums, 32 hats.
music
 if hstate = 1 || hstate = 3 then linger = 30 : goto musichunt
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
 if hstate <> 1 && hstate <> 3 then goto sounds4
 if click then click = click - 1
 if click > 1 then goto sounds4
 AUDC1 = 8 : AUDF1 = 1 : AUDV1 = 10
 if click = 0 then click = hlen / 2 : click = click + 6
 return
sounds4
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
 inline waveinit.asm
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
