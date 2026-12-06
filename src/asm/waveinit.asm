; Sonar: the sound field's window (wave.asm has the rest). Bank 8: it
; switches in the rooms' banks to read them (the cave's rooms: gen.asm).
;
; The field is a window of the world, FIELD_COLS x FIELD_ROWS screens (4 x 3,
; 160 x 69 cells), round the sub: the sub's screen with a screen of the
; world on each side where there is one. A world cell (wx, wy) is the
; field's (wx - f_x0, wy - f_y0). Entering a screen (son_load) may move the
; window (wave_window): the field is rebuilt from the rooms, BUILD_ROWS
; rows a frame (w_state 3, wave_build from son_tick: what a frame has to
; spare, 2 frames a room), silent; while it's
; building no sound goes and the hunter reads the ROM. Outside it, the
; hunter reads rock and water from the world's ROM (son_romcell), and no
; sound goes.
;
;   wave_window  the window for the sub's screen (s_sx, s_sy); moved (or
;                f_wc $FF: a new dive), the field to be rebuilt
;   wave_build   a screen of the window's field: rock, or water (son_tick
;                calls it while w_state is 3)
;   w2f          world cell (h_t0, h_t1) to the field's: Y its column, X its
;                row; carry set if it's outside the window
;   w_scr        world cell (h_t0, h_t1): A its screen, Y and X its column
;                and row in it
;
; A world column is 16-bit (h_t0 and h_t0h, h_wx and h_wxh...: 10 screens
; across is 400 columns), a row 8-bit (10 down is 230).
;   son_romread  world cell (h_t0, h_t1): W_ROCK or W_QUIET, from the
;                world's ROM (its bank left in)
;   son_romcell  the same, called from bank 7 (the hunter): bank 7 back

f_wc     = $708C   ; the window's first screen column and row
f_wr     = $708D
f_x0     = $708E   ; and its first world column and row
f_y0     = $708F
f_x0h    = $70C3   ; (its first world column's high byte)
s_t1x    = $70C9   ; (son_romread's)
w_tmp    = $70CA   ; (w_scr's)

wave_window
    ; its first column: the sub's, less one, kept in the world
    lda s_sx
    beq ww_c
    sec
    sbc #1
ww_c
    cmp #WORLD_COLS-FIELD_COLS+1
    bcc ww_c2
    lda #WORLD_COLS-FIELD_COLS
ww_c2
    sta s_t0
    lda s_sy
    beq ww_r
    sec
    sbc #1
ww_r
    cmp #WORLD_ROWS-FIELD_ROWS+1
    bcc ww_r2
    lda #WORLD_ROWS-FIELD_ROWS
ww_r2
    sta s_t1
    lda s_t0
    cmp f_wc
    bne ww_move
    lda s_t1
    cmp f_wr
    bne ww_move
    rts
ww_move
    lda s_t0
    sta f_wc
    tax
    lda scr_x40,x
    sta f_x0
    lda scr_x40h,x
    sta f_x0h
    lda s_t1
    sta f_wr
    tax
    lda scr_y23,x
    sta f_y0
    ; to be built, rows of its rooms a frame, from the first: no sound meanwhile
    lda #3
    sta w_state
    lda #0
    sta w_x            ; (the window's room column and screen row to build,
    sta w_y            ; and the screen's row)
    sta w_d
    sta w_miss
    rts

BUILD_ROWS = 12    ; rows of a room built a frame (240 cells)

; a frame of the window's field: rows of its rooms, rock or water (water,
; the surface), all quiet; after the last, the wave's state fresh
wave_build
    lda #BUILD_ROWS
    sta w_n
    ; the room (the window's room column w_x, screen row w_y): its bank,
    ; and its row w_d
    lda f_wr
    clc
    adc w_y
    tax
    lda scr_row,x
    clc
    adc f_wc
    asl
    clc
    adc w_x
    tax
    lda g_map,x
    tax
    lda rm_bank,x
    sta currentbank
    sta BANKSEL
    ldy w_d
    lda rm_lo,x
    clc
    adc row20_lo,y
    sta s_cp
    lda rm_hi,x
    adc row20_hi,y
    sta s_cp+1
    ; (its first column in the field: w_x * 20)
    lda w_x
    asl
    asl
    sta w_tmp
    asl
    asl
    clc
    adc w_tmp
    sta w_tmp
wi_row
    ; the field's row (the screen row's first, plus this row)
    ldx w_y
    lda scr_y23,x
    clc
    adc w_d
    tax
    lda fld_lo,x
    clc
    adc w_tmp
    sta s_mp
    lda fld_hi,x
    adc #0
    sta s_mp+1
    ldy #0
wi_cell
    lda (s_cp),y
    beq wi_water
    cmp #SH_SURF*4+3
    beq wi_water
    lda #W_ROCK
    bne wi_put
wi_water
    lda #W_QUIET
wi_put
    sta (s_mp),y
    iny
    cpy #ROOM_W
    bne wi_cell
    lda s_cp
    clc
    adc #ROOM_W
    sta s_cp
    bcc wi_nc
    inc s_cp+1
wi_nc
    inc w_d
    lda w_d
    cmp #ROWS
    beq wi_snext
    dec w_n
    bne wi_row
    rts
wi_snext
    ; the next room
    lda #0
    sta w_d
    inc w_x
    lda w_x
    cmp #FIELD_COLS*2
    bcc wi_more
    lda #0
    sta w_x
    inc w_y
    lda w_y
    cmp #FIELD_ROWS
    bcs wi_done
wi_more
    rts
wi_done
    lda #0
    sta w_state
    sta w_id
    sta w_miss
    sta w_head
    sta w_head+1
    sta w_tail
    sta w_tail+1
    ; (an empty box: nothing to clear)
    lda #255
    sta w_miny
    sta w_age
    lda #0
    sta w_maxy
    rts

; world cell (h_t0, h_t1) to the field's: Y its column, X its row; carry
; set if it's outside the window
w2f
    lda h_t0
    sec
    sbc f_x0
    tay
    lda h_t0h
    sbc f_x0h
    bne w2f_off
    cpy #FIELD_W
    bcs w2f_out
    lda h_t1
    sec
    sbc f_y0
    cmp #FIELD_H
    bcs w2f_out
    tax
    clc
w2f_out
    rts
w2f_off
    sec
    rts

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

; (from bank 7) world cell (h_t0, h_t1), read from the world's ROM: W_ROCK
; or W_QUIET; its bank switched in to read, and bank 7 back
son_romcell
    jsr son_romread
    ldx #MUSIC_BANK
    stx currentbank
    stx BANKSEL
    cmp #W_ROCK        ; (the flags for what was read)
    rts

; world cell (h_t0, h_t1), read from the world's ROM: W_ROCK or W_QUIET
; (water, a prize, the surface); its bank left in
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
