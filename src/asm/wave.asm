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
;               (rock or water), silent (waveinit.asm: bank 8, it reads
;               the world's banks)
;   wave_start  a sound at the world cell (h_t0, h_t1)
;   wave_search the hunter's way to the world cell (h_t0, h_t1): a wave from
;               there that's no sound (w_kind 1: hunter.asm doesn't hear
;               it), as far as SEARCH_MAX (all of it: wherever the hunter
;               goes in it, the way's there); the hunter follows it down.
;               Done without reaching the hunter, it's a miss (w_miss: the
;               hunter picks another target)
;   wave_tick   a frame of the wave
;
; This file is bank 7's (with the music and the hunter): it only uses the
; RAM, so it runs while bank 7 is switched in.

FIELD    = $4000
QX       = $7300   ; the wave's queue: x and y, 1024 cells each (a ring;
QY       = $7700   ; the head and tail 0-1023)
w_qp     = temp5   ; (zero page) a queue page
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
w_kind   = $7075   ; 0 a sound, 1 the hunter's search
w_max    = $7076   ; how far it spreads (cells)
w_miss   = $708B   ; 1: a search wave ran out without reaching the hunter
                   ; (its target too far round the rock: it picks another)
w_age    = $7080   ; frames since the wave started (to 255): an old wave's
                   ; distances stay in the field, but it's no longer heard
WAVE_FRESH = 180   ; frames a wave can be heard (it's spread by then)
w_pu     = temp1   ; (zero page) the row above, and below
w_pd     = temp3

W_ROCK   = 254
W_QUIET  = 255
W_PER_FRAME = 20
W_BUSY   = 6       ; cells a frame while a ping's rays are out (they're
                   ; costly: the frame's time is shared)
TRACK_W  = 32      ; cells a tracking fix spreads (the engine's range)
SEARCH_MAX = 120   ; cells: how far a search wave may spread
CLEAR_ROWS = 3     ; rows of the last wave cleared a frame

wave_start
    lda #0
    sta w_kind
    lda #HEAR
    sta w_max
    bne ws_go
wave_track
    ; (a tracking fix: a sound, not far)
    lda #0
    sta w_kind
    lda #TRACK_W
    sta w_max
    bne ws_go
wave_search
    lda #1
    sta w_kind
    lda #SEARCH_MAX
    sta w_max
ws_go
    lda #0
    sta w_miss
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
    lda w_age
    cmp #255
    beq wt_aged
    inc w_age
wt_aged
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
    lda #0
    sta w_age
    lda #2
    sta w_state
    rts

wt_spread
    lda #W_PER_FRAME
    ldx s_ping
    beq wt_sn
    lda #W_BUSY
wt_sn
    sta w_n
wp_cell
    ; the next cell (the queue empty: the wave's done; a search, not having
    ; reached the hunter: a miss)
    lda w_head
    cmp w_tail
    bne wp_pop
    lda w_head+1
    cmp w_tail+1
    bne wp_pop
    lda #0
    sta w_state
    ; (a search that didn't reach the hunter: a miss)
    lda w_kind
    beq wp_done
    ldx h_wy
    lda fld_lo,x
    sta s_mp
    lda fld_hi,x
    sta s_mp+1
    ldy h_wx
    lda (s_mp),y
    cmp #128
    lda #0
    rol
    sta w_miss
wp_done
    rts
wp_pop
    lda #<QX
    sta w_qp
    lda #>QX
    clc
    adc w_head+1
    sta w_qp+1
    ldy w_head
    lda (w_qp),y
    sta w_x
    lda w_qp+1
    clc
    adc #>(QY-QX)
    sta w_qp+1
    lda (w_qp),y
    sta w_y
    inc w_head
    bne wp_hok
    lda w_head+1
    clc
    adc #1
    and #3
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
    cmp w_max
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
    lda #<QX
    sta w_qp
    lda #>QX
    clc
    adc w_tail+1
    sta w_qp+1
    ldy w_tail
    lda w_px
    sta (w_qp),y
    lda w_qp+1
    clc
    adc #>(QY-QX)
    sta w_qp+1
    lda w_py
    sta (w_qp),y
    inc w_tail
    bne wq_box
    lda w_tail+1
    clc
    adc #1
    and #3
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
