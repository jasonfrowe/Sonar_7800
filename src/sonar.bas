 rem ** Sonar 7800
 rem ** A submarine in a pitch-black cave: each sonar ping casts rays that
 rem ** light up the walls they hit. See docs/DESIGN.md.
 rem ** Needs the AstroCart math unit and its trig block ($0420-$043F,
 rem ** docs/MATHUNIT.md).
 rem **
 rem ** For now: the hardware check and a title. The game starts with the
 rem ** prototype (docs/DESIGN.md, "First prototype").

 set romsize 32k
 displaymode 320A
 set zoneheight 8
 set screenheight 192

 incgraphic gfx/menufont.png 320A
 characterset menufont
 alphachars ASCII

 BACKGRND = $00
 rem ** P0: the title (sonar green), P1: text (white), P2: warnings (red)
 P0C2 = $C8
 P1C2 = $0E
 P2C2 = $34

 dim tmp = a
 dim frm = b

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
 clearscreen
 plotchars 'S O N A R' 0 62 6
 plotchars 'A PING IN THE DARK' 1 44 9
 plotchars 'MATH UNIT: OK' 1 54 14
 savescreen
titleloop
 restorescreen
 frm = frm + 1
 tmp = frm & 32
 if tmp then plotchars 'COMING SOON' 0 58 18
 drawscreen
 goto titleloop

nomath
 clearscreen
 plotchars 'SONAR NEEDS THE ASTROCART' 2 30 9
 plotchars 'MATH UNIT (VERSION 2)' 2 38 11
 drawscreen
nomathloop
 drawscreen
 goto nomathloop
