; Sonar: the world's screens, the sub, the ping, the fade and the status
; line (docs/DESIGN.md).
;
; The screen's tile map is RAM at $2200 (40 x 23), which MARIA reads live
; (sonar.bas plots it once with plotmap). A tile code is shape * 4 + level
; (tools/gfx.py): shape 0 water, 1-19 rock by water, 20 a prize, 21 the
; surface, 22 solid rock (never drawn). Lighting a cell is code | 3, fading
; it code - 1: levels 3 and 2 dim a step every fade pass, level 1 every
; FADE_OUT + 1th, to dark. The map holds everything the game tests (the
; rock, the prizes, the surface): the world's ROM (gen/worldN.asm, banks
; 1-7) is only read when the sub enters a screen.
;
; Coordinates: x in MARIA's 160ths (a cell is 4 wide), y in lines (a cell
; is 8 tall); both 8.8 fixed point (the low byte the fraction).
;
;   son_init    a new dive: the start screen, nothing collected
;   son_load    screen A into the map, dark (its bank switched in to read it)
;   son_move    the sub: the stick (s_joy) pushes, the water drags, the
;               rock stops it; through a screen's edge to the next; picks
;               up prizes, returns them at the surface (s_event)
;   (son_ping, son_tick, son_hud and the endings' lines: screen.asm, bank 7)
;   hun_spot    the hunter caught in a ping or the engine's glow (the blip)
;   far_...     calls into bank 7 (hunter.asm, wave.asm, decoy.asm): bank 7
;               switched in, and back

MAP      = $2200
ROWS     = 23
HUD      = $2598   ; the status line: 40 character codes
; the rays: x, y and their steps, 8.8 (rxh = $FF: the ray's done)
rxl      = $25C0
rxh      = $2600
ryl      = $2640
ryh      = $2680
rdxl     = $26C0
rdxh     = $2700
rdyl     = $2740
rdyh     = $2780
NRAYS    = 64
s_ping   = $27C0   ; steps the ring has left (0: no ping)
s_fade   = $27C1   ; the row the fade dims next
s_hits   = $27C2   ; walls the rays reached this frame (the echo)
s_subxl  = $27C3   ; the sub's centre, 8.8
s_subx   = $27C4
s_subyl  = $27C5
s_suby   = $27C6
s_vxl    = $27C7   ; its velocity, 8.8, signed
s_vxh    = $27C8
s_vyl    = $27C9
s_vyh    = $27CA
s_joy    = $27CB   ; the stick: 1 up, 2 down, 4 left, 8 right
s_ray    = $27CC
s_cx     = $27CD
s_cy     = $27CE
s_t0     = $27CF
s_t1     = $27D0
s_t2     = $27D1
s_dist   = $27D2   ; how far the ring has gone (steps)
s_ftick  = $27D3
s_face   = $27D4   ; 0 right, 1 left
s_nxl    = $27D5   ; son_move's new position
s_nxh    = $27D6
s_pass   = $27D7   ; the fade's passes over the map
s_scr    = $27D8   ; the screen the sub is in
s_sx     = $27D9   ; its column and row in the world
s_sy     = $27DA
s_held   = $27DB   ; prizes aboard
s_back   = $27DC   ; prizes returned to the surface
s_event  = $27DD   ; the news (sonar.bas clears it): 1 a prize, 2 prizes
                   ; returned, 3 all of them, 4 the status line (a new
                   ; screen, the air), 13 out of air; the hunter's
                   ; (hunter.asm): 5 it caught the sub, 6 it came into the
                   ; sub's screen, 7 the first contact
s_got    = $6CE8   ; [8] the prizes collected, a bit each (up to 64)
s_warp   = $27E2   ; (for tests) a screen to load before the next move
                   ; ($FF: none)
ss_wx    = $701B   ; (the cart's RAM) son_solid's world column
s_ox     = $702A   ; a ping's origin (160ths, lines): the sub, or a decoy
s_oy     = $702B
; the prizes in the sub's screen not yet taken (up to 4): their places, how
; long they show (frames), which prize, and the step of the ping's ring
; that reaches them
p_x      = $7030   ; [4]
p_y      = $7034   ; [4]
p_t      = $7038   ; [4]
p_id     = $703C   ; [4] ($FF: none)
p_step   = $7040   ; [4]
; the air pockets in the sub's screen (up to POCKET_SLOTS): their middle
; cells, and the step of the ping's ring that reaches them
a_cx     = $70D0   ; [4] ($FF: none)
a_cy     = $70D4   ; [4]
a_step   = $70D8   ; [4]
POCKET_SLOTS = 4
s_air    = $707E   ; the air left (AIR_MAX full; 0: the dive's over)
s_airc   = $707F   ; frames to the next unit of air used
s_fill   = $70CB   ; 1 while an air pocket's filling the sub's air (its sound)
s_surf   = $7090   ; 1 while the sub's at the surface or in an air pocket
                   ; (no air used)
s_mp     = $FC     ; zero page (BASIC's w, x): a map row
s_cp     = $FE     ; (y, z): the world's ROM

MU_X     = $0420   ; the trig block: write X, Y, T; read XR, YR
MU_Y     = $0422
MU_T     = $0424
MU_RND   = $043E
BANKSEL  = $8000   ; SuperGame: the bank at $8000

PING_STEPS = 90    ; 4 lines a step: 360 lines, past any wall
STEP     = $0800   ; a ray's step: 8.0 lines (a cell), taken every other
                   ; frame (half the rays a frame: the ring spreads 4
                   ; lines a frame, at half the cost)
ACCX     = 5       ; the stick's push a frame (1/256ths): x (160ths)
ACCY     = 10      ; and y (lines: twice as fine)
FADE_OUT = 3       ; (a mask) level 1 lasts 3-4 passes: a pass is 46 frames
PRIZE_T  = 100     ; frames a prize shows after the ring reaches it
AIR_MAX  = 250     ; units of air, AIR_STEP frames each: 10 minutes (the
AIR_STEP = 144     ; surface fills it at once, an air pocket a unit a frame)
SH_PRIZE = 20      ; shapes
SH_SURF  = 21
SH_ROCK  = 22
SH_AIR   = 23      ; an air pocket (water: lit and faded like the walls)
TEXTBASE = menufont - tiles   ; the font's glyph 0, as a code (its glyph
                              ; N is ASCII N: alphachars ASCII)
CH_0     = 48                 ; characters
CH_1     = 49
CH_A     = 65
CH_HELD  = 1                  ; the status line's icons (tools/gfx.py's ICONS)
CH_HOME  = 2
CH_DECOY = 3
CH_SECTOR = 4
CH_AIR   = 5
CH_FULL  = 6                  ; a block of air
CH_EMPTY = 7                  ; none

; the music (sound.asm, in bank 7): the game's calls switch bank 7 in and
; back (the NMI's snd_tick does too: sonar.bas's userinterrupt)
MUSIC_BANK = 6     ; bank 7, for $8000
m_save   = $701A   ; (the cart's RAM) the bank that was in

; start song A, unless it's playing already
mus_call
    pha
    jsr mus_in
    pla
    jsr mus_ensure
    jmp mus_out
; the music off
mus_off
    jsr mus_in
    jsr mus_stop
    jmp mus_out
; the player's start: the POKEYs found, the effects left to sonar.bas
mus_boot
    jsr mus_in
    jsr snd_init
    lda #0
    sta sfx_on
    sta mus_ptrans
    lda #$3F
    sta mus_pmask
    jmp mus_out
mus_in
    lda currentbank
    sta m_save
    lda #MUSIC_BANK
    sta currentbank
    sta BANKSEL
    rts
mus_out
    lda m_save
    sta currentbank
    sta BANKSEL
    rts

; s_mp to map row A (0-22)
son_rowptr
    tax
    lda map_lo,x
    sta s_mp
    lda map_hi,x
    sta s_mp+1
    rts

son_init
    lda #0
    sta s_held
    sta s_back
    sta s_event
    ldx #7
si_got
    sta s_got,x
    dex
    bpl si_got
    sta s_face
    sta s_vxl
    sta s_vxh
    sta s_vyl
    sta s_vyh
    sta s_subxl
    sta s_subyl
    lda #$FF
    sta s_warp
    lda #AIR_MAX
    sta s_air
    lda #AIR_STEP
    sta s_airc
    ; the cave (its seed, g_seed: the title's), and the sub at its start
    jsr gen_world
    lda g_x
    sta s_subx
    lda g_y
    sta s_suby
    lda #$FF           ; (a new window: son_load builds it)
    sta f_wc
    lda g_scr
    jsr son_load
    jmp far_init

; screen A into the map (dark): its two rooms (each from its bank), the
; prizes not yet collected and the air pockets laid over; the ping stopped
son_load
    sta s_scr
    ldx #0
sl_div
    cmp #WORLD_COLS
    bcc sl_divd
    sbc #WORLD_COLS
    inx
    bne sl_div
sl_divd
    sta s_sx
    stx s_sy
    ; the sound field's window, round this screen (moved: rebuilt)
    jsr wave_window
    lda #0
    sta s_t1           ; (the room: left, then right)
sl_room
    lda s_scr
    asl
    ora s_t1
    tax
    lda g_map,x
    tax
    lda rm_bank,x
    sta currentbank
    sta BANKSEL
    lda rm_lo,x
    sta s_cp
    lda rm_hi,x
    sta s_cp+1
    lda s_t1
    beq sl_m
    lda #ROOM_W
sl_m
    clc
    adc #<MAP
    sta s_mp
    lda #>MAP
    adc #0
    sta s_mp+1
    lda #ROWS
    sta s_t0
sl_row
    ldy #ROOM_W-1
sl_cell
    lda (s_cp),y
    sta (s_mp),y
    dey
    bpl sl_cell
    lda s_cp
    clc
    adc #ROOM_W
    sta s_cp
    bcc sl_c
    inc s_cp+1
sl_c
    lda s_mp
    clc
    adc #40
    sta s_mp
    bcc sl_m2
    inc s_mp+1
sl_m2
    dec s_t0
    bne sl_row
    inc s_t1
    lda s_t1
    cmp #2
    bne sl_room
    ; the prizes here not yet collected
    ldx #NPRIZES-1
sl_prize
    lda prz_scr,x
    cmp s_scr
    bne sl_pnext
    jsr son_gotx
    bne sl_pnext
    stx s_t0
    lda prz_cy,x
    jsr son_rowptr
    ldx s_t0
    ldy prz_cx,x
    lda #SH_PRIZE*4
    sta (s_mp),y
sl_pnext
    dex
    bpl sl_prize
    ; and the air pockets: three cells each
    ldx #NPOCKETS-1
sl_pock
    lda pk_scr,x
    cmp s_scr
    bne sl_knext
    stx s_t0
    lda pk_cy,x
    jsr son_rowptr
    ldx s_t0
    ldy pk_cx,x
    lda #SH_AIR*4
    dey
    sta (s_mp),y
    iny
    sta (s_mp),y
    iny
    sta (s_mp),y
sl_knext
    dex
    bpl sl_pock
    lda #0
    sta s_ping
    sta s_fade
    sta h_blipt        ; (the hunter's blip was the last screen's)
    ; the prizes here, not yet taken: a slot each (up to 4), dark
    ldy #3
    lda #$FF
sl_clr
    sta p_id,y
    dey
    bpl sl_clr
    lda #0
    sta s_t2
    ldx #NPRIZES-1
sl_slot
    lda prz_scr,x
    cmp s_scr
    bne sl_snext
    jsr son_gotx
    bne sl_snext
    ldy s_t2
    cpy #4
    bcs sl_snext
    txa
    sta p_id,y
    lda prz_cx,x
    asl
    asl
    adc #2
    sta p_x,y
    lda prz_cy,x
    asl
    asl
    asl
    adc #4
    sta p_y,y
    lda #0
    sta p_t,y
    lda #$FF
    sta p_step,y
    inc s_t2
sl_snext
    dex
    bpl sl_slot
    ; the air pockets here: a slot each (up to POCKET_SLOTS)
    ldy #POCKET_SLOTS-1
    lda #$FF
sl_aclr
    sta a_cx,y
    dey
    bpl sl_aclr
    iny
    ldx #NPOCKETS-1
    bmi sl_aout
sl_aslot
    lda pk_scr,x
    cmp s_scr
    bne sl_anext
    lda pk_cx,x
    sta a_cx,y
    lda pk_cy,x
    sta a_cy,y
    lda #$FF
    sta a_step,y
    iny
    cpy #POCKET_SLOTS
    bcs sl_aout
sl_anext
    dex
    bpl sl_aslot
sl_aout
    rts

; the air pocket at column Y of the row in s_mp lit, and its cells either
; side (Y may be at the row's ends)
son_plit
    dey
    ldx #3
pl_lit
    cpy #40
    bcs pl_next
    lda (s_mp),y
    cmp #SH_AIR*4
    bcc pl_next
    ora #3
    sta (s_mp),y
pl_next
    iny
    dex
    bne pl_lit
    rts

; A = prize X's collected bit (Z clear if it's collected); X kept
son_gotx
    txa
    lsr
    lsr
    lsr
    tay
    txa
    and #7
    sta s_t1
    lda s_got,y
    ldy s_t1
    and bitmask,y
    rts

; the cell at (s_cx 160ths, s_cy lines): its code in A, Y its column,
; s_mp its row. Off the screen, the edge's cell (the way through to the
; next screen)
son_cell
    lda s_cy
    cmp #ROWS*8
    bcc sc_yok
    cmp #220
    lda #0
    bcs sc_y0
    lda #ROWS*8-1
sc_y0
    sta s_cy
sc_yok
    lda s_cx
    cmp #160
    bcc sc_xok
    cmp #208
    lda #0
    bcs sc_x0
    lda #159
sc_x0
    sta s_cx
sc_xok
    lda s_cy
    lsr
    lsr
    lsr
    jsr son_rowptr
    lda s_cx
    lsr
    lsr
    tay
    lda (s_mp),y
    rts

; A = 0 if the point (s_cx 160ths, s_cy lines) is water (water, a prize,
; the surface), 1 if it's rock. In the screen, the map says; just off it,
; the next screen's cell, from the world's ROM (son_romread)
son_solid
    lda s_cx
    cmp #160
    bcs ss_off
    lda s_cy
    cmp #ROWS*8
    bcs ss_off
    jsr son_cell
    beq ss_no
    lsr
    lsr
    cmp #SH_PRIZE
    beq ss_no
    cmp #SH_SURF
    beq ss_no
    cmp #SH_AIR
    beq ss_no
ss_yes
    lda #1
    rts
ss_no
    lda #0
    rts
ss_off
    ; its world column: the screen's first, plus its cell (off the left: -1)
    lda s_cx
    lsr
    lsr
    ldy #0
    ldx s_cx
    cpx #208
    bcc ss_x1
    sec
    sbc #64
    ldy #$FF
ss_x1
    sty h_t0h
    ldx s_sx
    clc
    adc scr_x40,x
    sta h_t0
    lda h_t0h
    adc scr_x40h,x
    sta h_t0h
    lda h_t0
    cmp #<WORLD_W
    lda h_t0h
    sbc #>WORLD_W
    bcs ss_yes
    ; its world row (off the top: -1)
    lda s_cy
    lsr
    lsr
    lsr
    ldx s_cy
    cpx #220
    bcc ss_y1
    sec
    sbc #32
ss_y1
    ldx s_sy
    clc
    adc scr_y23,x
    cmp #WORLD_H
    bcs ss_yes
    sta h_t1
    jsr son_romread
    cmp #W_ROCK
    beq ss_yes
    lda #0
    rts

son_move
    ; (a test's warp)
    lda s_warp
    cmp #$FF
    beq sm_stick
    jsr son_load
    lda #$FF
    sta s_warp
    lda #4
    sta s_event
sm_stick
    ; the stick
    lda s_joy
    and #4
    beq sm_nl
    lda s_vxl
    sec
    sbc #ACCX
    sta s_vxl
    lda s_vxh
    sbc #0
    sta s_vxh
    lda #1
    sta s_face
sm_nl
    lda s_joy
    and #8
    beq sm_nr
    lda s_vxl
    clc
    adc #ACCX
    sta s_vxl
    lda s_vxh
    adc #0
    sta s_vxh
    lda #0
    sta s_face
sm_nr
    lda s_joy
    and #1
    beq sm_nu
    lda s_vyl
    sec
    sbc #ACCY
    sta s_vyl
    lda s_vyh
    sbc #0
    sta s_vyh
sm_nu
    lda s_joy
    and #2
    beq sm_nd
    lda s_vyl
    clc
    adc #ACCY
    sta s_vyl
    lda s_vyh
    adc #0
    sta s_vyh
sm_nd
    ; the water's drag: v -= v / 32 (toward zero); with the stick let go
    ; in that direction, a slow drift stops
    ldx #0
    jsr sm_drag
    ldx #2
    jsr sm_drag
    lda s_joy
    and #12
    bne sm_xgo
    ldx #0
    jsr sm_still
sm_xgo
    lda s_joy
    and #3
    bne sm_ygo
    ldx #2
    jsr sm_still
sm_ygo
    ; x: move, unless the rock's at the sub's leading edge (then bounce
    ; back, at half speed); only the side it's moving toward is tested, so
    ; it can always back away from a wall
    lda s_subxl
    clc
    adc s_vxl
    sta s_nxl
    lda s_subx
    adc s_vxh
    sta s_nxh
    ldx #3
    lda s_vxh
    bpl sm_xe
    ldx #$FD
sm_xe
    txa
    clc
    adc s_nxh
    sta s_cx
    lda s_suby
    sta s_cy
    jsr son_solid
    bne sm_xhit
    lda s_nxl
    sta s_subxl
    lda s_nxh
    sta s_subx
    jmp sm_y
sm_xhit
    ldx #0
    jsr sm_bounce
sm_y
    lda s_subyl
    clc
    adc s_vyl
    sta s_nxl
    lda s_suby
    adc s_vyh
    sta s_nxh
    ldx #3
    lda s_vyh
    bpl sm_ye
    ldx #$FD
sm_ye
    txa
    clc
    adc s_nxh
    sta s_cy
    lda s_subx
    sta s_cx
    jsr son_solid
    bne sm_yhit
    lda s_nxl
    sta s_subyl
    lda s_nxh
    sta s_suby
    jmp sm_edges
sm_yhit
    ldx #2
    jsr sm_bounce

    ; through a screen's edge: the next screen, the sub where it is in the
    ; world (its centre past the edge: 160ths 160 up, or negative)
sm_edges
    lda s_subx
    cmp #160
    bcc sm_xin
    cmp #208
    bcs sm_left
    sec
    sbc #160
    sta s_subx
    lda s_scr
    clc
    adc #1
    jmp sm_go
sm_left
    clc
    adc #160
    sta s_subx
    lda s_scr
    sec
    sbc #1
    jmp sm_go
sm_xin
    lda s_suby
    cmp #ROWS*8
    bcc sm_cellat
    cmp #220
    bcs sm_up
    sec
    sbc #ROWS*8
    sta s_suby
    lda s_scr
    clc
    adc #WORLD_COLS
    jmp sm_go
sm_up
    clc
    adc #ROWS*8
    sta s_suby
    lda s_scr
    sec
    sbc #WORLD_COLS
sm_go
    jsr son_load
    lda #4
    sta s_event

    ; what the sub's in: a prize (pick it up), the surface (return them)
sm_cellat
    lda #0
    sta s_surf
    sta s_fill
    lda s_subx
    sta s_cx
    lda s_suby
    sta s_cy
    jsr son_cell
    lsr
    lsr
    cmp #SH_PRIZE
    beq sm_prize
    cmp #SH_SURF
    beq sm_surface
    cmp #SH_AIR
    bne sm_out
    ; an air pocket: lit while the sub's in it, no air used, and the air
    ; back, a unit a frame (about 4 seconds from empty)
    jsr son_plit
    lda #1
    sta s_surf
    lda s_air
    cmp #AIR_MAX
    bcs sm_out
    inc s_air
    lda #1
    sta s_fill
    ; (the status line every 8 units, and at full)
    lda s_air
    cmp #AIR_MAX
    beq sm_pshow
    and #7
    bne sm_pout
sm_pshow
    lda s_event
    bne sm_pout
    lda #4
    sta s_event
sm_pout
    rts
sm_surface
    lda #1
    sta s_surf
    ; (the surface: air)
    lda s_air
    cmp #AIR_MAX
    beq sm_aired
    lda #AIR_MAX
    sta s_air
    lda #4
    sta s_event
sm_aired
    lda s_held
    beq sm_out
    clc
    adc s_back
    sta s_back
    lda #0
    sta s_held
    lda #2
    ldx s_back
    cpx #NPRIZES
    bne sm_ev
    lda #3
sm_ev
    sta s_event
sm_out
    rts
sm_prize
    ; (son_cell left Y on the column, s_mp on the row)
    lda #0
    sta (s_mp),y
    sty s_t2
    lda s_cy
    lsr
    lsr
    lsr
    sta s_t0
    ldx #NPRIZES-1
smp_find
    lda prz_scr,x
    cmp s_scr
    bne smp_next
    lda prz_cx,x
    cmp s_t2
    bne smp_next
    lda prz_cy,x
    cmp s_t0
    beq smp_found
smp_next
    dex
    bpl smp_find
    rts
smp_found
    stx s_t1
    txa
    lsr
    lsr
    lsr
    tay
    txa
    and #7
    tax
    lda bitmask,x
    ora s_got,y
    sta s_got,y
    ; (its slot goes: the prize is s_t1)
    ldy #3
smp_slot
    lda p_id,y
    cmp s_t1
    bne smp_snext
    lda #$FF
    sta p_id,y
    lda #0
    sta p_t,y
smp_snext
    dey
    bpl smp_slot
    inc s_held
    lda #1
    sta s_event
    rts

; velocity X (0 x, 2 y): v -= v >> 5, rounded toward zero
sm_drag
    lda s_vxh,x
    sta s_t1
    lda s_vxl,x
    sta s_t0
    ldy #5
smd_sh
    lda s_t1
    cmp #$80
    ror s_t1
    ror s_t0
    dey
    bne smd_sh
    lda s_t1
    bpl smd_pos
    ; (negative: round toward zero)
    inc s_t0
    bne smd_pos
    inc s_t1
smd_pos
    lda s_vxl,x
    sec
    sbc s_t0
    sta s_vxl,x
    lda s_vxh,x
    sbc s_t1
    sta s_vxh,x
    rts

; velocity X: zero if it's under 40/256 either way (the drag, rounded
; toward zero, stops working under 32)
sm_still
    lda s_vxh,x
    beq sms_pos
    cmp #$FF
    bne sms_out
    lda s_vxl,x
    cmp #$D8
    bcc sms_out
    bcs sms_zero
sms_pos
    lda s_vxl,x
    cmp #40
    bcs sms_out
sms_zero
    lda #0
    sta s_vxl,x
    sta s_vxh,x
sms_out
    rts

; velocity X: -v / 2
sm_bounce
    lda s_vxh,x
    cmp #$80
    ror
    sta s_t1
    lda s_vxl,x
    ror
    sta s_t0
    lda #0
    sec
    sbc s_t0
    sta s_vxl,x
    lda #0
    sbc s_t1
    sta s_vxh,x
    rts

; the hunter caught in a ping or the engine's glow: the blip, where it is
; now (s_event 7, the first time: a contact)
hun_spot
    lda h_x
    sta h_blipx
    lda h_y
    sta h_blipy
    lda h_face
    sta h_blipf
    lda #BLIP_T
    sta h_blipt
    lda h_seen
    bne hsp_out
    lda #1
    sta h_seen
    lda #7
    sta s_event
hsp_out
    rts

; calls into bank 7 (the hunter, the wave, the decoys)
far_init
    jsr mus_in
    jsr hun_init
    jsr dec_init
    jmp mus_out
far_frame
    ; (the sound field's window being built: a few rows of it, here in bank
    ; 8, which can switch the world's banks in)
    lda w_state
    cmp #3
    bne ff_built
    jsr wave_build
ff_built
    jsr mus_in
    jsr son_tick
    jsr son_hunt
    jsr wave_tick
    jsr dec_tick
    jmp mus_out
far_ping
    ; the sub's ping: the rays from it, the hunter a screen nearer, and its
    ; sound (and the silence the hunter waits on, broken)
    lda #0
    sta q_t
    lda s_subx
    sta s_ox
    lda s_suby
    sta s_oy
    jsr mus_in
    jsr son_ping
    jsr hun_closer
    jsr hun_hearsub
    jmp mus_out
far_hud
    jsr mus_in
    jsr son_hud
    jmp mus_out
far_caught
    jsr mus_in
    jsr son_caught
    jmp mus_out
far_noair
    jsr mus_in
    jsr son_noair
    jmp mus_out
far_len
    jsr mus_in
    jsr hun_len
    jmp mus_out
far_drop
    jsr mus_in
    jsr dec_drop
    jmp mus_out

bitmask   .byte 1,2,4,8,16,32,64,128

; the map's rows
map_lo
    .byte <(MAP+0),<(MAP+40),<(MAP+80),<(MAP+120),<(MAP+160),<(MAP+200)
    .byte <(MAP+240),<(MAP+280),<(MAP+320),<(MAP+360),<(MAP+400),<(MAP+440)
    .byte <(MAP+480),<(MAP+520),<(MAP+560),<(MAP+600),<(MAP+640),<(MAP+680)
    .byte <(MAP+720),<(MAP+760),<(MAP+800),<(MAP+840),<(MAP+880)
map_hi
    .byte >(MAP+0),>(MAP+40),>(MAP+80),>(MAP+120),>(MAP+160),>(MAP+200)
    .byte >(MAP+240),>(MAP+280),>(MAP+320),>(MAP+360),>(MAP+400),>(MAP+440)
    .byte >(MAP+480),>(MAP+520),>(MAP+560),>(MAP+600),>(MAP+640),>(MAP+680)
    .byte >(MAP+720),>(MAP+760),>(MAP+800),>(MAP+840),>(MAP+880)
