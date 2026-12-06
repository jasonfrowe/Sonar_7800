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

; The cave: RANDOM (t_rand 1: a new one each dive, its digits drawn as the
; dive starts), or the four digits (g_seed) the stick chose. The stick's
; first push shows the last cave's (to play it again, or change it); then
; left and right pick a digit, up and down change it (it blinks a while).
; The generator's stirred every frame the title waits, so the cave drawn
; and the hunter's start are the press's.
;
;   t_cave      a frame: the stick, and the line (HUD+20, 12 columns)
;   t_cavetext  the line, no blink; t_cavedig the digits always (the ending)
;   (t_roll, t_go: gen.asm, bank 8)

t_rand   = $6CE4   ; 1: a random cave each dive
t_cur    = $6CE5   ; the digit the stick changes (0-3)
t_held   = $6CE6   ; 1 while the stick's held
t_edit   = $6CE7   ; frames the digit blinks
T_STICK  = $0280   ; (the RIOT's SWCHA: player 1's stick, the high 4 bits:
                   ; right, left, down, up; 0 pushed)

t_cave
    lda MU_RND         ; (stirred)
    lda T_STICK
    eor #$FF
    and #$F0
    bne tc_push
    sta t_held
    beq tc_draw
tc_push
    ldx t_held
    bne tc_draw
    inc t_held
    ldx #180
    stx t_edit
    ldx t_rand
    beq tc_edit
    ; (the first push: the last cave's digits)
    ldx #0
    stx t_rand
    stx t_cur
    beq tc_draw
tc_edit
    ldx t_cur
    asl
    bcc tc_nr
    cpx #3             ; right
    beq tc_draw
    inc t_cur
    bne tc_draw
tc_nr
    asl
    bcc tc_nl
    cpx #0             ; left
    beq tc_draw
    dec t_cur
    jmp tc_draw
tc_nl
    asl
    bcc tc_nd
    dec g_seed,x       ; down
    bpl tc_draw
    lda #9
    sta g_seed,x
    bne tc_draw
tc_nd
    inc g_seed,x       ; up
    lda g_seed,x
    cmp #10
    bcc tc_draw
    lda #0
    sta g_seed,x
tc_draw
    jsr t_cavetext
    ; the digit being changed blinks
    lda t_edit
    beq tc_out
    dec t_edit
    and #16
    beq tc_out
    lda t_rand
    bne tc_out
    lda t_cur
    clc
    adc #26
    tax
    lda #TEXTBASE+32
    sta HUD,x
tc_out
    rts

t_cavetext
    ldx #11
    ldy t_rand
    bne tt_rand
t_cavedig
    ldx #11
tt_l
    lda cave_text,x
    clc
    adc #TEXTBASE
    sta HUD+20,x
    dex
    bpl tt_l
    ldx #3
tt_d
    lda g_seed,x
    clc
    adc #TEXTBASE+48
    sta HUD+26,x
    dex
    bpl tt_d
    rts
tt_rand
    lda rand_text,x
    clc
    adc #TEXTBASE
    sta HUD+20,x
    dex
    bpl tt_rand
    rts

cave_text .byte " CAVE       "
rand_text .byte "CAVE: RANDOM"
