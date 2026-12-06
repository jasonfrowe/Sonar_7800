; Sonar: decoys (docs/DESIGN.md). Button 2 drops one where the sub is; a
; little after, it pings, DECOY_PINGS times, DECOY_GAP frames apart. Each of
; its pings is a ping from there: the rays light the walls round it (if
; it's in the sub's screen: son_ping from its place), and the sound goes
; out from it as a wave (hun_hear), so the hunter goes after the decoy. One
; at a time; DECOYS of them, the stock filled again at the surface
; (sonar.asm).
;
; This file is bank 7's, with the hunter (sonar.asm's far_ calls).
;
;   dec_init    at the start of a dive: a full stock
;   dec_drop    button 2: drop one (s_event 11), if there's one to drop
;   dec_tick    a frame: its pings (s_event 9)

d_left   = $7020   ; decoys in stock
d_on     = $7021   ; 1 while one's out
d_scr    = $7022   ; its screen, its place (160ths, lines), its world cell
d_x      = $7023
d_y      = $7024
d_wx     = $7025
d_wy     = $7026
d_timer  = $7027   ; frames to its next ping
d_pings  = $7028   ; pings it has left
d_flash  = $7029   ; frames its ping shows (sonar.bas draws it brighter)

DECOYS   = 3
DECOY_PINGS = 4
DECOY_FIRST = 45   ; frames from the drop to its first ping (get clear)
DECOY_GAP = 90     ; frames between its pings

dec_init
    lda #DECOYS
    sta d_left
    lda #0
    sta d_on
    sta d_flash
    rts

dec_drop
    lda d_on
    bne dd_out
    lda d_left
    beq dd_out
    dec d_left
    lda #1
    sta d_on
    lda s_scr
    sta d_scr
    lda s_subx
    sta d_x
    lda s_suby
    sta d_y
    jsr hun_len         ; (the sub's world cell: h_t0, h_t1)
    lda h_t0
    sta d_wx
    lda h_t1
    sta d_wy
    lda #DECOY_FIRST
    sta d_timer
    lda #DECOY_PINGS
    sta d_pings
    lda #11
    sta s_event
dd_out
    rts

dec_tick
    lda d_flash
    beq dt_f
    dec d_flash
dt_f
    lda d_on
    beq dt_out
    dec d_timer
    bne dt_out
    ; a ping: shown, the rays from it (in the sub's screen), a wave from it
    lda #20
    sta d_flash
    lda #9
    sta s_event
    lda d_scr
    cmp s_scr
    bne dt_wave
    lda d_x
    sta s_ox
    lda d_y
    sta s_oy
    jsr son_ping
dt_wave
    lda d_wx
    sta h_t0
    lda d_wy
    sta h_t1
    jsr hun_hear
    lda #DECOY_GAP
    sta d_timer
    dec d_pings
    bne dt_out
    ; spent
    lda #0
    sta d_on
dt_out
    rts
