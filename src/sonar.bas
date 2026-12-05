 rem ** Sonar 7800
 rem ** A submarine in a pitch-black cave: each sonar ping casts rays that
 rem ** light up the walls they hit. See docs/DESIGN.md.
 rem ** Needs the AstroCart math unit and its trig block ($0420-$043F,
 rem ** docs/MATHUNIT.md).
 rem **
 rem ** The prototype, step 1: the cave (a tile map in RAM, gen/cave.asm),
 rem ** the sub, the ping ring and the fade (asm/sonar.asm), the ping and
 rem ** echo sounds (the TIA, for now).

 rem ** 144K SuperGame (as Man Yells at Cloud, Cosmic Arc II): bank 1 fixed
 rem ** at $4000 (the code), banks 2-8 switched in at $8000 (for the world's
 rem ** caves, the creatures, the music: docs/DESIGN.md), bank 9 fixed at
 rem ** $C000 (the graphics, where MARIA can always read them).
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

 rem ** asm/sonar.asm's RAM (docs/DESIGN.md)
 dim cavemap = $2200
 dim shits = $27C2
 dim subx = $27C4
 dim suby = $27C6
 dim sjoy = $27CB
 dim sdist = $27D2
 dim sface = $27D4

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
 characterset menufont
 clearscreen
 plotchars 'S O N A R' 0 62 6
 plotchars 'A PING IN THE DARK' 1 44 9
 plotchars 'MATH UNIT: OK' 1 54 14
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
 rem ** The cave: the stick moves the sub, button 1 pings
 rem =====================================================================
game
 drawwait
 characterset tiles
 P1C2 = $1C
 clearscreen
 asm
 jsr son_init
end
 rem ** (plotmap takes up to 32 columns: two halves of 20, of the 40-wide
 rem ** map; a column is 4 of MARIA's 160ths)
 plotmap cavemap 0 0 0 20 24 0 0 40
 plotmap cavemap 0 80 0 20 24 20 0 40
 savescreen
 fireheld = 1 : pingv = 0 : echov = 0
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

 rem ** the ping: a pure tone that falls and fades (TIA 0); the echo: a
 rem ** low click for the walls the ring reaches this frame, lower the
 rem ** farther the ring has gone (TIA 1)
sounds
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
 inline cave.asm

 rem =====================================================================
 rem ** Banks 2-8: free (the world's caves will go here)
 rem =====================================================================
 bank 2
 bank 3
 bank 4
 bank 5
 bank 6
 bank 7
 bank 8

 rem =====================================================================
 rem ** Bank 9 (fixed at $C000): the graphics. The tiles first: a map's
 rem ** codes count from the start of the graphics block, so tile codes
 rem ** 0-83 are the tiles (tools/gfx.py)
 rem =====================================================================
 bank 9
 incgraphic gfx/tiles.png 320A
 incgraphic gfx/menufont.png 320A
 incgraphic gfx/sub_r.png 320A
 incgraphic gfx/sub_l.png 320A
