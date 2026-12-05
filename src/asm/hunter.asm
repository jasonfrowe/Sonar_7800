; Sonar: the hunter (docs/DESIGN.md). Blind; it hunts by sound.
;
; It lives in the whole world, not just the sub's screen: its position is a
; world cell (h_wx, h_wy), and it swims a cell at a time, h_n frames a cell
; (slow while it wanders, fast once it's heard a ping). Its way round the
; rock is the bug algorithm: head for the target; blocked, follow the wall
; (keeping it on the right) until it's nearer the target than where it
; met the wall and the way on is clear. Off the sub's screen it reads the
; world's ROM (son_wcell switches the bank in); on it, the RAM map.
;
; It starts at the water farthest from the sub's start (tools/cave.py) and
; wanders between random cells. A ping it can hear (the trig block's LEN of
; the way from it to the sub, under HEAR cells) sends it to where the sub
; pinged, fast; when it gets there and finds nothing, it wanders again.
; The sub only sees it in a ping: a ray that crosses it leaves a blip
; (h_blipx, h_blipy) for BLIP_T frames, where it was. On the sub's screen,
; touching the sub is the end (s_event 5).
;
;   hun_init    at the start of a dive
;   son_hunt    a frame: swim, and the news (s_event 5 caught, 6 it came
;               into the sub's screen)
;   hun_hear    at a ping: can it hear the sub?
;   hun_spot    a ray reached it (s_event 7, the first time: a contact)

h_wx     = $27E3   ; its world cell
h_wy     = $27E4
h_dir    = $27E5   ; the way it's swimming (0 up 1 right 2 down 3 left,
                   ; $FF still)
h_prog   = $27E6   ; frames into this cell's swim
h_n      = $27E7   ; frames a cell
h_mode   = $27E8   ; 0 heading for the target, 1 following a wall
h_fdir   = $27E9   ; the way it faces along the wall
h_hitd   = $27EA   ; how far the target was when it met the wall
h_tx     = $27EB   ; the target (world cell)
h_ty     = $27EC
h_state  = $27ED   ; 0 wandering, 1 hunting
h_steps  = $27EE   ; cells along this wall
h_blipx  = $27EF   ; the blip (160ths, lines) and its frames left
h_blipy  = $27F0
h_blipt  = $27F1
h_seen   = $27F2   ; 1 once the sub's seen it
h_scr    = $27F3   ; its screen, and its cell in it
h_lx     = $27F4
h_ly     = $27F5
h_x      = $27F6   ; where it is on its screen (160ths, lines)
h_y      = $27F7
h_t0     = $27F8   ; son_wcell's cell
h_t1     = $27F9
h_dist   = $27FA   ; cells to the target (a walk: x + y)
h_onscr  = $27FB   ; 1 while it's in the sub's screen
h_dcx    = $27FC   ; the cell it's drawn in (for the rays)
h_dcy    = $27FD
h_p      = $27FE   ; the ways toward the target: the longer, the shorter
h_q      = $27FF   ; ($FF: none)

N_WANDER = 20      ; frames a cell, wandering (24 lines a second)
N_HUNT   = 7       ; and hunting (a little slower than the sub)
HEAR     = 48      ; cells: how far it hears a ping
BLIP_T   = 60      ; frames a blip shows
FOLLOW_MAX = 250   ; cells along a wall before it gives up on the target
MU_N     = $0434   ; the divider: N / D = Q
MU_D     = $0438
MU_Q     = $0434
MU_CTRL  = $043A
MU_LEN   = $0426   ; the trig block: the length of (X, Y)

hun_init
    lda #HUNTER_WX
    sta h_wx
    lda #HUNTER_WY
    sta h_wy
    lda #$FF
    sta h_dir
    lda #0
    sta h_prog
    sta h_state
    sta h_blipt
    sta h_seen
    sta h_onscr
    lda #N_WANDER
    sta h_n
    jmp hu_target

; the world cell (h_t0, h_t1): its code in A (off the world: rock)
son_wcell
    lda h_t0
    cmp #WORLD_W
    bcs wc_rock
    lda h_t1
    cmp #WORLD_H
    bcs wc_rock
    ldx h_t1
    ldy h_t0
    lda wy_scr,x
    clc
    adc wx_sc,y
    cmp s_scr
    bne wc_rom
    ; the sub's screen: the map
    lda wy_l,x
    tax
    lda map_lo,x
    sta s_cp
    lda map_hi,x
    sta s_cp+1
    lda wx_l,y
    tay
    lda (s_cp),y
    rts
wc_rom
    ; another screen: its bank
    tax
    lda scr_bank,x
    sta currentbank
    sta BANKSEL
    lda scr_lo,x
    sta s_cp
    lda scr_hi,x
    sta s_cp+1
    ldx h_t1
    lda wy_l,x
    tax
    lda s_cp
    clc
    adc row40_lo,x
    sta s_cp
    lda s_cp+1
    adc row40_hi,x
    sta s_cp+1
    ldy h_t0
    lda wx_l,y
    tay
    lda (s_cp),y
    rts
wc_rock
    lda #SH_ROCK*4
    rts

; code A: carry set if the hunter can swim there (water, a prize)
hu_pass
    beq hp_yes
    and #$FC
    cmp #SH_PRIZE*4
    beq hp_yes
    clc
    rts
hp_yes
    sec
    rts

; way A from the hunter's cell: carry set if it's open
hu_free
    tax
    lda h_wx
    clc
    adc ddx,x
    sta h_t0
    lda h_wy
    clc
    adc ddy,x
    sta h_t1
    jsr son_wcell
    jmp hu_pass

; a new target to wander to: a random cell, open water if 8 tries find it
hu_target
    lda #8
    sta h_steps
ht_try
    lda MU_RND
ht_x
    cmp #WORLD_W
    bcc ht_xok
    sbc #WORLD_W
    bcs ht_x
ht_xok
    sta h_tx
    lda MU_RND
ht_y
    cmp #WORLD_H
    bcc ht_yok
    sbc #WORLD_H
    bcs ht_y
ht_yok
    sta h_ty
    sta h_t1
    lda h_tx
    sta h_t0
    jsr son_wcell
    jsr hu_pass
    bcs ht_done
    dec h_steps
    bne ht_try
ht_done
    lda #0
    sta h_mode
    sta h_steps
    rts

son_hunt
    lda h_blipt
    beq sh_noblip
    dec h_blipt
sh_noblip
    inc h_prog
    lda h_prog
    cmp h_n
    bcc hu_pos
    ; a cell swum: on into it, and which way next
    lda #0
    sta h_prog
    ldx h_dir
    cpx #$FF
    beq hu_ch
    lda h_wx
    clc
    adc ddx,x
    sta h_wx
    lda h_wy
    clc
    adc ddy,x
    sta h_wy
hu_ch
    jsr hu_choose
hu_pos
    ; its screen and cell
    ldx h_wy
    ldy h_wx
    lda wy_scr,x
    clc
    adc wx_sc,y
    sta h_scr
    lda wx_l,y
    sta h_lx
    lda wy_l,x
    sta h_ly
    ; where it's drawn: the cell's centre, and as far along the way it's
    ; swimming as h_prog / h_n of a cell (4 160ths, 8 lines: the divider)
    lda h_lx
    asl
    asl
    adc #2
    sta h_x
    lda h_ly
    asl
    asl
    asl
    adc #4
    sta h_y
    lda h_dir
    cmp #$FF
    beq hu_drawn
    lda #0
    sta MU_CTRL
    sta MU_N+1
    sta MU_N+2
    sta MU_N+3
    sta MU_D+1
    lda h_n
    sta MU_D
    ldx h_dir
    lda h_prog
    asl
    asl
    cpx #1
    beq hu_right
    cpx #3
    beq hu_left
    asl
    sta MU_N
    lda MU_Q
    cpx #2
    beq hu_down
    ; up
    eor #$FF
    sec
    adc h_y
    sta h_y
    jmp hu_drawn
hu_down
    clc
    adc h_y
    sta h_y
    jmp hu_drawn
hu_right
    sta MU_N
    lda MU_Q
    clc
    adc h_x
    sta h_x
    jmp hu_drawn
hu_left
    sta MU_N
    lda MU_Q
    eor #$FF
    sec
    adc h_x
    sta h_x
hu_drawn
    lda h_x
    lsr
    lsr
    sta h_dcx
    lda h_y
    lsr
    lsr
    lsr
    sta h_dcy
    ; in the sub's screen?
    lda h_scr
    cmp s_scr
    bne hu_off
    lda h_onscr
    bne hu_on
    lda #1
    sta h_onscr
    lda #6
    sta s_event
hu_on
    ; touching the sub?
    lda h_x
    sec
    sbc s_subx
    bcs hu_ax
    eor #$FF
    adc #1
hu_ax
    cmp #5
    bcs hu_out
    lda h_y
    sec
    sbc s_suby
    bcs hu_ay
    eor #$FF
    adc #1
hu_ay
    cmp #6
    bcs hu_out
    lda #5
    sta s_event
hu_out
    rts
hu_off
    lda #0
    sta h_onscr
    rts

; which way next (h_dir), at a cell
hu_choose
    ; the ways to the target and how far it is
    ldx #$FF
    lda h_tx
    sec
    sbc h_wx
    beq hc_x0
    bcs hc_xp
    eor #$FF
    adc #1
    ldx #3
    bne hc_x0
hc_xp
    ldx #1
hc_x0
    sta s_t0           ; |dx|
    stx s_nxl          ; its way
    ldx #$FF
    lda h_ty
    sec
    sbc h_wy
    beq hc_y0
    bcs hc_yp
    eor #$FF
    adc #1
    ldx #0
    beq hc_y0
hc_yp
    ldx #2
hc_y0
    sta s_t1           ; |dy|
    stx s_nxh          ; its way
    clc
    adc s_t0
    bcc hc_d
    lda #255
hc_d
    sta h_dist
    bne hc_go
    ; there: nothing here
    jsr hu_arrive
    lda #$FF
    sta h_dir
    rts
hc_go
    ; the longer way first
    lda s_t0
    cmp s_t1
    bcc hc_ylong
    lda s_nxl
    sta h_p
    lda s_nxh
    sta h_q
    jmp hc_mode
hc_ylong
    lda s_nxh
    sta h_p
    lda s_nxl
    sta h_q
hc_mode
    lda h_mode
    bne hc_follow
    lda h_p
    jsr hu_free
    bcc hc_tryq
    lda h_p
    sta h_dir
    rts
hc_tryq
    lda h_q
    cmp #$FF
    beq hc_block
    jsr hu_free
    bcc hc_block
    lda h_q
    sta h_dir
    rts
hc_block
    ; blocked: follow the wall, facing left of the way it wanted
    lda #1
    sta h_mode
    lda h_dist
    sta h_hitd
    lda #0
    sta h_steps
    lda h_p
    clc
    adc #3
    and #3
    sta h_fdir
    jmp hc_wall
hc_follow
    ; off the wall once it's nearer than where it met it, and the way's open
    lda h_dist
    cmp h_hitd
    bcs hc_wall
    lda h_p
    jsr hu_free
    bcc hc_wall
    lda #0
    sta h_mode
    lda h_p
    sta h_dir
    rts
hc_wall
    inc h_steps
    lda h_steps
    cmp #FOLLOW_MAX
    bcc hw_go
    ; too long on this wall: forget the target, wander
    lda #0
    sta h_state
    lda #N_WANDER
    sta h_n
    jsr hu_target
    lda #$FF
    sta h_dir
    rts
hw_go
    ; the right hand on the wall: right, ahead, left, back
    ldy #0
hw_try
    sty s_cy
    lda h_fdir
    clc
    adc hw_turn,y
    and #3
    sta s_cx
    jsr hu_free
    bcs hw_take
    ldy s_cy
    iny
    cpy #4
    bne hw_try
    lda #$FF
    sta h_dir
    rts
hw_take
    lda s_cx
    sta h_fdir
    sta h_dir
    rts

; at the target: hunting, and nothing here, it slows and wanders
hu_arrive
    lda #0
    sta h_state
    lda #N_WANDER
    sta h_n
    jmp hu_target

; a ping: the sub's world cell, and the trig block's length of the way to
; it; under HEAR cells, the hunter heads there, fast
hun_hear
    ldx s_sx
    lda scr_x40,x
    sta h_t0
    lda s_subx
    lsr
    lsr
    clc
    adc h_t0
    sta h_t0
    ldx s_sy
    lda scr_y23,x
    sta h_t1
    lda s_suby
    lsr
    lsr
    lsr
    clc
    adc h_t1
    sta h_t1
    lda h_t0
    sec
    sbc h_wx
    sta MU_X
    lda #0
    sbc #0
    sta MU_X+1
    lda h_t1
    sec
    sbc h_wy
    sta MU_Y
    lda #0
    sbc #0
    sta MU_Y+1
    lda MU_LEN+1
    bne hh_far
    lda MU_LEN
    cmp #HEAR
    bcs hh_far
    lda h_t0
    sta h_tx
    lda h_t1
    sta h_ty
    lda #1
    sta h_state
    lda #N_HUNT
    sta h_n
    lda #0
    sta h_mode
hh_far
    rts

; a ray crossed it: the blip, where it is now
hun_spot
    lda h_x
    sta h_blipx
    lda h_y
    sta h_blipy
    lda #BLIP_T
    sta h_blipt
    lda h_seen
    bne hs_out
    lda #1
    sta h_seen
    lda #7
    sta s_event
hs_out
    rts

ddx      .byte 0,1,0,$FF
ddy      .byte $FF,0,1,0
hw_turn  .byte 1,0,3,2
