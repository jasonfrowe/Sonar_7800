; Sonar: the ping's rays, a frame's work (the rays, the fade, the prizes'
; glints, the air), the status line and the endings' lines (docs/DESIGN.md).
; Bank 7's (they use only the RAM and bank 8): sonar.asm's far_ calls
; switch bank 7 in for them, and the hunter and the decoys (bank 7 too)
; call son_ping directly.
;
;   son_ping    a ping from (s_ox, s_oy): 64 rays, turned by the trig block,
;               and when the ring will reach each prize on the screen and
;               the hunter (LEN)
;   son_tick    a frame: the rays step on (lighting what they reach, s_hits
;               the walls), the fade dims a row every other frame, the
;               prizes' glints, the air
;   son_hud     the status line (row 23)
;   son_caught, son_noair, son_endstats  the endings' lines

; a ping from (s_ox, s_oy): each ray's step is (STEP, 0) turned by its
; angle (ray i: i/64 of a turn, plus a random turn for this ping); x is in
; 160ths, so XR / 2. Then each prize in the screen: the trig block's length
; of the way from the ping to it, in steps (4 lines), is the ring's step
; that reaches it: it shows then, through rock or not
son_ping
    lda #<STEP
    sta MU_X
    lda #>STEP
    sta MU_X+1
    lda #0
    sta MU_Y
    sta MU_Y+1
    lda MU_RND
    sta s_t0          ; the random turn, low byte
    lda MU_RND
    and #3
    sta s_t1          ; and its high bits
    ldx #0
sp_ray
    lda s_t0
    sta MU_T
    txa
    asl
    asl
    ora s_t1
    sta MU_T+1
    lda MU_X+1        ; XR / 2: x in 160ths
    cmp #$80
    ror
    sta rdxh,x
    lda MU_X
    ror
    sta rdxl,x
    lda MU_Y
    sta rdyl,x
    lda MU_Y+1
    sta rdyh,x
    lda #$80
    sta rxl,x
    lda s_ox
    sta rxh,x
    lda #$80
    sta ryl,x
    lda s_oy
    sta ryh,x
    inx
    cpx #NRAYS
    bne sp_ray
    lda #PING_STEPS
    sta s_ping
    lda #0
    sta s_dist
    ; the prizes: when the ring reaches each
    ldy #3
sp_prize
    lda p_id,y
    cmp #$FF
    beq sp_pnext
    lda p_x,y
    ldx p_y,y
    jsr sp_len
    sta p_step,y
sp_pnext
    dey
    bpl sp_prize
    ; the air pockets: when the ring reaches each (its middle cell's centre)
    ldy #POCKET_SLOTS-1
sp_pock
    lda a_cx,y
    cmp #$FF
    beq sp_knext
    asl
    asl
    adc #2
    sta s_t1
    lda a_cy,y
    asl
    asl
    asl
    adc #4
    tax
    lda s_t1
    jsr sp_len
    sta a_step,y
sp_knext
    dey
    bpl sp_pock
    ; and the hunter, if it's in the screen: the ring's step that reaches it
    lda #$FF
    sta h_pstep
    lda h_onscr
    beq sp_out
    lda h_x
    sec
    sbc s_ox
    sta s_t0
    lda #0
    sbc #0
    asl s_t0
    rol
    sta MU_X+1
    lda s_t0
    sta MU_X
    lda h_y
    sec
    sbc s_oy
    sta MU_Y
    lda #0
    sbc #0
    sta MU_Y+1
    lda MU_LEN+1
    bne sp_out
    lda MU_LEN
    lsr
    lsr
    clc
    adc #1
    sta h_pstep
sp_out
    rts

; the ring's step that reaches (A 160ths, X lines) from the ping ($FF: too
; far); Y kept
sp_len
    sec                ; dx in lines: (160ths) * 2
    sbc s_ox
    sta s_t0
    lda #0
    sbc #0
    asl s_t0
    rol
    sta MU_X+1
    lda s_t0
    sta MU_X
    txa
    sec
    sbc s_oy
    sta MU_Y
    lda #0
    sbc #0
    sta MU_Y+1
    lda MU_LEN+1
    bne sn_far
    lda MU_LEN
    lsr
    lsr
    clc
    adc #1
    rts
sn_far
    lda #$FF
    rts

son_tick
    lda #0
    sta s_hits
    ; the air, a unit every AIR_STEP frames (the status line every 16);
    ; none used at the surface
    lda s_surf
    bne st_air
    dec s_airc
    bne st_air
    lda #AIR_STEP
    sta s_airc
    lda s_air
    beq st_air
    dec s_air
    bne st_airok
    lda #13
    sta s_event
    bne st_air
st_airok
    lda s_air
    and #15
    bne st_air
    lda #4
    sta s_event
st_air
    ; the prizes' glints fade
    ldy #3
st_pt
    lda p_t,y
    beq st_ptn
    sec
    sbc #1
    sta p_t,y
st_ptn
    dey
    bpl st_pt
    lda s_ping
    bne st_go
    jmp st_fade
st_go
    dec s_ping
    inc s_dist
    ; the ring reaching a prize: it shows
    ldy #3
st_pr
    lda p_id,y
    cmp #$FF
    beq st_prn
    lda p_step,y
    cmp s_dist
    bne st_prn
    lda #PRIZE_T
    sta p_t,y
    lda #8
    sta s_event
st_prn
    dey
    bpl st_pr
    ; the ring reaching an air pocket: it shows, through rock or not
    ldy #POCKET_SLOTS-1
st_pk
    lda a_cx,y
    cmp #$FF
    beq st_pkn
    lda a_step,y
    cmp s_dist
    bne st_pkn
    sty s_t2
    lda a_cy,y
    jsr son_rowptr
    ldy s_t2
    lda a_cx,y
    tay
    jsr son_plit
    ldy s_t2
st_pkn
    dey
    bpl st_pk
    ; the ring reaching the hunter (still in the screen): it shows
    lda h_pstep
    cmp s_dist
    bne st_nh
    lda h_onscr
    beq st_nh
    jsr hun_spot
st_nh
    ; this frame's half of the rays: odd or even
    lda s_dist
    and #1
    tax
st_ray
    lda rxh,x
    cmp #$FF
    bne st_live
    jmp st_next
st_live
    stx s_ray
    ; a step (off the screen: the ray's done)
    lda rxl,x
    clc
    adc rdxl,x
    sta rxl,x
    lda rxh,x
    adc rdxh,x
    sta rxh,x
    cmp #160
    bcs st_out1
    sta s_cx
    lda ryl,x
    clc
    adc rdyl,x
    sta ryl,x
    lda ryh,x
    adc rdyh,x
    sta ryh,x
    cmp #ROWS*8
    bcc st_in
st_out1
    jmp st_dead
st_in
    ; its cell
    lsr
    lsr
    lsr
    sta s_cy
    jsr son_rowptr
    lda s_cx
    lsr
    lsr
    sta s_cx
    ; the hunter, if the ray's crossing it
    lda h_onscr
    beq st_nohun
    lda s_cx
    cmp h_dcx
    bne st_nohun
    lda s_cy
    cmp h_dcy
    bne st_nohun
    jsr hun_spot
st_nohun
    ldy s_cx
    lda (s_mp),y
    beq st_next1
    sta s_t0
    lsr
    lsr
    cmp #SH_PRIZE
    beq st_prize
    cmp #SH_SURF
    beq st_next1
    cmp #SH_ROCK
    beq st_dead
    ; a wall: lit, and the walls beside it brighten a little
    lda s_t0
    ora #3
    sta (s_mp),y
    inc s_hits
    dey
    jsr st_near
    iny
    iny
    jsr st_near
    lda s_cy
    beq st_nup
    sec
    sbc #1
    jsr son_rowptr
    ldy s_cx
    jsr st_near
st_nup
    lda s_cy
    cmp #ROWS-1
    beq st_dead
    clc
    adc #1
    jsr son_rowptr
    ldy s_cx
    jsr st_near
st_dead
    ldx s_ray
    lda #$FF
    sta rxh,x
    bne st_next
st_prize
    ; a prize glints as the ring passes over it
    lda s_t0
    ora #3
    sta (s_mp),y
st_next1
    ldx s_ray
st_next
    inx
    inx
    cpx #NRAYS
    bcs st_fade
    jmp st_ray
st_fade
    ; the fade: a row every other frame, levels 3 and 2 down by one; on
    ; every fourth pass level 1 too, to dark (s_t2: the lowest level that
    ; dims this pass). The surface and the rock (codes 84-91) stay; the air
    ; pockets (92 up) fade like the walls.
    inc s_ftick
    lda s_ftick
    and #1
    bne st_out
    lda #2
    sta s_t2
    lda s_pass
    and #FADE_OUT
    bne st_flow
    lda #1
    sta s_t2
st_flow
    lda s_fade
    jsr son_rowptr
    ldy #39
st_fcell
    lda (s_mp),y
    beq st_fnext
    cmp #SH_SURF*4
    bcc st_fdim
    cmp #SH_AIR*4
    bcc st_fnext
st_fdim
    and #3
    cmp s_t2
    bcc st_fnext
    lda (s_mp),y
    sec
    sbc #1
    sta (s_mp),y
st_fnext
    dey
    bpl st_fcell
    inc s_fade
    lda s_fade
    cmp #ROWS
    bcc st_out
    lda #0
    sta s_fade
    inc s_pass
st_out
    rts

; the wall at column Y of the row in s_mp to level 2, if it's dimmer
; (Y may be off the row's ends: -1 or 40, left alone)
st_near
    cpy #40
    bcs stn_out
    lda (s_mp),y
    beq stn_out
    cmp #SH_PRIZE*4
    bcs stn_out
    sta s_t1
    and #3
    cmp #2
    bcs stn_out
    lda s_t1
    and #$FC
    ora #2
    sta (s_mp),y
stn_out
    rts

; the status line: HELD n   RETURNED n/N   CAVE A1, or the end
son_hud
    lda s_back
    cmp #NPRIZES
    bne sh_play
    ldx #39
sh_won
    lda hud_won,x
    clc
    adc #TEXTBASE
    sta HUD,x
    dex
    bpl sh_won
    rts
sh_play
    ldx #39
sh_copy
    lda hud_text,x
    clc
    adc #TEXTBASE
    sta HUD,x
    dex
    bpl sh_copy
    lda s_held
    ldx #HUD_HELD
    jsr sh_numl
    lda s_back
    ldx #HUD_HOME
    jsr sh_num
    lda #NPRIZES
    ldx #HUD_HOME+3
    jsr sh_numl
    lda d_left
    ldx #HUD_DECOY
    jsr sh_numl
    ; the sector: the screen's column a letter (A west), its row a digit
    ; (0 at the surface)
    lda s_sx
    clc
    adc #TEXTBASE+CH_A
    sta HUD+HUD_SECTOR
    lda s_sy
    clc
    adc #TEXTBASE+CH_0
    sta HUD+HUD_SECTOR+1
    ; the air: 8 blocks, each 32 units (a part-block shows)
    lda s_air
    clc
    adc #31
    ror
    lsr
    lsr
    lsr
    lsr
    sta s_t0
    ldx #0
sh_air
    lda #TEXTBASE+CH_FULL
    cpx s_t0
    bcc sh_ab
    lda #TEXTBASE+CH_EMPTY
sh_ab
    sta HUD+HUD_AIR,x
    inx
    cpx #8
    bne sh_air
    rts
; A (0-99) as two digits at HUD+X, HUD+X+1 (no leading zero)
sh_num
    ldy #0
shn_10
    cmp #10
    bcc shn_1
    sbc #10
    iny
    bne shn_10
shn_1
    clc
    adc #TEXTBASE+CH_0
    sta HUD+1,x
    tya
    beq shn_sp
    clc
    adc #TEXTBASE+CH_0
    sta HUD,x
shn_sp
    rts
; A (0-99) at HUD+X, left-aligned
sh_numl
    cmp #10
    bcs sh_num
    clc
    adc #TEXTBASE+CH_0
    sta HUD,x
    rts

; the status line when the hunter has the sub, or the air's gone
son_caught
    ldx #39
sca_l
    lda hud_caught,x
    clc
    adc #TEXTBASE
    sta HUD,x
    dex
    bpl sca_l
    rts
son_noair
    ldx #39
sna_l
    lda hud_noair,x
    clc
    adc #TEXTBASE
    sta HUD,x
    dex
    bpl sna_l
    rts

; the ending's line, in the status line's buffer (its first 20 columns):
; PRIZES HOME:  n OF  N
son_endstats
    ldx #19
se_l
    lda end_text,x
    clc
    adc #TEXTBASE
    sta HUD,x
    dex
    bpl se_l
    lda s_back
    ldx #12
    jsr sh_num
    lda #NPRIZES
    ldx #18
    jmp sh_num

; the status line: an icon each, then held, home (of all), the decoys, the
; sector, the air's 8 blocks
HUD_HELD = 4       ; (the columns)
HUD_HOME = 9
HUD_DECOY = 18
HUD_SECTOR = 23
HUD_AIR  = 30
hud_text  .byte "   ",CH_HELD,"    ",CH_HOME,"  /     ",CH_DECOY,"    ",CH_SECTOR,"     ",CH_AIR,"           "
hud_won   .byte "  ALL THE PRIZES ARE HOME. WELL DONE!   "
end_text  .byte "PRIZES HOME:    OF  "
hud_noair .byte "  OUT OF AIR. THE DIVE IS OVER. FIRE    "
hud_caught .byte " SOMETHING IN THE DARK FOUND YOU. FIRE  "
