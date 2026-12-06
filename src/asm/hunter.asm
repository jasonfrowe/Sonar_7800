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

h_wx     = $27E3   ; its world cell (the column 16-bit: h_wxh its high byte)
h_wy     = $27E4
h_wxh    = $70C1
h_t0h    = $70C2   ; (h_t0's high byte: a world column)
h_txh    = $70C4   ; (h_tx's)
h_dir    = $27E5   ; the way it's swimming (0 up 1 right 2 down 3 left,
                   ; $FF still)
h_prog   = $27E6   ; frames into this cell's swim
h_n      = $27E7   ; frames a cell
h_mode   = $27E8   ; 0 heading for the target, 1 following a wall
h_fdir   = $27E9   ; the way it faces along the wall
h_hitd   = $27EA   ; how far the target was when it met the wall
h_tx     = $27EB   ; the target (world cell)
h_ty     = $27EC
h_state  = $27ED   ; 0 roaming, 1 the chase, 2 an ambush, 3 tracking the
                   ; engine, 4 listening (the trail lost: still, then a ping)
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
h_lastscr = $7079  ; the screen it was last in (a new one: it may ping)
h_goal   = $707A   ; the screen a far sound came from ($FF: none)
h_lost   = $707B   ; frames tracking with the engine off
h_fix    = $707C   ; frames to its next fix on the engine
h_force  = $707D   ; 1: ping when the timer's up, the sub quiet or not
h_vc     = $7081   ; counts its visits to screens
h_visit  = $7200   ; [NSCREENS] when it last came into each screen (h_vc):
                   ; roaming, it goes on to the one it saw longest ago
QUIET_T  = 40      ; steps of 8 frames (5 seconds) without a ping from the
                   ; sub, and the hunter pings as it comes into a screen
HPING_T  = 300     ; frames between its pings at most, the sub quiet (it
                   ; looks round every 5 seconds)
h_psnd   = $7082   ; its ping, for sonar.bas to play: 1 far off, 2 in the
                   ; sub's screen (sonar.bas clears it)
b_ang    = $7084   ; its ping's bearing from the sub (256ths of a turn)
b_t      = $7085   ; frames the bearing shows
b_xs     = $70E0   ; [4] the bearing's dots (160ths, lines), round the sub
b_ys     = $70E4   ; [4]
b_n      = $70E8   ; how many: the nearer the hunter, the more (1-4)
BEAR_T   = 90      ; frames the bearing shows
N_SEARCH = 9       ; frames a cell, roaming to the next screen
N_TRACK  = 9       ; frames a cell, tracking the engine (slower than the sub)
TRACK_FIX = 32     ; frames between its fixes on the engine
NEAR_TRIES = 3     ; fixes in the sub's screen, then it's put nearer
h_nf     = $70E9   ; (its fixes in the sub's screen, and which screen)
h_nfscr  = $70EA
h_pm     = $70EB   ; (hr_place's: 1 within the wave)
NEAR_FIX = 120     ; and in the sub's screen, engine or not, every other
                   ; frame (4 seconds: time for the wave to spread 120 cells
                   ; by water; under 128, h_fix is counted down signed)
LOST_T   = 120     ; frames of the engine off and the trail's lost
LOST_PING = 180    ; frames from losing the trail to its ping
TRACK_RANGE = 24   ; cells as the crow flies: past this, the engine's out of
                   ; earshot and the trail's lost
TRACK_DEAF = 6     ; cell-times with no wave from its fixes reaching it
                   ; (the sub too far by water) and the trail's lost
h_dist   = $27FA   ; cells to the target (a walk: x + y)
h_onscr  = $27FB   ; 1 while it's in the sub's screen
h_dcx    = $27FC   ; the cell it's drawn in (for the rays)
h_dcy    = $27FD
h_p      = $27FE   ; the ways toward the target: the longer, the shorter
h_q      = $27FF   ; ($FF: none)
h_heard  = $7016   ; (the cart's RAM) the wave it heard last (w_id)

N_WANDER = 20      ; frames a cell, wandering (24 lines a second)
N_HUNT   = 6       ; the chase, to a ping (a little faster than the sub)
N_AMBUSH = 9       ; an ambush, to a ping: creeping in
N_STRIKE = 5       ; a strike: the engine heard close by
ONSCR_MASK = 1     ; in the sub's screen, every other frame counts twice:
                   ; half as fast again (0: twice as fast, 3: a quarter)
AMBUSH_STOP = 6    ; cells short of the sound an ambush waits
AMBUSH_T = 110     ; cell-times an ambush waits (about 20 seconds)
ENGINE_HEAR = 7    ; cells: how near the engine is heard
ENGINE_T = 8       ; frames between the engine's glows
HEAR     = 48      ; cells: how far a ping carries (by the way through)
BLIP_T   = 60      ; frames a blip shows
FOLLOW_MAX = 250   ; cells along a wall before it gives up on the target
DRIFT_P  = 128     ; (of 256) roaming, its next screen the way to the sub's
HUNTER_FAR = 5     ; screens (columns + rows) from the sub its start is, at
                   ; least: a random one
MU_N     = $0434   ; the divider: N / D = Q
MU_D     = $0438
MU_Q     = $0434
MU_CTRL  = $043A
MU_LEN   = $0426   ; the trig block: the length of (X, Y)

hun_init
    ; its start: a random screen HUNTER_FAR or more from the sub's (columns
    ; plus rows), open water in it (a new screen if none's found)
hi_scr
    lda MU_RND
hi_mod
    cmp #NSCREENS
    bcc hi_modok
    sbc #NSCREENS
    bcs hi_mod
hi_modok
    sta s_ray
    tax
    jsr hr_apart
    cmp #HUNTER_FAR
    bcc hi_scr
    jsr hr_place
    bcc hi_scr
    lda h_t0
    sta h_wx
    lda h_t0h
    sta h_wxh
    lda h_t1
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
    sta h_force
    sta h_lost
    sta h_psnd
    lda #$FF
    sta h_prev
    sta h_goal
    lda #<HPING_T
    sta h_ptimer
    lda #>HPING_T
    sta h_ptimer+1
    lda #$FF
    sta h_pstep
    lda #N_WANDER
    sta h_n
    ; its screen, and on to the next
    jsr hu_here
    jsr w_scr
    sta h_scr
    sta h_lastscr
    ; no visits yet (its own screen just now)
    ldx #NSCREENS-1
    lda #0
    sta h_vc
hi_v
    sta h_visit,x
    dex
    bpl hi_v
    ldx h_scr
    inc h_vc
    lda h_vc
    sta h_visit,x
    jmp hn_move

; the world cell (h_t0, h_t1): its sound field byte in A (off the world:
; rock; outside the field's window: rock or quiet water, from the ROM)
fld_cell
    lda h_t0
    cmp #<WORLD_W
    lda h_t0h
    sbc #>WORLD_W
    bcs fc_rock
    lda h_t1
    cmp #WORLD_H
    bcs fc_rock
    ; (in the window: the field; outside it, or the field being built: the
    ; world's ROM)
    lda w_state
    cmp #3
    beq fc_rom
    jsr w2f
    bcc fc_in
fc_rom
    jmp son_romcell
fc_in
    lda fld_lo,x
    sta s_cp
    lda fld_hi,x
    sta s_cp+1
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
    lda h_wxh
    adc ddxh,x
    sta h_t0h
    lda h_wy
    clc
    adc ddy,x
    sta h_t1
    jsr fld_cell
    sta h_t2
    jsr hu_pass
    lda h_t2
    rts

son_hunt
    jsr hun_engine
    jsr hun_sonar
    jsr hun_bearing
    lda h_blipt
    beq sh_noblip
    dec h_blipt
sh_noblip
    inc h_prog
    ; in the sub's screen, quicker: a frame in ONSCR_MASK+1 counts twice
    lda h_onscr
    beq sh_slow
    lda s_ftick
    and #ONSCR_MASK
    bne sh_slow
    inc h_prog
sh_slow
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
    lda h_wxh
    adc ddxh,x
    sta h_wxh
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
    jsr hu_here
    jsr w_scr
    sta h_scr
    sty h_lx
    stx h_ly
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
    ; (listening: still)
    lda h_state
    cmp #4
    bne hc_go1
    lda #$FF
    sta h_dir
    rts
hc_go1
    ; its cell's field byte: has a wave reached it?
    jsr hu_here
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
    ; (an old wave, over: not heard)
    lda w_age
    cmp #WAVE_FRESH
    bcc hc_fresh
    jmp hc_wander
hc_fresh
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
    cmp #3
    bne hc_nw1
    ; (tracking in the sub's screen: no wave here yet, it heads for the sub
    ; round the rock, the bug algorithm, till one comes)
    lda h_onscr
    beq hc_deaf
    lda #0
    sta h_wait
    jsr hun_len
    lda h_t0
    sta h_tx
    lda h_t0h
    sta h_txh
    lda h_t1
    sta h_ty
    jmp hc_wander
hc_deaf
    lda #$FF           ; (tracking: it waits for its next fix; fixes that
    sta h_dir          ; don't reach it, and the trail's lost)
    inc h_wait
    lda h_wait
    cmp #TRACK_DEAF
    bcc hc_nw3
    jmp hn_lose
hc_nw3
    rts
hc_nw1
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
    ; the ways to the target and how far it is (|dx| 255 at most)
    ldx #$FF
    lda h_tx
    sec
    sbc h_wx
    sta s_t0
    lda h_txh
    sbc h_wxh
    bmi hc_xn
    bne hc_xbig
    lda s_t0
    beq hc_x0
    ldx #1
    bne hc_x0
hc_xbig
    ldx #1
    lda #255
    bne hc_x0
hc_xn
    eor #$FF           ; (negated: the high byte's, then the low's)
    sta s_t1
    lda s_t0
    eor #$FF
    clc
    adc #1
    ldx #3
    bcc hc_xn2
    inc s_t1
hc_xn2
    ldy s_t1
    beq hc_x0
    lda #255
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
    jsr hn_move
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
    ; tracking: where the fix was; it waits for the next
    lda h_state
    cmp #3
    bne ha_go
    rts
ha_go
    ; roaming there, the chase finding nothing, an ambush given up: on to
    ; the next screen
    lda #0
    sta h_state
    sta h_srch
    lda #N_WANDER
    sta h_n
    jmp hn_move

; a sound at the world cell (h_t0, h_t1): the trig block's length of the
; straight line to the hunter. The sound goes round the rock, so it can't
; carry farther than that: out of earshot even so, no wave
hun_hear
    lda h_t0
    sec
    sbc h_wx
    sta MU_X
    lda h_t0h
    sbc h_wxh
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
    ; too far to follow: a direction (the sound's screen), and roaming, it
    ; heads that way now
    jsr w_scr
    sta h_goal
    lda h_state
    bne hh_out
    jmp hn_move
hh_out
    rts

; the sub's sound: its world cell, heard from there
hun_hearsub
    jsr hun_len
    jmp hun_hear

; the sub's ping (not a decoy's): the hunter a screen nearer the sub (the
; longer way, columns or rows), at open water there, roaming (then it hears
; the ping from there); not into the sub's screen, and not if there's no
; water found. Every water cell of the cave is in reach (tools/rooms.py)
hun_closer
    lda h_scr
    cmp s_scr
    beq hc_no
    tax
    lda s_sx
    sec
    sbc scr_c,x
    sta s_cx           ; columns to go (signed)
    bpl hc_ca
    eor #$FF
    clc
    adc #1
hc_ca
    sta s_t0
    lda s_sy
    sec
    sbc scr_r,x
    sta s_cy           ; rows to go
    bpl hc_ra
    eor #$FF
    clc
    adc #1
hc_ra
    cmp s_t0
    bcc hc_col
    ; a row nearer
    lda s_cy
    bmi hc_up
    txa
    clc
    adc #WORLD_COLS
    bne hc_to
hc_up
    txa
    sec
    sbc #WORLD_COLS
    jmp hc_to
hc_col
    lda s_cx
    bmi hc_left
    inx
    txa
    bne hc_to
hc_left
    dex
    txa
hc_to
    cmp s_scr
    beq hc_no
    sta s_ray
    jsr hr_place
    bcc hc_no
    jmp hr_got
hc_no
    rts

; the sub's world cell (h_t0, h_t1), and h_len: the straight line from the
; hunter to it, in cells (the trig block's LEN; 255 for 255 and up)
hun_len
    ldx s_sx
    lda s_subx
    lsr
    lsr
    clc
    adc scr_x40,x
    sta h_t0
    lda scr_x40h,x
    adc #0
    sta h_t0h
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
    lda h_t0h
    sbc h_wxh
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
    bcc he_wall
    cmp #SH_AIR*4      ; (an air pocket glows too)
    bcc he_cnext
he_wall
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
    ; heard? (not already chasing or tracking)
    lda h_state
    cmp #1
    beq he_out
    cmp #3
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
    jmp hn_found
he_out
    rts

; its sonar, and the hunt by the engine.
;
; q_t counts the time since the sub last pinged (sonar.asm's far_ping
; zeroes it; the engine doesn't). Roaming (state 0), the hunter pings as it
; comes into a new screen, if the sub hasn't pinged for QUIET_T (and at
; most HPING_T frames apart while it's quiet). Its ping in the sub's screen
; finds the sub: it shows itself, and tracks it (state 3) by its engine:
; while the stick's held it has a fix every TRACK_FIX frames (a wave from
; the sub), slower than the sub (N_TRACK). The trail's lost when the
; engine's off LOST_T frames, when the sub's past TRACK_RANGE cells, or when
; its fixes stop reaching it (TRACK_DEAF: far by water, round the rock): it
; holds still and listens (state 4), and pings LOST_PING frames on: the
; sub there, it tracks it again; not, it roams.
hun_sonar
    ; the time since the sub's last ping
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
    cmp #3
    bne hn_n3
    jmp hn_track
hn_n3
    cmp #4
    bne hn_roam
    ; listening: its ping when the timer's up
    dec h_ptimer
    bne hn_rts
    lda #0
    sta h_state
    jmp hn_ping
hn_rts
    rts
hn_roam
    cmp #0
    bne hn_rts
    ; (its search wave missed it: another target)
    lda w_miss
    beq hn_nmiss
    lda #0
    sta w_miss
    lda h_srch
    beq hn_nmiss
    jsr hn_move
hn_nmiss
    ; a new screen?
    lda h_scr
    cmp h_lastscr
    beq hn_same
    sta h_lastscr
    ; (its visit, stamped)
    tax
    inc h_vc
    lda h_vc
    sta h_visit,x
    ; the screen a far ping came from: it looks round, whatever the sub's
    ; doing
    lda h_scr
    cmp h_goal
    bne hn_ngoal
    lda #$FF
    sta h_goal
    lda #1
    sta h_force
    bne hn_soon
hn_ngoal
    lda q_t
    cmp #QUIET_T
    bcc hn_same
    ; (quiet: a ping, a moment after it comes in)
hn_soon
    lda #20
    sta h_ptimer
    lda #0
    sta h_ptimer+1
hn_same
    ; its ping: forced (the trail lost), or the sub quiet
    lda h_force
    bne hn_tick
    lda q_t
    cmp #QUIET_T
    bcs hn_tick
    ; (the sub pinging: no pings, and the timer held)
    lda #<HPING_T
    sta h_ptimer
    lda #>HPING_T
    sta h_ptimer+1
    rts
hn_tick
    lda h_ptimer
    bne hn_tk
    dec h_ptimer+1
hn_tk
    dec h_ptimer
    lda h_ptimer
    ora h_ptimer+1
    beq hn_ping
    rts
    ; its ping
hn_ping
    lda #0
    sta h_force
    lda #<HPING_T
    sta h_ptimer
    lda #>HPING_T
    sta h_ptimer+1
    inc h_pings
    ; (heard: loud in the sub's screen, faint from elsewhere)
    lda #1
    ldx h_scr
    cpx s_scr
    bne hn_snd
    lda #2
hn_snd
    sta h_psnd
    lda h_scr
    cmp s_scr
    beq hn_there
    ; (from elsewhere: its bearing from the sub, the trig block's ANG)
    jsr hun_len
    lda h_wx
    sec
    sbc h_t0
    sta MU_X
    lda h_wxh
    sbc h_t0h
    sta MU_X+1
    lda h_wy
    sec
    sbc h_t1
    sta MU_Y
    lda #0
    sbc #0
    sta MU_Y+1
    lda MU_T+1
    sta b_ang
    lda #BEAR_T
    sta b_t
    ; (its dots: 4 within 40 cells as the crow flies, 3 within 80, 2
    ; within 120, else 1)
    ldx #1
    lda MU_LEN+1
    bne hn_bn
    lda MU_LEN
    ldx #4
hn_bl
    cmp #40
    bcc hn_bn
    sbc #40
    dex
    cpx #1
    bne hn_bl
hn_bn
    stx b_n
    ; (nobody: roaming, it carries on; listening, it moves on now)
    lda h_srch
    bne hn_out
    jmp hn_move
hn_there
    ; the sub's screen: its rays light the walls round it, it shows itself,
    ; and it has found the sub: it tracks it
    lda h_x
    sta s_ox
    lda h_y
    sta s_oy
    jsr son_ping
    jsr hun_spot
    jmp hn_found
hn_out
    rts

; found: it tracks the sub by its engine, from a fix now
hn_found
    lda #3
    sta h_state
    lda #N_TRACK
    sta h_n
    lda #0
    sta h_mode
    sta h_srch
    sta h_lost
    sta h_fix
    sta h_wait
    ; (its first fix: where its ping found the sub, however far: as far by
    ; water as a search wave goes)
    jmp hn_nfix

; tracking: a fix every TRACK_FIX frames while the engine runs; off too
; long and the trail's lost
hn_track
    ; in the sub's screen it never loses the trail: a fix every NEAR_FIX
    ; frames, the engine on or not, as far by water as a search wave goes
    ; (so it comes round however the rock lies)
    lda h_onscr
    beq hn_tfar
    lda #0
    sta h_lost
    lda s_ftick        ; (counted every other frame)
    lsr
    bcs hn_tnot
    dec h_fix
    bmi hn_nfix
hn_tnot
    rts
; a fix in the sub's screen (counted: NEAR_TRIES of them in this screen and
; no catch, and the sub's too far round the rock for the wave to reach the
; hunter: it's put at open water the last wave reached, 16-96 cells from
; the sub, and comes from there)
hn_nfix
    lda s_scr
    cmp h_nfscr
    beq hn_nf1
    sta h_nfscr
    lda #0
    sta h_nf
hn_nf1
    inc h_nf
    lda h_nf
    cmp #NEAR_TRIES
    bcc hn_nf2
    lda #0
    sta h_nf
    lda s_scr
    sta s_ray
    jsr hr_placew
    bcc hn_nf2
    lda h_t0
    sta h_wx
    lda h_t0h
    sta h_wxh
    lda h_t1
    sta h_wy
    lda #0
    sta h_prog
    sta h_mode
    lda #$FF
    sta h_dir
hn_nf2
    lda #NEAR_FIX
    sta h_fix
    jsr hun_len
    lda w_id
    sta h_heard
    jmp wave_far
hn_tfar
    lda s_joy
    beq hn_quiet
    lda #0
    sta h_lost
    dec h_fix
    bpl hn_tout
hn_fix
    lda #TRACK_FIX
    sta h_fix
    jsr hun_len
    ; (too far to hear the engine: lost)
    lda h_len
    cmp #TRACK_RANGE
    bcs hn_lose
    lda w_id
    sta h_heard
    jmp wave_track
hn_quiet
    ; (still on its way down a fix's wave, out of the sub's screen or not:
    ; the trail's not lost yet)
    lda h_dist
    beq hq_count
    cmp #128
    bcs hq_count
    rts
hq_count
    inc h_lost
    lda h_lost
    cmp #LOST_T
    bcc hn_tout
    ; lost: it holds still and listens, and pings soon
hn_lose
    lda #4
    sta h_state
    lda #N_WANDER
    sta h_n
    lda #$FF
    sta h_dir
    lda #LOST_PING
    sta h_ptimer
    lda h_scr
    sta h_lastscr
hn_tout
    rts

; on to the next screen: a random cell in a screen next to its own (toward
; h_goal, the screen a far sound came from, if it has one; not straight
; back, the first time round), its way there a search wave from the cell
hn_move
    jsr hu_here
    jsr w_scr
    tax
    lda scr_c,x
    sta s_t0           ; its screen column
    lda scr_r,x
    sta s_t1           ; and row
    ; toward a far sound
    lda h_goal
    cmp #$FF
    bne hn_far
    ; (none: now and then toward the sub, even silent, DRIFT_P in 256)
    lda MU_RND
    cmp #DRIFT_P
    bcs hn_rand
    lda s_scr
    cmp h_scr
    bne hn_goal
    beq hn_rand
hn_far
    cmp h_scr
    bne hn_goal
    lda #$FF           ; (there: the goal's done)
    sta h_goal
    bne hn_rand
hn_goal
    tax
    lda scr_c,x
    sec
    sbc s_t0
    sta s_t2           ; columns to go (signed)
    lda scr_r,x
    sec
    sbc s_t1           ; rows to go
    sta s_ray
    ; the longer way first
    lda s_t2
    bpl hn_ga
    eor #$FF
    clc
    adc #1
hn_ga
    sta s_cx
    lda s_ray
    bpl hn_gb
    eor #$FF
    clc
    adc #1
hn_gb
    cmp s_cx
    bcc hn_gcol
    ; rows: down (2) or up (0)
    lda s_ray
    bmi hn_gup
    lda #2
    bne hn_gway
hn_gup
    lda #0
    beq hn_gway
hn_gcol
    lda s_t2
    bmi hn_gleft
    lda #1
    bne hn_gway
hn_gleft
    lda #3
hn_gway
    sta s_t2
    lda #1             ; (back allowed: the goal says the way)
    sta h_try
    jmp hn_pass
hn_rand
    ; the neighbouring screen it saw longest ago (ties: the first of a
    ; random turn round)
    lda MU_RND
    and #3
    sta s_t2
    lda #$FF
    sta h_try          ; (the best way so far: none)
    lda #4
    sta s_ray
hn_rw
    lda s_t2
    and #3
    tax
    lda s_t0
    clc
    adc ddx,x
    cmp #WORLD_COLS
    bcs hn_rnext
    sta s_cx
    lda s_t1
    clc
    adc ddy,x
    cmp #WORLD_ROWS
    bcs hn_rnext
    tay
    lda scr_row,y
    clc
    adc s_cx
    tay
    lda h_visit,y      ; its stamp: how long since (h_vc minus it)
    sec
    sbc h_vc
    ; (older: a smaller stamp, so a more negative difference: compare as
    ; "h_vc - stamp", larger is older)
    eor #$FF
    clc
    adc #1
    ldy h_try
    cpy #$FF
    beq hn_rbest
    cmp s_cy
    bcc hn_rnext
    beq hn_rnext
hn_rbest
    sta s_cy           ; (the best age so far)
    lda s_t2
    and #3
    sta h_try
hn_rnext
    inc s_t2
    dec s_ray
    bne hn_rw
    lda h_try
    cmp #$FF
    bne hn_rgo
    rts
hn_rgo
    ; the best way: its screen
    tax
    lda s_t0
    clc
    adc ddx,x
    sta s_cx
    lda s_t1
    clc
    adc ddy,x
    sta s_cy
    jmp hn_pick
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
    lda scr_x40h,x
    adc #0
    sta h_txh
    sta h_t0h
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
    lda h_txh
    sta h_t0h
    lda h_ty
    sta h_t1
    jmp wave_search

; the bearing's dots, round where the sub is now: (R, 0) turned by the
; bearing (the trig block), x in 160ths (XR / 2)
hun_bearing
    lda b_t
    beq hb_out
    dec b_t
    lda #0
    sta MU_X+1
    sta MU_Y
    sta MU_Y+1
    sta MU_T
    lda b_ang
    sta MU_T+1
    ldx b_n
hb_l
    dex
    stx h_t2
    lda hb_r,x
    jsr hb_dot
    txa
    ldx h_t2
    sta b_xs,x
    tya
    sta b_ys,x
    txa
    bne hb_l
hb_out
    rts
hb_r     .byte 12,18,24,30   ; the dots' distances from the sub (lines)
; radius A: X, Y the dot's place
hb_dot
    sta MU_X
    lda MU_X+1         ; XR / 2, signed (the sign from XR's high byte),
    cmp #$80           ; plus the sub's x
    ror
    lda MU_X
    ror
    clc
    adc s_subx
    tax
    lda MU_Y
    clc
    adc s_suby
    tay
    rts

; destroyed (a decoy): it comes back far away, in the screen farthest from
; the sub's, at open water there (s_event 14)
hun_respawn
    lda #14
    sta s_event
    ; the farthest screen (columns + rows apart)
    lda #0
    sta s_t2           ; the best distance
    sta s_ray          ; and its screen
    ldx #NSCREENS-1
hr_scr
    jsr hr_apart
    cmp s_t2
    bcc hr_next
    sta s_t2
    stx s_ray
hr_next
    dex
    bpl hr_scr
    jsr hr_place
    jmp hr_got

; screen X: how far it is from the sub's (columns + rows apart); X kept
hr_apart
    lda scr_c,x
    sec
    sbc s_sx
    bcs hr_c
    eor #$FF
    adc #1
hr_c
    sta s_t0
    lda scr_r,x
    sec
    sbc s_sy
    bcs hr_r
    eor #$FF
    adc #1
hr_r
    clc
    adc s_t0
    rts

; open water in screen s_ray, 16 tries: (h_t0, h_t1), carry set if found
hr_place
    lda #0
    sta h_pm
hr_pl2
    ldx s_ray
    lda scr_c,x
    sta s_cx
    lda scr_r,x
    sta s_cy
    lda #16
    sta h_steps
hr_try
    lda MU_RND
hr_tx
    cmp #SW_CELLS-2
    bcc hr_txok
    sbc #SW_CELLS-2
    bcs hr_tx
hr_txok
    adc #1
    ldx s_cx
    clc
    adc scr_x40,x
    sta h_t0
    lda scr_x40h,x
    adc #0
    sta h_t0h
    lda MU_RND
hr_ty
    cmp #ROWS-2
    bcc hr_tyok
    sbc #ROWS-2
    bcs hr_ty
hr_tyok
    adc #1
    ldx s_cy
    clc
    adc scr_y23,x
    sta h_t1
    jsr fld_cell
    ldx h_pm
    beq hr_any
    ; (hr_placew: the wave there 16-96 cells from its source)
    cmp #16
    bcc hr_miss
    cmp #97
    bcs hr_miss
    sec
    rts
hr_any
    jsr hu_pass
    bcs hr_found
hr_miss
    dec h_steps
    bne hr_try
    clc
hr_found
    rts

; open water in screen s_ray the wave's reached, 16-96 cells from its
; source by water (16 tries): (h_t0, h_t1), carry set if found
hr_placew
    lda #1
    sta h_pm
    bne hr_pl2
hr_got
    lda h_t0
    sta h_wx
    lda h_t0h
    sta h_wxh
    lda h_t1
    sta h_wy
    lda #0
    sta h_state
    sta h_prog
    sta h_mode
    sta h_srch
    sta h_blipt
    sta h_onscr
    sta b_t
    lda #$FF
    sta h_dir
    sta h_goal
    lda #N_WANDER
    sta h_n
    lda s_ray
    sta h_scr
    sta h_lastscr
    jmp hn_move

; its cell to (h_t0, h_t1)
hu_here
    lda h_wx
    sta h_t0
    lda h_wxh
    sta h_t0h
    lda h_wy
    sta h_t1
    rts

ddx      .byte 0,1,0,$FF
ddxh     .byte 0,0,0,$FF
ddy      .byte $FF,0,1,0
hw_turn  .byte 1,0,3,2
