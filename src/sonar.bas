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
 rem ** first, that hunts by sound. The sounds are the TIA's, for now.

 rem ** 128K SuperGame with 16K of RAM at $4000 (the sound field: wave.asm).
 rem ** Banks 1-7 switched in at $8000: the world's screens (son_load and
 rem ** wave_init switch them in). Bank 8, fixed at $C000: all the code (it
 rem ** switches $8000 itself) and the graphics (where MARIA can always read
 rem ** them). Bank 1 starts the program: it goes straight to bank 8.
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

 rem =====================================================================
 rem ** Banks 1-7: the world's screens (tools/cave.py: 17 to a bank)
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
 bank 7
 inline world7.asm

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
 P2C2 = $34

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
 P1C2 = $1C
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
 fireheld = 1 : pingv = 0 : echov = 0 : chirp = 0
 gover = 0 : dread = 0 : sting = 0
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
 jsr wave_tick
 jsr son_hunt
end
 if sevent then gosub event
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then fireheld = 1 : gosub ping
 gosub sounds
 rem ** the sub (its sprite's corner: 4 left of and 4 above its centre)
 tmp = subx - 4 : sy = suby - 4
 if sface then plotsprite sub_l 1 tmp sy else plotsprite sub_r 1 tmp sy
 rem ** the hunter's blip, where a ping caught it (flickering as it fades)
 if hblipt = 0 then goto drawn
 tmp = frm & 2
 if hblipt < 20 && tmp then goto drawn
 tmp = hblipx - 4 : sy = hblipy - 4
 plotsprite hunter 2 tmp sy
drawn
 drawscreen
 if switchreset then goto title
 goto gameloop

 rem ** caught: the sub where it was, the hunter on it, the sounds dying;
 rem ** fire goes back to the title
caught
 gosub sounds
 tmp = subx - 4 : sy = suby - 4
 if sface then plotsprite sub_l 1 tmp sy else plotsprite sub_r 1 tmp sy
 jj = frm & 4
 if jj then plotsprite hunter 2 tmp sy
 drawscreen
 if switchreset then goto title
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then goto title
 goto gameloop

ping
 asm
 jsr son_ping
end
 pingv = 12 : pingf = 5
 return

 rem ** the news: the status line, and a sound (1 a prize, 2 prizes
 rem ** returned, 3 all of them; 4 a new screen: just the status line;
 rem ** the hunter's: 5 caught, 6 it came into the sub's screen, 7 the first
 rem ** contact)
event
 if sevent = 5 then goto evcaught
 asm
 jsr son_hud
end
 if sevent = 1 then chirp = 16
 if sevent = 2 then chirp = 40
 if sevent = 3 then chirp = 120
 if sevent = 6 then dread = 90
 if sevent = 7 then sting = 40
 sevent = 0
 return
evcaught
 asm
 jsr son_caught
end
 gover = 1 : fireheld = 1 : sting = 60 : dread = 120 : pingv = 0
 hblipt = 0
 sevent = 0
 return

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

 inline sonar.asm
 inline wave.asm
 inline hunter.asm
 inline world.asm

 rem ** The graphics. The tiles first: a map's codes count from the start
 rem ** of the graphics block, so tile codes 0-91 are the tiles
 rem ** (tools/gfx.py), and the font's follow
 incgraphic gfx/tiles.png 320A
 incgraphic gfx/menufont.png 320A
 incgraphic gfx/sub_r.png 320A
 incgraphic gfx/sub_l.png 320A
 incgraphic gfx/hunter.png 320A
