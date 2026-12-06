; Sonar: the cave a seed makes (docs/DESIGN.md), at the start of a dive.
; Bank 8: it switches in the rooms' banks to read their places. The same
; steps as tools/seedlib.py, step for step, so the tools and the tests can
; see any seed's cave.
;
; The world is a grid of rooms (ROOM_COLS x ROOM_ROWS: two to a screen),
; each from the library (caves/rooms.txt, tools/cave.py: banks 1-6), its
; openings matching its neighbours'. The seed (four digits, g_seed) seeds
; the MathUnit's random generator (a write to MU_RND shifts a byte in);
; then:
;   the maze    a random walk over the grid; each room it comes to first,
;               the way it came opened (Aldous-Broder)
;   loops       a second way through here and there (LOOP_P of 256)
;   the rooms   the entrance in a random top-row room; in each other place
;               a random room with its openings
;   the pockets an air pocket in each block of 4 x 2 rooms (2 x 2
;               screens), in a random room of its 8: the room's place
;   the prizes  in NPRIZES of the other blocks (not the entrance's), the
;               same way
; Then the generator's state from before goes back (g_ent): the hunter's
; start and the rest stay random, whatever the cave.
;
;   gen_world   the cave of g_seed: g_map, the prizes, the pockets, the
;               start (g_scr, g_x, g_y)
;   t_roll      four random digits in g_seed; t_go: if the title says
;               RANDOM (t_rand)

g_map    = $6C00   ; [200] each place's room (while it's made: its openings,
                   ; N 1 E 2 S 4 W 8, and $80 once the walk's been there)
prz_scr  = $6CC8   ; [NPRIZES] each prize's screen and cell
prz_cx   = $6CDC
prz_cy   = $6CF0
pk_scr   = $6D04   ; [NPOCKETS] each air pocket's screen and middle cell
pk_cx    = $6D1D
pk_cy    = $6D36
g_scr    = $6D4F   ; the start: its screen, and the sub there (160ths, lines)
g_x      = $6D50
g_y      = $6D51
g_seed   = $6D52   ; [4] the cave's digits (0-9 each)
g_ent    = $6D56   ; [4] (the generator's state from before)
g_cur    = $6D5A   ; (the walk's place, its column, the places left)
g_col    = $6D5B
g_left   = $6D5C
g_n      = $6D5D   ; (g_mod's)
g_b      = $6D5E   ; (the block, its column and row)
g_bc     = $6D5F
g_br     = $6D60
g_need   = $6D61   ; (prizes still to place, blocks left)
g_bleft  = $6D62
g_sb     = $6D63   ; (the entrance's block)
g_k      = $6D64   ; (a prize's or pocket's slot)
g_c0     = $6D65   ; the entrance's column
g_row    = $6D66
g_nb     = $6D67

gen_world
    ; the generator's state, kept; the seed in, and a few thrown away
    ldx #3
gw_ent
    lda MU_RND
    sta g_ent,x
    dex
    bpl gw_ent
    lda #$FF           ; ($FF first: whatever it was, the digits make the same
    sta MU_RND         ; state)
    ldx #0
gw_seed
    lda g_seed,x
    sta MU_RND
    inx
    cpx #4
    bne gw_seed
    ldx #GEN_WARMUP
gw_warm
    lda MU_RND
    dex
    bne gw_warm
    ; the maze
    ldx #ROOM_COLS*ROOM_ROWS-1
    lda #0
gw_clr
    sta g_map,x
    dex
    cpx #$FF
    bne gw_clr
    lda #ROOM_COLS*ROOM_ROWS
    jsr g_mod
    sta g_cur
    jsr g_colof
    sta g_col
    ldx g_cur
    lda #$80
    sta g_map,x
    lda #ROOM_COLS*ROOM_ROWS-1
    sta g_left
gw_walk
    lda MU_RND
    and #3
    tay
    ldx g_cur
    cpy #1
    beq gw_e
    cpy #2
    beq gw_s
    cpy #3
    beq gw_w
    ; north
    cpx #ROOM_COLS
    bcc gw_walk
    txa
    sec
    sbc #ROOM_COLS
    jmp gw_to
gw_e
    lda g_col
    cmp #ROOM_COLS-1
    beq gw_walk
    inx
    txa
    jmp gw_to
gw_s
    cpx #ROOM_COLS*(ROOM_ROWS-1)
    bcs gw_walk
    txa
    clc
    adc #ROOM_COLS
    jmp gw_to
gw_w
    lda g_col
    beq gw_walk
    dex
    txa
gw_to
    ; (Y the way, A the room it comes to)
    sta g_nb
    tax
    lda g_map,x
    bmi gw_moved
    ora g_back,y
    ora #$80
    sta g_map,x
    ldx g_cur
    lda g_map,x
    ora g_bit,y
    sta g_map,x
    dec g_left
gw_moved
    lda g_nb
    sta g_cur
    lda g_col
    clc
    adc g_dcol,y
    sta g_col
    lda g_left
    bne gw_walk

    ; loops: a second way through here and there (south or east)
    ldx #0
    stx g_col
gw_loop
    lda MU_RND
    cmp #LOOP_P
    bcs gw_lnext
    and #1
    beq gw_le
    cpx #ROOM_COLS*(ROOM_ROWS-1)
    bcs gw_lnext
    lda g_map,x
    ora #4
    sta g_map,x
    lda g_map+ROOM_COLS,x
    ora #1
    sta g_map+ROOM_COLS,x
    jmp gw_lnext
gw_le
    lda g_col
    cmp #ROOM_COLS-1
    beq gw_lnext
    lda g_map,x
    ora #2
    sta g_map,x
    lda g_map+1,x
    ora #8
    sta g_map+1,x
gw_lnext
    inc g_col
    lda g_col
    cmp #ROOM_COLS
    bne gw_lc
    lda #0
    sta g_col
gw_lc
    inx
    cpx #ROOM_COLS*ROOM_ROWS
    bne gw_loop

    ; the entrance's column, then a room for each place
    lda #ROOM_COLS
    jsr g_mod
    sta g_c0
    ldx #0
gw_room
    stx g_cur
    lda g_map,x
    and #15
    cpx g_c0
    bne gw_rany
    lsr
    tay
    lda re_room,y
    jmp gw_rput
gw_rany
    tay
    lda rf_count,y
    jsr g_mod
    clc
    adc rf_first,y
gw_rput
    ldx g_cur
    sta g_map,x
    inx
    cpx #ROOM_COLS*ROOM_ROWS
    bne gw_room

    ; an air pocket in each block
    lda #0
    sta g_b
    sta g_bc
    sta g_br
gw_pock
    jsr g_pick
    ldy #2
    ldx g_b
    jsr g_place
    sta pk_scr,x
    lda g_row
    sta pk_cx,x
    tya
    sta pk_cy,x
    jsr g_nextb
    bcc gw_pock

    ; the prizes: NPRIZES of the other blocks, each as likely
    lda #NPRIZES
    sta g_need
    lda #NPOCKETS-1
    sta g_bleft
    lda g_c0
    lsr
    lsr
    sta g_sb
    lda #0
    sta g_b
    sta g_bc
    sta g_br
gw_prize
    lda g_b
    cmp g_sb
    beq gw_pnext
    lda g_bleft
    jsr g_mod
    cmp g_need
    bcs gw_pskip
    jsr g_pick
    ldy #0
    lda #NPRIZES
    sec
    sbc g_need
    tax
    jsr g_place
    sta prz_scr,x
    lda g_row
    sta prz_cx,x
    tya
    sta prz_cy,x
    dec g_need
gw_pskip
    dec g_bleft
gw_pnext
    jsr g_nextb
    bcc gw_prize

    ; the start: in the entrance room
    lda g_c0
    lsr
    sta g_scr
    lda g_c0
    and #1
    beq gw_sx
    lda #ROOM_W
gw_sx
    clc
    adc #ENT_X
    asl
    asl
    adc #2
    sta g_x
    lda #ENT_Y*8+4
    sta g_y
    ; the generator's state from before, back
    ldx #3
gw_back
    lda g_ent,x
    sta MU_RND
    dex
    bpl gw_back
    rts

; a random number below A (A > 0): the generator's byte, less A while it's
; A or more; Y kept
g_mod
    sta g_n
    lda MU_RND
gm_l
    cmp g_n
    bcc gm_out
    sbc g_n
    bcs gm_l
gm_out
    rts

; room A's column (A mod ROOM_COLS)
g_colof
    cmp #ROOM_COLS
    bcc gc_out
    sbc #ROOM_COLS
    bcs g_colof
gc_out
    rts

; a random room of the block (g_bc, g_br): g_cur
g_pick
    lda MU_RND
    and #7
    sta g_k
    ; its row: the block's two, plus k / 4; its column: the block's four,
    ; plus k & 3
    lda g_br
    asl
    sta g_row
    lda g_k
    lsr
    lsr
    clc
    adc g_row
    tax
    lda g_k
    and #3
    sta g_k
    lda g_bc
    asl
    asl
    adc g_k
    clc
    adc g_rrow,x
    sta g_cur
    rts

; room g_cur's place (Y: 0 its prize's, 2 its air pocket's): A its
; screen, g_row its column in it, Y its row; X kept
g_place
    stx g_k
    ldx g_cur
    lda g_map,x
    tax
    lda rm_bank,x
    sta currentbank
    sta BANKSEL
    lda rm_lo,x
    clc
    adc #<ROOM_META
    sta s_cp
    lda rm_hi,x
    adc #>ROOM_META
    sta s_cp+1
    lda (s_cp),y
    sta g_row
    iny
    lda (s_cp),y
    sta g_nb
    ; the column in the screen: the right-hand room's 20 on
    lda g_cur
    and #1
    beq gp_l
    lda g_row
    clc
    adc #ROOM_W
    sta g_row
gp_l
    ldy g_nb
    ldx g_k
    lda g_cur
    lsr
    rts

; the next block: carry set after the last
g_nextb
    inc g_b
    inc g_bc
    lda g_bc
    cmp #ROOM_COLS/4
    bcc gn_out
    lda #0
    sta g_bc
    inc g_br
gn_out
    lda g_b
    cmp #NPOCKETS
    rts

g_bit    .byte 1,2,4,8         ; the ways: N E S W
g_back   .byte 4,8,1,2         ; (the way back)
g_dcol   .byte 0,1,0,$FF
g_rrow   .byte 0,20,40,60,80,100,120,140,160,180   ; a row of rooms' first

; four random digits (g_seed); t_go, as a dive starts: RANDOM's (t_rand,
; title.asm)
t_go
    lda t_rand
    beq tg_out
t_roll
    ldx #3
tr_l
    lda #10
    jsr g_mod
    sta g_seed,x
    dex
    bpl tr_l
tg_out
    rts
