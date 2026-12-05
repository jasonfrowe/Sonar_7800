; Sonar: sound that travels through the water (docs/DESIGN.md).
;
; The sound field is the cart's RAM at $4000: a byte for each cell of the
; whole world (WORLD_W x WORLD_H, fld_lo/fld_hi its rows). Rock is 254,
; water out of earshot 255, and water a wave has reached its distance from
; the sound's source, by the way through (0-127). A ping (wave_start)
; starts a wave at the sub: wave_tick first clears the last wave (only the
; box it reached), then spreads the new one, W_PER_FRAME cells a frame,
; breadth first, as far as HEAR cells. So the sound bends round corners,
; rock muffles it, and far water takes longer to hear it. The hunter
; (hunter.asm) hears a wave that reaches it, and follows the distances
; down to where the sound came from: always the shortest way.
;
;   wave_init   at the start of a dive: the field from the world's screens
;               (rock or water), silent
;   wave_start  a sound at the world cell (h_t0, h_t1)
;   wave_tick   a frame of the wave

FIELD    = $4000
QX       = $6C00   ; the wave's queue: x and y, 512 cells each (a ring)
QY       = $6E00
w_state  = $7000   ; 0 silent, 1 clearing the last wave, 2 spreading
w_head   = $7001   ; [2] the queue's head and tail (0-511)
w_tail   = $7003   ; [2]
w_minx   = $7005   ; the box the wave has reached
w_maxx   = $7006
w_miny   = $7007
w_maxy   = $7008
w_cy     = $7009   ; the row being cleared, of the last wave's box:
w_cminx  = $700A
w_cmaxx  = $700B
w_cmaxy  = $700C
w_sx     = $700D   ; the new wave's source
w_sy     = $700E
w_x      = $700F   ; the cell being spread from, its distance, cells left
w_y      = $7010   ; this frame
w_d      = $7011
w_n      = $7012
w_id     = $7013   ; counts the waves (the hunter hears each once)
w_px     = $7014   ; a cell to queue
w_py     = $7015
w_pu     = temp1   ; (zero page) the row above, and below
w_pd     = temp3

W_ROCK   = 254
W_QUIET  = 255
W_PER_FRAME = 20
CLEAR_ROWS = 8     ; rows of the last wave cleared a frame

wave_init
    ; every screen's cells: rock, or water (water, a prize, the surface)
    lda #0
    sta w_n
wi_scr
    ldx w_n
    lda scr_bank,x
    sta currentbank
    sta BANKSEL
    lda scr_lo,x
    sta s_cp
    lda scr_hi,x
    sta s_cp+1
    txa
    ldx #0
wi_div
    cmp #WORLD_COLS
    bcc wi_divd
    sbc #WORLD_COLS
    inx
    bne wi_div
wi_divd
    tay
    lda scr_x40,y
    sta w_x            ; the screen's first world column
    lda scr_y23,x
    sta w_y            ; and row
    lda #0
    sta w_d            ; its row
wi_row
    lda w_y
    clc
    adc w_d
    tax
    lda fld_lo,x
    clc
    adc w_x
    sta s_mp
    lda fld_hi,x
    adc #0
    sta s_mp+1
    ldy #0
wi_cell
    lda (s_cp),y
    beq wi_water
    cmp #SH_PRIZE*4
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
    cpy #40
    bne wi_cell
    lda s_cp
    clc
    adc #40
    sta s_cp
    bcc wi_nc
    inc s_cp+1
wi_nc
    inc w_d
    lda w_d
    cmp #ROWS
    bne wi_row
    inc w_n
    lda w_n
    cmp #NSCREENS
    beq wi_done
    jmp wi_scr
wi_done
    lda #0
    sta w_state
    sta w_id
    sta w_head
    sta w_head+1
    sta w_tail
    sta w_tail+1
    ; (an empty box: nothing to clear)
    lda #255
    sta w_miny
    lda #0
    sta w_maxy
    rts

wave_start
    lda h_t0
    sta w_sx
    lda h_t1
    sta w_sy
    ; clear the last wave's box first (unless it's being cleared already)
    lda w_state
    cmp #1
    beq ws_out
    lda w_minx
    sta w_cminx
    lda w_maxx
    sta w_cmaxx
    lda w_miny
    sta w_cy
    lda w_maxy
    sta w_cmaxy
    lda #1
    sta w_state
ws_out
    rts

wave_tick
    lda w_state
    cmp #1
    beq wt_clear
    cmp #2
    bne wt_out
    jmp wt_spread
wt_out
    rts

wt_clear
    ; the last wave's cells back to quiet, CLEAR_ROWS rows a frame
    lda #CLEAR_ROWS
    sta w_n
wc_row
    lda w_cy
    cmp w_cmaxy
    beq wc_go
    bcs wt_seed
wc_go
    tax
    lda fld_lo,x
    sta s_mp
    lda fld_hi,x
    sta s_mp+1
    ldy w_cminx
wc_cell
    lda (s_mp),y
    cmp #128
    bcs wc_next
    lda #W_QUIET
    sta (s_mp),y
wc_next
    cpy w_cmaxx
    iny
    bcc wc_cell
    inc w_cy
    dec w_n
    bne wc_row
    rts
wt_seed
    ; cleared: the new wave starts at its source
    ldx w_sy
    lda fld_lo,x
    sta s_mp
    lda fld_hi,x
    sta s_mp+1
    ldy w_sx
    lda #0
    sta (s_mp),y
    sta w_head
    sta w_head+1
    sta w_tail
    sta w_tail+1
    lda w_sx
    sta w_px
    sta w_minx
    sta w_maxx
    lda w_sy
    sta w_py
    sta w_miny
    sta w_maxy
    jsr wq_push
    inc w_id
    lda #2
    sta w_state
    rts

wt_spread
    lda #W_PER_FRAME
    sta w_n
wp_cell
    ; the next cell (the queue empty: the wave's done)
    lda w_head
    cmp w_tail
    bne wp_pop
    lda w_head+1
    cmp w_tail+1
    bne wp_pop
    lda #0
    sta w_state
    rts
wp_pop
    ldx w_head
    lda w_head+1
    bne wp_pophi
    lda QX,x
    sta w_x
    lda QY,x
    sta w_y
    jmp wp_popped
wp_pophi
    lda QX+256,x
    sta w_x
    lda QY+256,x
    sta w_y
wp_popped
    inc w_head
    bne wp_hok
    lda w_head+1
    eor #1
    sta w_head+1
wp_hok
    ; its row, and the rows above and below; its distance
    ldx w_y
    lda fld_lo,x
    sta s_mp
    lda fld_hi,x
    sta s_mp+1
    lda fld_lo-1,x
    sta w_pu
    lda fld_hi-1,x
    sta w_pu+1
    lda fld_lo+1,x
    sta w_pd
    lda fld_hi+1,x
    sta w_pd+1
    ldy w_x
    lda (s_mp),y
    cmp #HEAR
    bcs wp_next
    adc #1
    sta w_d
    ; the four cells round it: quiet water gets the next distance, and
    ; goes in the queue
    dey
    lda (s_mp),y
    cmp #W_QUIET
    bne wp_r
    lda w_d
    sta (s_mp),y
    sty w_px
    lda w_y
    sta w_py
    jsr wq_push
wp_r
    ldy w_x
    iny
    lda (s_mp),y
    cmp #W_QUIET
    bne wp_u
    lda w_d
    sta (s_mp),y
    sty w_px
    lda w_y
    sta w_py
    jsr wq_push
wp_u
    ldy w_x
    lda (w_pu),y
    cmp #W_QUIET
    bne wp_dn
    lda w_d
    sta (w_pu),y
    sty w_px
    ldx w_y
    dex
    stx w_py
    jsr wq_push
wp_dn
    ldy w_x
    lda (w_pd),y
    cmp #W_QUIET
    bne wp_next
    lda w_d
    sta (w_pd),y
    sty w_px
    ldx w_y
    inx
    stx w_py
    jsr wq_push
wp_next
    dec w_n
    beq wp_out
    jmp wp_cell
wp_out
    rts

; (w_px, w_py) into the queue, and the wave's box grows to take it in
wq_push
    ldx w_tail
    lda w_tail+1
    bne wq_hi
    lda w_px
    sta QX,x
    lda w_py
    sta QY,x
    jmp wq_inc
wq_hi
    lda w_px
    sta QX+256,x
    lda w_py
    sta QY+256,x
wq_inc
    inc w_tail
    bne wq_box
    lda w_tail+1
    eor #1
    sta w_tail+1
wq_box
    lda w_px
    cmp w_minx
    bcs wq_b1
    sta w_minx
wq_b1
    cmp w_maxx
    bcc wq_b2
    sta w_maxx
wq_b2
    lda w_py
    cmp w_miny
    bcs wq_b3
    sta w_miny
wq_b3
    cmp w_maxy
    bcc wq_b4
    sta w_maxy
wq_b4
    rts
