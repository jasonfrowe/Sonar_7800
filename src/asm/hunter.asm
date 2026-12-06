; Sonar: the hunter (docs/DESIGN.md). Blind; it hunts by sound.
;
; It lives in the whole world, not just the sub's screen: its position is a
; world cell (h_wx, h_wy), and it swims a cell at a time, h_n frames a cell.
; The sound field (wave.asm, the cart's RAM) tells it where it can swim
; (anything but rock).
;
; It starts at the water farthest from the sub's start (tools/cave.py) and
; wanders between random cells, round the rock by the bug algorithm (head
; for the target; blocked, follow the wall with its right hand on it until
; it's nearer than where it met the wall and the way on is open). A wave of
; sound that reaches it (a ping, a decoy, the sub's engine close by) and it
; has heard. Then, a coin toss (the math unit's RND):
;   1 the chase: fast and noisy (sonar.bas clicks it, faster as it nears,
;     and plays the hunt), down the wave's distances to where the sound came
;     from, the shortest way; finding nothing, it wanders again;
;   2 the ambush: silent, slower, down the wave, but it stops AMBUSH_STOP
;     cells short and waits (AMBUSH_T); nothing comes, it wanders.
; The sub's engine (the stick held: hun_engine) lights the walls right round
; it and shows anything within a few cells, and a hunter near enough hears
; it: it strikes (the chase, faster still; s_event 10 out of an ambush).
; Its own sonar (hun_sonar): while the sub has been silent a while (no
; ping, no engine: SILENT_T), the wandering hunter pings, every HPING_T
; frames. In the sub's screen, its ping finds the sub: its rays light the
; walls round it, it shows itself, and it comes for the sub (the chase).
; The sub's screen empty, it moves on, faster: a random cell in a screen
; next to its own (its way there a search wave from the cell: wave.asm),
; and it pings again when it gets there (s_event 12 either
; way: sonar.bas plays it, loud in the sub's screen, faint from elsewhere).
; The sub sees it when a ping's ring reaches it (son_ping works out when),
; and whenever it's within a few cells (NEAR_X, NEAR_Y: the blip follows
; it): a red sub, facing the way it swims (h_blipx, h_blipy, h_blipf;
; hun_spot in sonar.asm). On the sub's
; screen, touching the sub is the end (s_event 5).
;
; This file is bank 7's (with the music): it only uses the RAM and bank 8,
; so it runs while bank 7 is switched in (sonar.asm's far_ calls).
;
;   hun_init    at the start of a dive
;   son_hunt    a frame: swim, the engine, its sonar, the news (s_event 5
;               caught, 6 it came into the sub's screen, 10 it struck, 12
;               it pinged)
;   hun_hear    a sound at the world cell (h_t0, h_t1): a wave, if the hunter
;               could hear it as the crow flies
;   hun_len     the sub's world cell (h_t0, h_t1) and the straight line from
;               the hunter to it (h_len)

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
h_t0     = $27F8   ; fld_cell's cell
h_t1     = $27F9
h_t2     = $7017   ; (the cart's RAM) hu_free's field byte
h_wait   = $7018   ; frames a hunt has had no way down the wave
h_len    = $7019   ; the straight line to the sub, in cells (hun_len)
h_amb    = $701C   ; an ambush's cell-times waited
h_eng    = $701D   ; frames to the engine's next glow
h_blipf  = $706C   ; the way the blip faces (0 right, 1 left)
h_face   = $706D   ; the way the hunter faces
h_pstep  = $706E   ; the ping's ring step that reaches it ($FF: none)
NEAR_X   = 3       ; cells: within these of the sub it's always seen
NEAR_Y   = 2
q_t      = $706F   ; how long the sub's been silent, in 8-frame steps (to 255)
q_c      = $7070   ; frames to the next step
h_ptimer = $7071   ; [2] frames to its next ping, searching
h_pings  = $7073   ; its pings (counted, for the tests)
SW_CELLS = 40      ; a screen's columns
h_srch   = $7074   ; 1 while it's searching: on its way to the next screen
h_prev   = $7077   ; the screen it searched before this one (not straight
                   ; back there, unless there's no other way)
h_try    = $7078   ; (the second pass: back is allowed)
SILENT_T = 60      ; steps of silence (8 seconds) and it starts pinging
HPING_T  = 600     ; frames between its pings at most (10 seconds): it pings
                   ; sooner, as it gets where it was searching
N_SEARCH = 12      ; frames a cell, searching
h_dist   = $27FA   ; cells to the target (a walk: x + y)
h_onscr  = $27FB   ; 1 while it's in the sub's screen
h_dcx    = $27FC   ; the cell it's drawn in (for the rays)
h_dcy    = $27FD
h_p      = $27FE   ; the ways toward the target: the longer, the shorter
h_q      = $27FF   ; ($FF: none)
h_heard  = $7016   ; (the cart's RAM) the wave it heard last (w_id)

N_WANDER = 20      ; frames a cell, wandering (24 lines a second)
N_HUNT   = 7       ; the chase (a little slower than the sub)
N_AMBUSH = 11      ; an ambush, creeping in
N_STRIKE = 5       ; a strike: the engine heard close by
AMBUSH_STOP = 6    ; cells short of the sound an ambush waits
AMBUSH_T = 110     ; cell-times an ambush waits (about 20 seconds)
ENGINE_HEAR = 7    ; cells: how near the engine is heard
ENGINE_T = 8       ; frames between the engine's glows
HEAR     = 48      ; cells: how far a ping carries (by the way through)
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
    sta h_heard
    sta h_eng
    sta h_face
    sta h_blipf
    sta q_t
    sta q_c
    sta h_pings
    sta h_srch
    lda #$FF
    sta h_prev
    lda #0
    lda #<HPING_T
    sta h_ptimer
    lda #>HPING_T
    sta h_ptimer+1
    lda #$FF
    sta h_pstep
    lda #N_WANDER
    sta h_n
    jmp hu_target

; the world cell (h_t0, h_t1): its sound field byte in A (off the world:
; rock)
fld_cell
    lda h_t0
    cmp #WORLD_W
    bcs fc_rock
    ldx h_t1
    cpx #WORLD_H
    bcs fc_rock
    lda fld_lo,x
    sta s_cp
    lda fld_hi,x
    sta s_cp+1
    ldy h_t0
    lda (s_cp),y
    rts
fc_rock
    lda #W_ROCK
    rts

; field byte A: carry set if the hunter can swim there (not rock)
hu_pass
    cmp #W_ROCK
    beq hp_no
    sec
    rts
hp_no
    clc
    rts

; way A from the hunter's cell: carry set if it's open; A its field byte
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
    jsr fld_cell
    sta h_t2
    jsr hu_pass
    lda h_t2
    rts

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
    jsr fld_cell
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
    jsr hun_engine
    jsr hun_sonar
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
    ; facing the way it swims (up and down: as it was)
    lda h_dir
    cmp #1
    bne hu_nfr
    lda #0
    sta h_face
hu_nfr
    cmp #3
    bne hu_pos
    lda #1
    sta h_face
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
    ; within a few cells of the sub: seen (the blip follows it)
    lda s_subx
    lsr
    lsr
    sta s_t0
    lda h_dcx
    sec
    sbc s_t0
    bcs hu_nx
    eor #$FF
    adc #1
hu_nx
    cmp #NEAR_X+1
    bcs hu_touch
    lda s_suby
    lsr
    lsr
    lsr
    sta s_t0
    lda h_dcy
    sec
    sbc s_t0
    bcs hu_ny
    eor #$FF
    adc #1
hu_ny
    cmp #NEAR_Y+1
    bcs hu_touch
    jsr hun_spot
hu_touch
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
    ; its cell's field byte: has a wave reached it?
    lda h_wx
    sta h_t0
    lda h_wy
    sta h_t1
    jsr fld_cell
    sta h_dist
    cmp #128
    bcc hc_wave
    jmp hc_nowave
hc_wave
    ; the hunter's own search wave: searching, it follows it down
    lda w_kind
    beq hc_sound
    lda h_srch
    bne hc_hunt
    jmp hc_wander
hc_sound
    lda h_state
    bne hc_hunt
    lda w_id
    cmp h_heard
    bne hc_heard
    jmp hc_wander
hc_heard
    ; heard: a coin toss, the chase or the ambush
    sta h_heard
    lda #0
    sta h_amb
    lda MU_RND
    and #1
    bne hc_amb
    lda #1
    sta h_state
    lda #N_HUNT
    sta h_n
    bne hc_hunt
hc_amb
    lda #2
    sta h_state
    lda #N_AMBUSH
    sta h_n
hc_hunt
    ; an ambush near enough the sound waits
    lda h_state
    cmp #2
    bne hc_hgo
    lda h_dist
    cmp #AMBUSH_STOP+1
    bcs hc_hgo
    jmp hc_wait
hc_hgo
    ; down the wave: the way to a cell one nearer the sound
    lda #0
    sta h_wait
    lda h_dist
    bne hc_down
    jsr hu_arrive
    lda #$FF
    sta h_dir
    rts
hc_down
    ldy #3
hc_dl
    sty h_p
    tya
    jsr hu_free
    bcc hc_dn
    clc
    adc #1
    cmp h_dist
    beq hc_dtake
hc_dn
    ldy h_p
    dey
    bpl hc_dl
    lda #$FF
    sta h_dir
    rts
hc_dtake
    lda h_p
    sta h_dir
    rts
hc_nowave
    ; no wave here: an ambush keeps waiting; the chase waits a while (a new
    ; wave may be coming), then gives up and wanders
    lda h_state
    beq hc_wander
    cmp #2
    beq hc_wait
    lda #$FF
    sta h_dir
    inc h_wait
    lda h_wait
    cmp #8
    bcc hc_wout
    jsr hu_arrive
hc_wout
    rts
hc_wait
    ; the ambush: still, silent; long enough, and it wanders off
    lda #$FF
    sta h_dir
    inc h_amb
    lda h_amb
    cmp #AMBUSH_T
    bcc hc_wout
    jmp hu_arrive
hc_wander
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

; at the target: hunting, and nothing here, it slows and wanders;
; searching, it pings (half a second on)
hu_arrive
    lda h_srch
    beq ha_wander
    lda h_state
    bne ha_wander
    ; (the search done: its wave spent; it pings, and searches on from
    ; there)
    lda #0
    sta h_srch
    sta h_ptimer+1
    lda #30
    sta h_ptimer
    jmp hu_target
ha_wander
    lda #0
    sta h_state
    sta h_srch
    lda #N_WANDER
    sta h_n
    jmp hu_target

; a sound at the world cell (h_t0, h_t1): the trig block's length of the
; straight line to the hunter. The sound goes round the rock, so it can't
; carry farther than that: out of earshot even so, no wave
hun_hear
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
    jmp wave_start
hh_far
    rts

; the sub's sound: its world cell, heard from there
hun_hearsub
    jsr hun_len
    jmp hun_hear

; the sub's world cell (h_t0, h_t1), and h_len: the straight line from the
; hunter to it, in cells (the trig block's LEN; 255 for 255 and up)
hun_len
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
    lda MU_LEN
    ldx MU_LEN+1
    beq hl_ok
    lda #255
hl_ok
    sta h_len
    rts

; the sub's engine (the stick held), every ENGINE_T frames: the walls
; round the sub glow (the 3 x 3 round it to level 2, the 5 x 5 to level 1),
; the hunter shows if it's within a few cells, and a hunter near enough
; hears it and strikes
hun_engine
    dec h_eng
    bpl he_quiet
    lda #ENGINE_T
    sta h_eng
    lda s_joy
    bne he_glow
he_quiet
    rts
he_glow
    ; the glow: the sub's cell, and the cells round it
    lda s_subx
    lsr
    lsr
    sta s_cx
    lda s_suby
    lsr
    lsr
    lsr
    sta s_cy
    ldx #4
he_row
    stx s_t2
    txa
    clc
    adc s_cy
    sec
    sbc #2
    cmp #ROWS
    bcs he_rnext
    jsr son_rowptr
    ldx #4
he_col
    stx s_t1
    txa
    clc
    adc s_cx
    sec
    sbc #2
    cmp #40
    bcs he_cnext
    tay
    lda (s_mp),y
    beq he_cnext
    cmp #SH_PRIZE*4
    bcs he_cnext
    sta s_t0
    ; level 2 in the middle 3 x 3, 1 round it
    lda #1
    ldx s_t1
    cpx #1
    bcc he_lv
    cpx #4
    bcs he_lv
    ldx s_t2
    cpx #1
    bcc he_lv
    cpx #4
    bcs he_lv
    lda #2
he_lv
    sta s_ray
    lda s_t0
    and #3
    cmp s_ray
    bcs he_cnext
    lda s_t0
    and #$FC
    ora s_ray
    sta (s_mp),y
he_cnext
    ldx s_t1
    dex
    bpl he_col
he_rnext
    ldx s_t2
    dex
    bpl he_row
    ; the prizes in the glow show
    ldy #3
he_prz
    lda p_id,y
    cmp #$FF
    beq he_pnext
    lda p_x,y
    lsr
    lsr
    sec
    sbc s_cx
    bcs he_px
    eor #$FF
    adc #1
he_px
    cmp #NEAR_X+1
    bcs he_pnext
    lda p_y,y
    lsr
    lsr
    lsr
    sec
    sbc s_cy
    bcs he_py
    eor #$FF
    adc #1
he_py
    cmp #NEAR_Y+1
    bcs he_pnext
    lda p_t,y
    cmp #30
    bcs he_pnext
    lda #30
    sta p_t,y
he_pnext
    dey
    bpl he_prz
    ; the hunter, if it's in the glow
    lda h_onscr
    beq he_hear
    lda h_dcx
    sec
    sbc s_cx
    bcs he_ax
    eor #$FF
    adc #1
he_ax
    cmp #4
    bcs he_hear
    lda h_dcy
    sec
    sbc s_cy
    bcs he_ay
    eor #$FF
    adc #1
he_ay
    cmp #3
    bcs he_hear
    jsr hun_spot
he_hear
    ; heard? (not already chasing)
    lda h_state
    cmp #1
    beq he_out
    jsr hun_len
    lda h_len
    cmp #ENGINE_HEAR
    bcs he_out
    lda h_state
    cmp #2
    bne he_strike
    lda #10
    sta s_event
he_strike
    lda #1
    sta h_state
    lda #N_STRIKE
    sta h_n
    lda w_id
    sta h_heard
    jmp wave_start
he_out
    rts

; its sonar: the sub's silence counted (the engine breaks it; a ping
; breaks it in sonar.asm's far_ping); the sub silent long enough and the
; hunter wandering, it pings a second later, then every HPING_T frames
hun_sonar
    lda s_joy
    beq hn_quiet
    lda #0
    sta q_t
    beq hn_count
hn_quiet
    dec q_c
    bpl hn_count
    lda #7
    sta q_c
    lda q_t
    cmp #255
    beq hn_count
    inc q_t
hn_count
    lda h_state
    bne hn_out
    lda q_t
    cmp #SILENT_T
    bcs hn_silent
    ; (not silent long enough yet: its first ping a second after it is; no
    ; search)
    lda #60
    sta h_ptimer
    lda #0
    sta h_ptimer+1
    lda h_srch
    beq hn_nos
    lda #0
    sta h_srch
    lda #N_WANDER
    sta h_n
hn_nos
    rts
hn_silent
    lda h_ptimer
    bne hn_tick
    dec h_ptimer+1
hn_tick
    dec h_ptimer
    lda h_ptimer
    ora h_ptimer+1
    bne hn_out
    ; its ping
    lda #<HPING_T
    sta h_ptimer
    lda #>HPING_T
    sta h_ptimer+1
    inc h_pings
    lda #12
    sta s_event
    lda h_scr
    cmp s_scr
    bne hn_empty
    ; the sub's screen: its rays light the walls round it, it shows itself,
    ; and it has found the sub: the chase, down a wave from the sub
    lda h_x
    sta s_ox
    lda h_y
    sta s_oy
    jsr son_ping
    jsr hun_spot
    jsr hun_len
    lda #1
    sta h_state
    lda #N_HUNT
    sta h_n
    lda #0
    sta h_mode
    sta h_srch
    lda w_id
    sta h_heard
    jmp wave_start
hn_out
    rts
hn_empty
    ; nobody: on to a random cell in a screen next to its own
    ldy h_wx
    lda wx_sc,y
    sta s_t0           ; its screen column
    ldx #0
    lda h_wy
hn_row
    cmp #ROWS
    bcc hn_rowd
    sbc #ROWS
    inx
    bne hn_row
hn_rowd
    stx s_t1           ; and row
    lda MU_RND
    and #3
    sta s_t2           ; a way to try first
    lda #0
    sta h_try
hn_pass
    ldy #4
hn_way
    lda s_t2
    and #3
    tax
    lda s_t0
    clc
    adc ddx,x
    cmp #WORLD_COLS
    bcs hn_wnext
    sta s_cx
    lda s_t1
    clc
    adc ddy,x
    cmp #WORLD_ROWS
    bcs hn_wnext
    sta s_cy
    ; (not straight back, the first time round)
    lda h_try
    bne hn_take
    ldx s_cy
    lda scr_row,x
    clc
    adc s_cx           ; (the screen)
    cmp h_prev
    beq hn_wnext
hn_take
    jmp hn_pick
hn_wnext
    inc s_t2
    dey
    bne hn_way
    lda h_try
    bne hn_none
    inc h_try
    jmp hn_pass
hn_none
    rts
hn_pick
    lda h_scr
    sta h_prev
    ; a cell in it: open water if 8 tries find it
    lda #8
    sta h_steps
hn_try
    lda MU_RND
hn_tx
    cmp #SW_CELLS-2
    bcc hn_txok
    sbc #SW_CELLS-2
    bcs hn_tx
hn_txok
    adc #1
    ldx s_cx
    clc
    adc scr_x40,x
    sta h_tx
    sta h_t0
    lda MU_RND
hn_ty
    cmp #ROWS-2
    bcc hn_tyok
    sbc #ROWS-2
    bcs hn_ty
hn_tyok
    adc #1
    ldx s_cy
    clc
    adc scr_y23,x
    sta h_ty
    sta h_t1
    jsr fld_cell
    jsr hu_pass
    bcs hn_got
    dec h_steps
    bne hn_try
hn_got
    lda #0
    sta h_mode
    sta h_steps
    lda #1
    sta h_srch
    lda #N_SEARCH
    sta h_n
    ; its way there: a search wave from the target
    lda h_tx
    sta h_t0
    lda h_ty
    sta h_t1
    jmp wave_search

ddx      .byte 0,1,0,$FF
ddy      .byte $FF,0,1,0
hw_turn  .byte 1,0,3,2
