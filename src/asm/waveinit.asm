; Sonar: the sound field's start (wave.asm has the rest). Bank 8: it
; switches in each of the world's banks to read the screens.

; every screen's cells: rock, or water (water, a prize, the surface), all
; quiet
wave_init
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

