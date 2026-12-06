; Sonar: the title's sonar (sonar.bas's titlescr, bank 7). A sub in the
; middle pings: a ring of 16 dots grows from it (each the trig block's turn
; of (r, 0) by k/16 of a turn; x in 160ths, so XR / 2), and the red sub
; lurking to one side shows as the ring passes it. And the best dive's line.
;
;   t_ring      the ring's 16 dots at radius t_r (lines): t_dx, t_dy
;   t_best      BEST DIVE: n OF N, in the status line's buffer (its first
;               20 columns); s_best kept from dive to dive (sonar.bas)

t_r      = $7097   ; the ring's radius (lines)
s_best   = $7096   ; the most prizes brought home in a dive
t_dx     = $70A0   ; [16] the dots' places (160ths)
t_dy     = $70B0   ; [16] (lines)
T_CX     = 80      ; the sub in the middle (160ths, lines)
T_CY     = 112

t_ring
    lda #0
    sta MU_X+1
    sta MU_Y
    sta MU_Y+1
    sta MU_T
    ldx #15
tr_dot
    txa
    asl
    asl
    asl
    asl
    sta MU_T+1
    lda t_r
    sta MU_X
    lda MU_X+1         ; XR / 2, signed (the sign from XR's high byte)
    cmp #$80
    ror
    lda MU_X
    ror
    clc
    adc #T_CX
    sta t_dx,x
    lda MU_Y
    clc
    adc #T_CY
    sta t_dy,x
    dex
    bpl tr_dot
    rts

t_best
    ldx #19
tb_l
    lda best_text,x
    clc
    adc #TEXTBASE
    sta HUD,x
    dex
    bpl tb_l
    lda s_best
    ldx #11
    jsr sh_num
    lda #NPRIZES
    ldx #17
    jmp sh_numl

best_text .byte "BEST DIVE:    OF    "
