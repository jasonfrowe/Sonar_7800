 rem ** Sonar 7800
 rem ** A submarine in a pitch-black cave: each sonar ping casts rays that
 rem ** light up the walls they hit. Dive from the surface, find the prizes
 rem ** across the caves, bring them back up. See docs/DESIGN.md.
 rem ** Needs the AstroCart math unit and its trig block ($0420-$043F,
 rem ** docs/MATHUNIT.md).
 rem **
 rem ** The world (caves/world.txt, tools/cave.py: gen/world*.asm) is a grid
 rem ** of screens; asm/sonar.asm has the screen's tile map, the sub, the
 rem ** ping ring, the fade and the status line. The sounds are the TIA's,
 rem ** for now.

 rem ** 144K SuperGame (as Man Yells at Cloud, Cosmic Arc II): bank 1 fixed
 rem ** at $4000 (the code, the world's tables), banks 2-8 switched in at
 rem ** $8000 (the world's screens: asm/sonar.asm's son_load switches them
 rem ** in), bank 9 fixed at $C000 (the graphics, where MARIA can always
 rem ** read them).
 set romsize 144k
 displaymode 320A
 set zoneheight 8
 set screenheight 192

 characterset menufont
 alphachars ASCII

 BACKGRND = $00
 rem ** P0: the cave and the title (sonar green), P1: the sub and text,
 rem ** P2: warnings (red)
 P0C2 = $C8
 P1C2 = $0E
 P2C2 = $34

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
gameloop
 restorescreen
 frm = frm + 1
 jj = 0
 if joy0up then jj = jj | 1
 if joy0down then jj = jj | 2
 if joy0left then jj = jj | 4
 if joy0right then jj = jj | 8
 sjoy = jj
 asm
 jsr son_move
 jsr son_tick
end
 if sevent then gosub event
 if !joy0fire1 then fireheld = 0
 if joy0fire1 && fireheld = 0 then fireheld = 1 : gosub ping
 gosub sounds
 rem ** the sub (its sprite's corner: 4 left of and 4 above its centre)
 tmp = subx - 4 : sy = suby - 4
 if sface then plotsprite sub_l 1 tmp sy else plotsprite sub_r 1 tmp sy
 drawscreen
 if switchreset then goto title
 goto gameloop

ping
 asm
 jsr son_ping
end
 pingv = 12 : pingf = 5
 return

 rem ** son_move's news: the status line, and a chirp (1 a prize, 2 prizes
 rem ** returned, 3 all of them; 4 a new screen: just the status line)
event
 asm
 jsr son_hud
end
 if sevent = 1 then chirp = 16
 if sevent = 2 then chirp = 40
 if sevent = 3 then chirp = 120
 sevent = 0
 return

 rem ** the ping: a pure tone that falls and fades (TIA 0); the echo: a
 rem ** low click for the walls the ring reaches this frame, lower the
 rem ** farther the ring has gone (TIA 1); a chirp (TIA 0, over the ping):
 rem ** a rising tone for a prize, a warble for prizes returned
sounds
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
 inline world.asm

 rem =====================================================================
 rem ** Banks 2-8: the world's screens (tools/cave.py: 17 to a bank)
 rem =====================================================================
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
 bank 8
 inline world8.asm

 rem =====================================================================
 rem ** Bank 9 (fixed at $C000): the graphics. The tiles first: a map's
 rem ** codes count from the start of the graphics block, so tile codes
 rem ** 0-91 are the tiles (tools/gfx.py), and the font's follow
 rem =====================================================================
 bank 9
 incgraphic gfx/tiles.png 320A
 incgraphic gfx/menufont.png 320A
 incgraphic gfx/sub_r.png 320A
 incgraphic gfx/sub_l.png 320A
