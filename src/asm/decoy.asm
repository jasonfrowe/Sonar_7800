; Sonar: decoys (docs/DESIGN.md). The sub carries DECOYS for the whole dive.
; Button 2 drops one where the sub is; a little after, it starts pinging,
; DECOY_PINGS times, DECOY_GAP frames apart (about 25 seconds), then it's
; spent. Up to DECOYS can be out at once, each in its own screen, pinging
; whether the sub's there or not. A hunter that reaches one (within a cell)
; is destroyed: the decoy goes, and the hunter comes back far away
; (hun_respawn: s_event 14). Each of its pings is a ping from there: the rays light the walls
; round it (if it's in the sub's screen: son_ping from its place), and the
; hunter hears it from anywhere, a ping like the sub's (hun_hear): pulled a
; screen nearer, it goes for the decoy whatever it was doing.
;
; This file is bank 7's, with the hunter (sonar.asm's far_ calls).
;
;   dec_init    at the start of a dive: all of them aboard
;   dec_drop    button 2: drop one (s_event 11), if there's one aboard
;   dec_tick    a frame: their pings (s_event 9 for one in the sub's
;               screen), and a hunter reaching one

d_left   = $7050   ; decoys aboard
d_on     = $7051   ; [3] 1 while it's out
d_scr    = $7054   ; [3] its screen
d_x      = $7057   ; [3] its place (160ths)
d_y      = $705A   ; [3] (lines)
d_wx     = $705D   ; [3] its world cell
d_wy     = $7060   ; [3]
d_timer  = $7063   ; [3] frames to its next ping
d_pings  = $7066   ; [3] pings it has left
d_flash  = $7069   ; [3] frames its ping shows (sonar.bas draws it bright)
d_wxh    = $70C5   ; [3] its world column's high byte

DECOYS   = 3
DECOY_PINGS = 15
DECOY_FIRST = 45   ; frames from the drop to its first ping (get clear)
DECOY_GAP = 100    ; frames between its pings

dec_init
    lda #DECOYS
    sta d_left
    ldx #DECOYS-1
    lda #0
di_l
    sta d_on,x
    sta d_flash,x
    dex
    bpl di_l
    rts

dec_drop
    lda d_left
    beq dd_out
    ; a free one
    ldx #DECOYS-1
dd_find
    lda d_on,x
    beq dd_put
    dex
    bpl dd_find
dd_out
    rts
dd_put
    stx s_t2
    dec d_left
    lda #1
    sta d_on,x
    lda s_scr
    sta d_scr,x
    lda s_subx
    sta d_x,x
    lda s_suby
    sta d_y,x
    jsr hun_len         ; (the sub's world cell: h_t0, h_t1)
    ldx s_t2
    lda h_t0
    sta d_wx,x
    lda h_t0h
    sta d_wxh,x
    lda h_t1
    sta d_wy,x
    lda #DECOY_FIRST
    sta d_timer,x
    lda #DECOY_PINGS
    sta d_pings,x
    lda #11
    sta s_event
    rts

dec_tick
    ldx #DECOYS-1
dt_l
    stx s_t2
    lda d_flash,x
    beq dt_f
    dec d_flash,x
dt_f
    lda d_on,x
    bne dt_out
    jmp dt_next
dt_out
    ; the hunter on it (within a cell; the columns 16-bit): destroyed
    lda h_wx
    sec
    sbc d_wx,x
    tay
    lda h_wxh
    sbc d_wxh,x
    sta s_t1
    tya
    clc
    adc #1
    tay
    lda s_t1
    adc #0
    bne dt_miss
    cpy #3
    bcs dt_miss
    lda h_wy
    sec
    sbc d_wy,x
    clc
    adc #1
    cmp #3
    bcs dt_miss
    lda #0
    sta d_on,x
    jsr hun_respawn
    jmp dt_next
dt_miss
    dec d_timer,x
    bne dt_next
    ; a ping: shown, the rays from it (in the sub's screen), a wave from it
    lda #20
    sta d_flash,x
    lda d_scr,x
    cmp s_scr
    bne dt_wave
    lda #9
    sta s_event
    lda d_x,x
    sta s_ox
    lda d_y,x
    sta s_oy
    jsr son_ping
    ldx s_t2
dt_wave
    lda d_wx,x
    sta h_t0
    lda d_wxh,x
    sta h_t0h
    lda d_wy,x
    sta h_t1
    jsr hun_hear
    ldx s_t2
    lda #DECOY_GAP
    sta d_timer,x
    dec d_pings,x
    bne dt_next
    ; spent
    lda #0
    sta d_on,x
dt_next
    ldx s_t2
    dex
    bmi dt_done
    jmp dt_l
dt_done
    rts
