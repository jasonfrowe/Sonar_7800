; Sonar: the hunter (docs/DESIGN.md), Pac-Man style.
;
; It lives in the whole world: its position is a world cell (h_wx, h_wy),
; and it swims a cell at a time, h_n frames a cell. It goes along defined
; paths (nav.asm, tools/navlib.py): in each room, from the openings to the
; hub and out to the lookouts, room to room the way a breadth-first search
; over the rooms says is shortest to the room it's making for. Each cell it
; takes is a step by one rule (hu_step: the longer way first; blocked, the
; other), and every leg of its paths is one that rule gets along, both
; ways: on its paths it never sticks.
;
; It finds the sub with its own sonar. It pings as it comes into a screen
; and every HPING_T frames (HUNT_PING hunting or searching); in the sub's
; screen, if the ping's rays reach the sub (a line of water from it to the
; sub: hun_los), it's found it, and knows where. Up close it sees it too:
; within VIS_MOVE cells as the crow flies (VIS_STILL, the sub still), and
; its walk (hu_steps) gets there. Seeing it, it comes straight for it (the
; chase, state 1), remembering each step (n_bc), slower than the sub flat
; out, so the sub can get away; what it sees, it can reach, and it's never
; off its paths for long.
;
; Where it makes for:
;   0 patrolling: a random room, then another;
;   4 searching a room: the sub's ping tells it only roughly where (a room
;     of a screen within one of the sub's): it goes there and tours its
;     paths (out to each opening's mouth and back and to each lookout: from
;     them it sees all the room), pinging; nothing, it gives up and patrols;
;   3 making for where the sub was (its ping found it, or the chase lost
;     it): straight there when it sees the place; nothing there, it
;     searches that room;
;   2 a decoy: from anywhere, it goes for its ping, whatever it was doing,
;     the sub seen or not (a hunter that reaches one is destroyed:
;     decoy.asm).
; The sub sees it when a ping's ring reaches it (its own pings show it, in
; the sub's screen), within SEE_X by SEE_Y cells (the blip follows it), or
; in the engine's glow; from another screen its ping shows its bearing
; (more dots the nearer it is). Touching the sub is the end (s_event 5).
;
; This file is bank 7's (with the music): it uses the RAM and bank 8
; (nav.asm reads the rooms, switching bank 7 back).
;
;   hun_init    at the start of a dive: a random room far off, at its hub
;   son_hunt    a frame: swim, the engine's glow, its sonar, the news
;               (s_event 5 caught, 6 it came into the sub's screen, 10 its
;               ping found the sub, 12 it pinged)
;   hun_hearsub the sub's ping: a room near the sub to search
;   hun_hear    a decoy's ping at (h_t0, h_t1): likewise, the decoy
;   hun_respawn destroyed: back far away (s_event 14)
;   hun_len     the sub's world cell (h_t0, h_t1) and the straight line from
;               the hunter to it (h_len)

h_wx     = $27E3   ; its world cell (the column 16-bit: h_wxh its high byte)
h_wy     = $27E4
h_wxh    = $70C1
h_t0h    = $70C2   ; (h_t0's high byte: a world column)
h_dir    = $27E5   ; the way it's swimming (0 up 1 right 2 down 3 left,
                   ; $FF still)
h_prog   = $27E6   ; frames into this cell's swim
h_n      = $27E7   ; frames a cell
h_state  = $27ED   ; 0 patrolling, 1 the chase, 2 after a decoy, 3 hunting
h_blipx  = $27EF   ; the blip (160ths, lines) and its frames left
h_blipy  = $27F0
h_blipt  = $27F1
h_seen   = $27F2   ; 1 once the sub's seen it
h_scr    = $27F3   ; its screen, and its cell in it
h_lx     = $27F4
h_ly     = $27F5
h_x      = $27F6   ; where it is on its screen (160ths, lines)
h_y      = $27F7
h_t0     = $27F8   ; (a world cell: w_scr's, son_romcell's, hun_len's)
h_t1     = $27F9
h_t2     = $7017   ; (hun_bearing's)
h_len    = $7019   ; the straight line to the sub, in cells (hun_len)
h_eng    = $701D   ; frames to the engine's next glow
h_blipf  = $706C   ; the way the blip faces (0 right, 1 left)
h_face   = $706D   ; the way the hunter faces
h_pstep  = $706E   ; the ping's ring step that reaches it ($FF: none)
NEAR_X   = 3       ; cells: within these of the sub a prize shows in the
NEAR_Y   = 2       ; engine's glow
SEE_X    = 6       ; and the hunter's always seen
SEE_Y    = 4
h_ptimer = $7071   ; [2] frames to its next ping
h_pings  = $7073   ; its pings (counted, for the tests)
h_lastscr = $7079  ; the screen it was last in (a new one: it may ping)
h_psnd   = $7082   ; its ping, for sonar.bas to play: 1 far off, 2 in the
                   ; sub's screen (sonar.bas clears it)
b_ang    = $7084   ; its ping's bearing from the sub (256ths of a turn)
b_t      = $7085   ; frames the bearing shows
b_xs     = $70E0   ; [4] the bearing's dots (160ths, lines), round the sub
b_ys     = $70E4   ; [4]
b_n      = $70E8   ; how many: the nearer the hunter, the more (1-4)
n_fdir   = $70E9   ; (hu_sees's first step)
n_guard  = $70EA   ; (hu_route's)
n_w      = $70EB   ; (hu_step's, and others')
n_dx     = $70EC
n_dxh    = $70ED
n_dy     = $70EE
n_wx     = $70EF
n_wy     = $70F0
n_w1     = $70F1
n_w2     = $70F2
n_vis    = $70F3
n_sr     = $70F4   ; (a room: the sub's, the place it's making for)
h_onscr  = $27FB   ; 1 while it's in the sub's screen
h_dcx    = $27FC   ; the cell it's drawn in (for the rays)
h_dcy    = $27FD

HPING_T  = 300     ; frames between its pings, patrolling (and as it comes
                   ; into a screen)
HUNT_PING = 120    ; and hunting or searching
BEAR_T   = 90      ; frames the bearing shows
N_PATROL = 10      ; frames a cell: patrolling
N_HUNT   = 8       ; making for a place (where the sub was, a decoy)
N_CHASE  = 9       ; the chase: the sub flat out is about 6.4 frames a cell,
                   ; so it can get away
WALK_MAX = 40      ; cells: the longest walk it sees along (hu_sees)
VIS_MOVE = 12      ; cells as the crow flies: how near it sees the sub moving
VIS_STILL = 6      ; and the sub still (the stick let go)
ENGINE_T = 8       ; frames between the engine's glows
BLIP_T   = 60      ; frames a blip shows
HUNTER_FAR = 5     ; screens (columns + rows) from the sub its start is, at
                   ; least: a random one
MU_N     = $0434   ; the divider: N / D = Q
MU_D     = $0438
MU_Q     = $0434
MU_CTRL  = $043A
MU_LEN   = $0426   ; the trig block: the length of (X, Y)

hun_init
    ; its start: a random screen HUNTER_FAR or more from the sub's (columns
    ; plus rows), a room of it, at its hub
hi_scr
    lda MU_RND
hi_mod
    cmp #NSCREENS
    bcc hi_modok
    sbc #NSCREENS
    bcs hi_mod
hi_modok
    tax
    jsr hr_apart
    cmp #HUNTER_FAR
    bcc hi_scr
    txa
    asl
    sta n_w
    lda MU_RND
    and #1
    ora n_w
    jsr hu_put
    lda #0
    sta h_state
    sta h_blipt
    sta h_seen
    sta h_onscr
    sta h_eng
    sta h_face
    sta h_blipf
    sta h_pings
    sta h_psnd
    sta b_t
    sta n_look
    lda #<HPING_T
    sta h_ptimer
    lda #>HPING_T
    sta h_ptimer+1
    lda #$FF
    sta h_pstep
    sta n_troom
    sta n_rdroom
    lda #N_PATROL
    sta h_n
    jsr hu_here
    jsr w_scr
    sta h_scr
    sta h_lastscr
    rts

; at room A's hub, still, a route to plan from there
hu_put
    sta n_room
    jsr nv_hub
    lda h_t0
    sta h_wx
    lda h_t0h
    sta h_wxh
    lda h_t1
    sta h_wy
    lda #4
    sta n_from
    lda #0
    sta n_np
    sta n_bcn
    sta n_lost
    sta h_prog
    lda #$FF
    sta h_dir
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
    ; within SEE_X, SEE_Y cells of the sub: seen (the blip follows it)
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
    cmp #SEE_X+1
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
    ; after a decoy, nothing else turns it
    lda h_state
    cmp #2
    beq hc_place
    ; the sub, near enough and seen: straight for it, and where it's seen is
    ; where it was last
    jsr hun_len
    ldx #VIS_MOVE+1
    lda s_joy
    bne hc_far
    ldx #VIS_STILL+1
hc_far
    stx n_w
    lda h_len
    cmp n_w
    bcs hc_nsub
    lda h_t0
    sta gt_x
    lda h_t0h
    sta gt_xh
    lda h_t1
    sta gt_y
    jsr hu_sees
    bcc hc_nsub
    lda gt_x
    sta n_tx
    lda gt_xh
    sta n_txh
    lda gt_y
    sta n_ty
    lda #1
    sta h_state
    lda #N_CHASE
    sta h_n
    jmp hc_direct
hc_nsub
    ; (just out of sight: to where it saw the sub last)
    lda h_state
    cmp #1
    bne hc_place
    lda #3
    jsr hu_go
hc_place
    ; making for a place (where the sub was, a decoy): straight there when
    ; it sees it; there and nothing (a decoy would have had it), it searches
    ; the room, pinging
    lda h_state
    cmp #2
    bcc hc_back
    cmp #4
    beq hc_back
    jsr hu_tgt
    jsr hu_sees
    bcc hc_back
    lda n_fdir
    cmp #$FF
    bne hc_direct
    lda #10
    sta h_ptimer
    lda #0
    sta h_ptimer+1
    lda n_sr
    jsr hu_search
hc_back
    ; off its path: back the way it came
    lda n_bcn
    beq hc_onpath
    dec n_bcn
    ldx n_bcn
    lda n_bc,x
    eor #2             ; (the way back)
    sta h_dir
    rts
hc_onpath
    ; (off its path farther than it could remember: its room's hub)
    lda n_lost
    beq hu_route
    jsr hu_here
    jsr w_scr
    asl
    cpy #ROOM_W
    bcc hc_lr
    ora #1
hc_lr
    jsr hu_put
    jmp hu_route
hc_direct
    ; (the way, n_fdir: remembered, to come back)
    lda n_fdir
    cmp #$FF
    beq hc_still
    sta h_dir
    ldx n_bcn
    cpx #BC_MAX
    bcs hc_full
    sta n_bc,x
    inc n_bcn
    rts
hc_full
    lda #1
    sta n_lost
    rts
hc_still
    sta h_dir
    rts

; along its route: toward its next point; there, on to the next; the
; route done, the next planned (a few times, then still a cell)
hu_route
    lda #4
    sta n_guard
hr_l
    lda n_np
    beq hr_plan
    ldx n_pi
    lda n_px,x
    sta gt_x
    lda n_pxh,x
    sta gt_xh
    lda n_py,x
    sta gt_y
    jsr hu_gp
    jsr hu_step
    cmp #$FE
    bne hr_ns
    inc n_pi
    lda n_pi
    cmp n_np
    bcc hr_l
    ; the route's done: in the next room, at the hub, at a lookout
    lda #0
    sta n_np
    lda n_to
    sta n_from
    cmp #4
    bcs hr_plan
    tax
    lda n_room
    clc
    adc room_d,x
    sta n_room
    txa
    eor #2
    sta n_from
hr_plan
    dec n_guard
    beq hr_wait
    jsr hu_plan
    jmp hr_l
hr_ns
    cmp #$FF
    beq hr_stuck
    sta h_dir
    rts
hr_stuck
    ; (never on its paths; if so, its room's hub)
    lda n_room
    jsr hu_put
    jmp hr_plan
hr_wait
    lda #$FF
    sta h_dir
    rts

; the next route, from where it is in n_room (n_from)
hu_plan
    lda n_troom
    cmp #$FF
    bne hp_t
    jsr hu_pick
hp_t
    lda n_room
    cmp n_troom
    bne hp_go
    ; in the room it was making for: to the hub, then (hunting) out to
    ; each lookout and back, then done
    lda n_from
    cmp #4
    beq hp_hub
    lda #4
    sta n_to
    jmp nv_route
hp_hub
    ; (hunting: out to each opening's mouth and back, then each lookout:
    ; n_look 0-3 the openings, 4 on the lookouts; its paths see the room)
    lda h_state
    beq hp_done
hp_tour
    lda n_look
    inc n_look
    cmp #4
    bcs hp_look
    tax
    ldy n_room
    lda g_mask,y
    and bitmask,x
    beq hp_tour
    txa
    ora #8
    sta n_to
    jmp nv_route
hp_look
    sbc #4
    cmp n_nlook
    bcs hp_done
    adc #5
    sta n_to
    jmp nv_route
hp_done
    lda #0
    sta h_state
    lda #N_PATROL
    sta h_n
    jsr hu_pick
    lda n_troom
    cmp n_room
    bne hp_go
    rts
hp_go
    ; the next room: the way nearer the room it's making for
    lda n_troom
    cmp n_rdroom
    beq hp_rd
    jsr nv_bfs
hp_rd
    ldx n_room
    lda h_rd,x
    sta n_dy
    lda g_mask,x
    sta n_dx
    lda MU_RND
    sta n_w
    ldy #4
hp_way
    lda n_w
    and #3
    tax
    lda bitmask,x
    and n_dx
    beq hp_wn
    lda n_room
    clc
    adc room_d,x
    tax
    lda h_rd,x
    cmp n_dy
    bcs hp_wn
    lda n_w
    and #3
    sta n_to
    jmp nv_route
hp_wn
    inc n_w
    dey
    bne hp_way
    ; (no way there: somewhere else)
    lda #$FF
    sta n_troom
    rts

; somewhere to patrol to: a random room
hu_pick
    lda #0
    sta n_look
    lda #ROOM_COLS*ROOM_ROWS
    jsr g_mod
    sta n_troom
    rts

; it makes for the place (n_tx...) as state A (3 where the sub was, 2 a
; decoy): its room (n_sr, n_troom); in the room it tours
; its paths until it sees the place
hu_go
    sta h_state
    lda #N_HUNT
    sta h_n
    lda n_tx
    sta h_t0
    lda n_txh
    sta h_t0h
    lda n_ty
    sta h_t1
    jsr w_scr
    asl
    cpy #ROOM_W
    bcc hg_l
    ora #1
hg_l
    sta n_sr
    sta n_troom
    lda #0
    sta n_look
    rts

; it searches room A (state 4): there, it tours its paths, pinging, then
; gives up and patrols
hu_search
    sta n_troom
    lda #4
    sta h_state
    lda #N_HUNT
    sta h_n
    lda #0
    sta n_look
    rts

; the place it makes for: (h_t0, h_t1)
hu_mark
    lda h_t0
    sta n_tx
    lda h_t0h
    sta n_txh
    lda h_t1
    sta n_ty
    rts

; (gt_x...) the place it makes for
hu_tgt
    lda n_tx
    sta gt_x
    lda n_txh
    sta gt_xh
    lda n_ty
    sta gt_y
    rts

; (gp_x...) the hunter's cell
hu_gp
    lda h_wx
    sta gp_x
    lda h_wxh
    sta gp_xh
    lda h_wy
    sta gp_y
    rts

; does it see (gt_x...)? Its walk from its cell gets there within WALK_MAX
; steps: carry set, n_fdir the first step ($FF: it's there)
hu_sees
    jsr hu_gp
    lda #$FF
    sta n_fdir
    lda #WALK_MAX
    sta n_vis
hv_walk
    jsr hu_step
    cmp #$FE
    beq hv_yes
    cmp #$FF
    beq hv_no
    ldx n_fdir
    cpx #$FF
    bne hv_mv
    sta n_fdir
hv_mv
    tax
    lda gp_x
    clc
    adc ddx,x
    sta gp_x
    lda gp_xh
    adc ddxh,x
    sta gp_xh
    lda gp_y
    clc
    adc ddy,x
    sta gp_y
    dec n_vis
    bne hv_walk
hv_no
    clc
    rts
hv_yes
    sec
    rts

; a step from (gp_x...) toward (gt_x...): the longer way first; blocked,
; the other (if it has one to go). A the way, $FE there, $FF stuck
hu_step
    lda gt_x
    sec
    sbc gp_x
    sta n_dx
    lda gt_xh
    sbc gp_xh
    sta n_dxh
    lda gt_y
    sec
    sbc gp_y
    sta n_dy
    ; |dx| (255 at most) and its way
    ldx #1
    lda n_dxh
    bpl hz_xp
    lda #0
    sec
    sbc n_dx
    sta n_dx
    lda #0
    sbc n_dxh
    sta n_dxh
    ldx #3
hz_xp
    lda n_dxh
    beq hz_xs
    lda #255
    sta n_dx
hz_xs
    lda n_dx
    bne hz_xw
    ldx #$FF
hz_xw
    stx n_wx
    ; |dy| and its way
    ldx #2
    lda n_dy
    bpl hz_yp
    eor #$FF
    clc
    adc #1
    sta n_dy
    ldx #0
hz_yp
    lda n_dy
    bne hz_yw
    ldx #$FF
hz_yw
    stx n_wy
    lda n_wx
    and n_wy
    cmp #$FF
    bne hz_go
    lda #$FE
    rts
hz_go
    lda n_dx
    cmp n_dy
    bcc hz_yf
    lda n_wx
    ldx n_wy
    jmp hz_try
hz_yf
    lda n_wy
    ldx n_wx
hz_try
    stx n_w2
    jsr hu_free
    bcs hz_out
    lda n_w2
    cmp #$FF
    beq hz_out
    jsr hu_free
    bcs hz_out
    lda #$FF
hz_out
    rts

; way A from (gp_x...): carry set if it's open; A kept
hu_free
    sta n_w1
    tax
    lda gp_x
    clc
    adc ddx,x
    sta h_t0
    lda gp_xh
    adc ddxh,x
    sta h_t0h
    lda gp_y
    clc
    adc ddy,x
    sta h_t1
    jsr hu_open
    lda n_w1
    rts

; world cell (h_t0, h_t1): carry set if it's open (water, a prize, the
; surface, an air pocket); in the sub's screen from the map, elsewhere from
; the rooms
hu_open
    lda h_t0
    cmp #<WORLD_W
    lda h_t0h
    sbc #>WORLD_W
    bcs ho_no
    lda h_t1
    cmp #WORLD_H
    bcs ho_no
    jsr w_scr
    cmp s_scr
    bne ho_rom
    lda map_lo,x
    sta s_mp
    lda map_hi,x
    sta s_mp+1
    lda (s_mp),y
    beq ho_yes
    lsr
    lsr
    cmp #SH_PRIZE
    beq ho_yes
    cmp #SH_SURF
    beq ho_yes
    cmp #SH_AIR
    beq ho_yes
ho_no
    clc
    rts
ho_rom
    jsr son_romcell
    beq ho_no
ho_yes
    sec
    rts

; the sub's ping (not a decoy's): heard, but only roughly where: a room
; of a screen within one of the sub's (columns and rows), and it searches
; there; not while it's on the sub, making for where it was, or after a
; decoy
hun_hearsub
    lda h_state
    beq hhs_go
    cmp #4
    bne hhs_out
hhs_go
    lda #3
    jsr g_mod
    clc
    adc s_sx
    sec
    sbc #1
    bpl hhs_c0
    lda #0
hhs_c0
    cmp #WORLD_COLS
    bcc hhs_c1
    lda #WORLD_COLS-1
hhs_c1
    sta n_w
    lda #3
    jsr g_mod
    clc
    adc s_sy
    sec
    sbc #1
    bpl hhs_r0
    lda #0
hhs_r0
    cmp #WORLD_ROWS
    bcc hhs_r1
    lda #WORLD_ROWS-1
hhs_r1
    tax
    lda n_w
hhs_row
    dex
    bmi hhs_scr
    clc
    adc #WORLD_COLS
    bne hhs_row
hhs_scr
    asl
    sta n_w
    lda MU_RND
    and #1
    ora n_w
    jmp hu_search
hhs_out
    rts

; can its ping reach the sub? The line of cells from it to the sub in the
; sub's screen (Bresenham's) with no rock on it: carry set if so
hun_los
    lda s_subx
    lsr
    lsr
    sta h_t0
    lda s_suby
    lsr
    lsr
    lsr
    sta h_t1
    lda h_dcx
    sta n_wx
    lda h_dcy
    sta n_wy
    ldx #1             ; |dx| (n_dx) and its step (n_dxh)
    lda h_t0
    sec
    sbc n_wx
    bcs hl_xp
    eor #$FF
    adc #1
    ldx #$FF
hl_xp
    sta n_dx
    stx n_dxh
    ldx #1             ; |dy| (n_dy) and its step (n_w)
    lda h_t1
    sec
    sbc n_wy
    bcs hl_yp
    eor #$FF
    adc #1
    ldx #$FF
hl_yp
    sta n_dy
    stx n_w
    lda n_dx           ; the error (n_w1): dx - dy
    sec
    sbc n_dy
    sta n_w1
hl_l
    lda n_wx
    cmp h_t0
    bne hl_go
    lda n_wy
    cmp h_t1
    beq hl_yes
hl_go
    lda n_w1           ; e2 = 2 error (n_w2): signed, it fits
    asl
    sta n_w2
    clc                ; e2 > -dy: a step across
    adc n_dy
    bmi hl_nx
    beq hl_nx
    lda n_w1
    sec
    sbc n_dy
    sta n_w1
    lda n_wx
    clc
    adc n_dxh
    sta n_wx
hl_nx
    lda n_w2           ; e2 < dx: a step down
    sec
    sbc n_dx
    bpl hl_ny
    lda n_w1
    clc
    adc n_dx
    sta n_w1
    lda n_wy
    clc
    adc n_w
    sta n_wy
hl_ny
    lda n_wx           ; (the sub's own cell needn't be water)
    cmp h_t0
    bne hl_cell
    lda n_wy
    cmp h_t1
    beq hl_yes
hl_cell
    lda n_wy
    jsr son_rowptr
    ldy n_wx
    lda (s_mp),y
    beq hl_l
    lsr
    lsr
    cmp #SH_PRIZE
    beq hl_l
    cmp #SH_SURF
    beq hl_l
    cmp #SH_AIR
    beq hl_l
    clc
    rts
hl_yes
    sec
    rts

; a decoy's ping at (h_t0, h_t1): a ping like the sub's, from anywhere, and
; it goes after the decoy whatever else it's doing (even the chase)
hun_hear
    jsr hu_mark
    lda #2
    jmp hu_go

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
; the prizes and the hunter show if they're within a few cells (the
; hunter doesn't hear it)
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
    rts

; its sonar: it pings as it comes into a new screen, and every HPING_T
; frames (HUNT_PING hunting or searching); not in the chase
hun_sonar
    lda h_scr
    cmp h_lastscr
    beq hn_same
    sta h_lastscr
    lda #20
    sta h_ptimer
    lda #0
    sta h_ptimer+1
hn_same
    lda h_state
    cmp #1
    bne hn_tick
    lda #HUNT_PING
    sta h_ptimer
    lda #0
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
hn_ping
    ldx #<HPING_T
    ldy #>HPING_T
    lda h_state
    cmp #3
    bcc hn_pt
    ldx #HUNT_PING
    ldy #0
hn_pt
    stx h_ptimer
    sty h_ptimer+1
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
    ; (from elsewhere: its bearing from the sub, the trig block's ANG, and
    ; its dots: 4 within 40 cells as the crow flies, 3 within 80, 2 within
    ; 120, else 1)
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
    rts
hn_there
    ; the sub's screen: its rays light the walls round it and it shows
    ; itself; if they reach the sub (nothing but water between: hun_los),
    ; it's found it (s_event 10, the first time): where the sub is, it makes
    ; for (unless it's after a decoy)
    lda h_x
    sta s_ox
    lda h_y
    sta s_oy
    jsr son_ping
    jsr hun_spot
    lda h_state
    cmp #2
    beq hn_out
    jsr hun_los
    bcc hn_out
    lda h_state
    cmp #3
    beq hn_found
    lda #10
    sta s_event
hn_found
    jsr hun_len
    jsr hu_mark
    lda #3
    jmp hu_go
hn_out
    rts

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

; destroyed (a decoy): it comes back far away, at the hub of a room in the
; screen farthest from the sub's (s_event 14)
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
    lda s_ray
    asl
    jsr hu_put
    lda #0
    sta h_state
    sta h_blipt
    sta h_onscr
    sta b_t
    lda #$FF
    sta n_troom
    lda #N_PATROL
    sta h_n
    rts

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
room_d   .byte 256-ROOM_COLS,1,ROOM_COLS,$FF   ; (the room next door, each way)
