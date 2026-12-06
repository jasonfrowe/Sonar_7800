; Sonar: the world's cells, and the hunter's paths (docs/DESIGN.md). Bank
; 8: it switches in the rooms' banks to read them.
;
; The hunter goes Pac-Man style (hunter.asm): along defined paths, room to
; room. Each room (tools/navlib.py, built into it by tools/cave.py) has a
; hub, and from each of its openings' mouths a few waypoints to the hub;
; and lookouts, more paths from the hub, so its paths see the room. Its
; route through a room is the waypoints from where it came in (an opening,
; the hub, a lookout) to where it's going, as world cells (n_px...); the
; room to go on to, from a breadth-first search over the rooms (h_rd: each
; room's rooms to the target, by the cave's openings, g_mask).
;
;   w_scr       world cell (h_t0, h_t1): A its screen, Y and X its column
;               and row in it
;   son_romread world cell (h_t0, h_t1): W_ROCK or W_QUIET, from the rooms
;               (its bank left in)
;   son_romcell the same, called from bank 7: bank 7 back
;   nv_hub      room A's hub: (h_t0, h_t1) (from bank 7)
;   nv_route    the route in room n_room from n_from to n_to (0-3 an
;               opening, N E S W: its mouth, then the cell over in the next
;               room; 4 the hub; 5 + L lookout L's far end; 8 + d opening
;               d's mouth, not over): n_px..., n_np points (from bank 7)
;   nv_bfs      the rooms' distances to room A (h_rd; 255: no way)

W_ROCK   = 254     ; (son_romread's answers)
W_QUIET  = 255
s_t1x    = $70C9   ; (son_romread's)
w_tmp    = $70CA   ; (w_scr's)

; the hunter's paths (the cart's RAM)
n_px     = $4000   ; [24] the route's points: world column (16-bit), row
n_pxh    = $4018
n_py     = $4030
n_bc     = $4048   ; [BC_MAX] the ways it's gone off its route (hunter.asm)
BC_MAX   = 96
h_rd     = $40B0   ; [200] each room's rooms to the target (255: no way)
n_q      = $4178   ; [200] (nv_bfs's queue)
g_mask   = $4240   ; [200] each room's openings (N 1 E 2 S 4 W 8: gen.asm)
n_room   = $4310   ; the room its route's in
n_from   = $4311   ; where it came in (0-3 an opening, 4 the hub, 5+ a lookout)
n_to     = $4312   ; and where it's going
n_np     = $4313   ; the route's points (0: none, to be planned)
n_pi     = $4314   ; the one it's going to
n_troom  = $4315   ; the room it's making for ($FF: none)
n_bcn    = $4316   ; the ways in n_bc
n_lost   = $4317   ; 1: off its route farther than n_bc holds
n_rdroom = $4318   ; the room h_rd's for ($FF: none)
n_look   = $4319   ; the lookout it goes to next, hunting in a room
n_nlook  = $431A   ; the room's lookouts (nv_route's, nv_hub's)
n_tx     = $431B   ; a decoy it's after: its cell
n_txh    = $431C
n_ty     = $431D
gp_x     = $431E   ; (hunter.asm's walk: from)
gp_xh    = $431F
gp_y     = $4320
gt_x     = $4321   ; (and to)
gt_xh    = $4322
gt_y     = $4323
n_rx     = $4324   ; (the room's first world column and row)
n_rxh    = $4325
n_ry     = $4326
n_off    = $4327   ; [4] (each opening's waypoints: their offset)
n_loff   = $432B   ; [3] (each lookout's)
n_k      = $432E   ; (nv_'s)
n_cnt    = $432F
n_y      = $4330
n_qh     = $4331
n_qt     = $4332
n_mask   = $4333
n_cur    = $4334
n_ax     = $4335   ; (nr_add's)

; world cell (h_t0, h_t1): A its screen, Y its column in it, X its row (the
; flags A's)
w_scr
    lda h_t0h          ; (the column / 8)
    lsr
    lda h_t0
    ror
    lsr
    lsr
    tay
    lda h_t0
    and #7
    clc
    adc x8_l,y
    pha
    lda x8_sc,y
    ldx h_t1
    clc
    adc wy_scr,x
    tay
    lda wy_l,x
    tax
    pla
    sty w_tmp
    tay
    lda w_tmp
    rts

; (from bank 7) world cell (h_t0, h_t1), read from the rooms: W_ROCK or
; W_QUIET; its bank switched in to read, and bank 7 back
son_romcell
    jsr son_romread
    ldx #MUSIC_BANK
    stx currentbank
    stx BANKSEL
    cmp #W_ROCK        ; (the flags for what was read)
    rts

; world cell (h_t0, h_t1), read from the rooms: W_ROCK or W_QUIET (water,
; the surface); its bank left in
son_romread
    jsr w_scr
    ; its room: the screen's left or right (from 20 on), and the column in it
    sty s_t1x
    asl
    cpy #ROOM_W
    bcc sr_l
    ora #1
    pha
    tya
    sbc #ROOM_W
    sta s_t1x
    pla
sr_l
    tay
    lda g_map,y
    tay
    lda rm_bank,y
    sta currentbank
    sta BANKSEL
    lda rm_lo,y
    clc
    adc row20_lo,x
    sta s_cp
    lda rm_hi,y
    adc row20_hi,x
    sta s_cp+1
    ldy s_t1x
    lda (s_cp),y
    beq src_water
    cmp #SH_SURF*4+3
    beq src_water
    lda #W_ROCK
    rts
src_water
    lda #W_QUIET
    rts

; room A: its first world column (n_rx, n_rxh) and row (n_ry)
nv_origin
    ldx #0
no_l
    cmp #ROOM_COLS
    bcc no_d
    sbc #ROOM_COLS
    inx
    bne no_l
no_d
    pha
    lda scr_y23,x
    sta n_ry
    pla
    pha
    lsr
    tax
    lda scr_x40,x
    sta n_rx
    lda scr_x40h,x
    sta n_rxh
    pla
    and #1
    beq no_out
    lda n_rx
    clc
    adc #ROOM_W
    sta n_rx
    bcc no_out
    inc n_rxh
no_out
    rts

; room A's paths: its bank in, s_cp at them; each opening's waypoints'
; offset (n_off), the lookouts' (n_loff, n_nlook)
nv_open
    sta n_cur
    jsr nv_origin
    ldx n_cur
    lda g_mask,x
    sta n_mask
    lda g_map,x        ; (the room there, from the library)
    tax
    lda rm_bank,x
    sta currentbank
    sta BANKSEL
    lda rm_lo,x
    clc
    adc #<ROOM_NAV
    sta s_cp
    lda rm_hi,x
    adc #>ROOM_NAV
    sta s_cp+1
    ldy #2             ; (after the hub)
    ldx #0
nvo_d
    lsr n_mask
    bcc nvo_dn
    tya
    sta n_off,x
    jsr nvo_skip
nvo_dn
    inx
    cpx #4
    bne nvo_d
    lda (s_cp),y
    sta n_nlook
    iny
    ldx #0
nvo_l
    cpx n_nlook
    beq nvo_out
    tya
    sta n_loff,x
    jsr nvo_skip
    inx
    bne nvo_l
nvo_out
    rts
; (past a path's waypoints: Y += 1 + 2 k)
nvo_skip
    lda (s_cp),y
    asl
    sta n_k
    tya
    sec
    adc n_k
    tay
    rts

; (from bank 7) room A's hub: (h_t0, h_t1)
nv_hub
    jsr nv_open
    ldy #0
    lda (s_cp),y
    clc
    adc n_rx
    sta h_t0
    lda n_rxh
    adc #0
    sta h_t0h
    iny
    lda (s_cp),y
    clc
    adc n_ry
    sta h_t1
    jmp nv_bank7

; (from bank 7) the route in room n_room from n_from to n_to
nv_route
    lda n_room
    jsr nv_open
    lda #0
    sta n_np
    sta n_pi
    ; from where it is to the hub: an opening's waypoints; a lookout's, but
    ; its far end (it's there)
    lda n_from
    cmp #4
    beq nr_to
    bcc nr_fopen
    cmp #8
    bcc nr_flook
    sbc #8             ; (at an opening's mouth, not over it)
nr_fopen
    tax
    ldy n_off,x
    lda #0
    jsr nr_fwd
    jmp nr_to
nr_flook
    sec
    sbc #5
    tax
    ldy n_loff,x
    lda #1
    jsr nr_fwd
nr_to
    ; then from the hub: an opening's waypoints back, its mouth, the cell
    ; over; a lookout's back to its far end; or just the hub
    lda n_to
    cmp #4
    beq nr_hub
    bcc nr_topen
    cmp #8
    bcc nr_tlook
    ; (to an opening's mouth, not over it)
    sbc #8
    tax
    sta n_cur
    ldy n_off,x
    jsr nr_back
    ldx n_cur
    lda nr_mx,x
    ldy nr_my,x
    jsr nr_add
    jmp nv_bank7
nr_topen
    sta n_cur
    tax
    ldy n_off,x
    jsr nr_back
    ldx n_cur
    lda nr_mx,x
    ldy nr_my,x
    jsr nr_add
    ldx n_cur
    lda nr_cx,x
    ldy nr_cy,x
    jsr nr_add
    jmp nv_bank7
nr_tlook
    sec
    sbc #5
    tax
    ldy n_loff,x
    jsr nr_back
    jmp nv_bank7
nr_hub
    lda n_np
    bne nv_bank7
    ldy #0
    lda (s_cp),y
    pha
    iny
    lda (s_cp),y
    tay
    pla
    jsr nr_add
nv_bank7
    lda #MUSIC_BANK
    sta currentbank
    sta BANKSEL
    rts

; the path at offset Y, its waypoints in order from the Ath (0 or 1)
nr_fwd
    sta n_cnt
    lda (s_cp),y
    sta n_k
    sty n_y
nf_l
    lda n_cnt
    cmp n_k
    bcs nf_out
    asl
    sec
    adc n_y
    tay
    lda (s_cp),y
    pha
    iny
    lda (s_cp),y
    tay
    pla
    jsr nr_add
    inc n_cnt
    bne nf_l
nf_out
    rts

; the path at offset Y, its waypoints back from the one before the last
nr_back
    lda (s_cp),y
    sta n_cnt
    sty n_y
    dec n_cnt
nb_l
    dec n_cnt
    bmi nf_out
    lda n_cnt
    asl
    sec
    adc n_y
    tay
    lda (s_cp),y
    pha
    iny
    lda (s_cp),y
    tay
    pla
    jsr nr_add
    jmp nb_l

; a point: room cell (A, Y), as a world cell (A and Y signed: the cell over
; to the west or north is -1)
nr_add
    ldx n_np
    cpx #24
    bcs na_out
    sta n_ax
    tya
    clc
    adc n_ry
    sta n_py,x
    lda n_ax
    clc
    adc n_rx
    sta n_px,x
    ldy #0
    lda n_ax
    bpl na_p
    dey
na_p
    tya
    adc n_rxh
    sta n_pxh,x
    inc n_np
na_out
    rts

; each opening's mouth (N E S W), and the cell over in the next room
nr_mx    .byte 9,ROOM_W-1,9,0
nr_my    .byte 0,11,ROOM_H-1,11
nr_cx    .byte 9,ROOM_W,9,$FF
nr_cy    .byte $FF,11,ROOM_H,11

; the rooms' distances to room A, by the openings (h_rd)
nv_bfs
    sta n_rdroom
    ldx #ROOM_COLS*ROOM_ROWS-1
    lda #255
nbf_c
    sta h_rd,x
    dex
    cpx #$FF
    bne nbf_c
    ldx n_rdroom
    lda #0
    sta h_rd,x
    stx n_q
    sta n_qh
    lda #1
    sta n_qt
nbf_l
    ldy n_qh
    cpy n_qt
    beq nbf_out
    lda n_q,y
    sta n_cur
    inc n_qh
    tax
    lda g_mask,x
    sta n_mask
    lda h_rd,x
    clc
    adc #1
    sta n_cnt
    lsr n_mask
    bcc nbf_e
    lda n_cur
    sec
    sbc #ROOM_COLS
    jsr nbf_v
nbf_e
    lsr n_mask
    bcc nbf_s
    lda n_cur
    clc
    adc #1
    jsr nbf_v
nbf_s
    lsr n_mask
    bcc nbf_w
    lda n_cur
    clc
    adc #ROOM_COLS
    jsr nbf_v
nbf_w
    lsr n_mask
    bcc nbf_l
    lda n_cur
    sec
    sbc #1
    jsr nbf_v
    jmp nbf_l
nbf_v
    tax
    lda h_rd,x
    cmp #255
    bne nbf_out
    lda n_cnt
    sta h_rd,x
    txa
    ldy n_qt
    sta n_q,y
    inc n_qt
nbf_out
    rts
