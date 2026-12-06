; ===========================================================================
; Sound: music on the POKEYs, effects on the TIA.
;
; Two POKEYs (pk2 = 1):
;   voice 0  lead      POKEY 1 ($0450) channels 1+2 joined, 16 bits, 1.79 MHz
;   voice 1  bass      POKEY 1 channels 3+4 joined, 16 bits, 1.79 MHz
;   voice 2  harmony   POKEY 2 ($0440) channel 1, 8 bits, 64 kHz (f8tab)
;   voice 3  pad       POKEY 2 channel 2, 8 bits, 64 kHz
;   voice 4  drums     POKEY 2 channel 3: kick, snare, tom (drum macros)
;   voice 5  hats      POKEY 2 channel 4 (drum macros)
; One POKEY (pk2 = 0, the fallback: a 7800GD, most carts):
;   voice 0  lead      POKEY 1 channels 1+2 joined, 16 bits, 1.79 MHz
;   voice 1  bass      POKEY 1 channel 3, 8 bits, 64 kHz, an octave up
;   voice 4  drums     POKEY 1 channel 4 (the beat survives)
;   voices 2, 3, 5     not played
;   effects            TIA channels 0 and 1 (sfx_on = 0: left alone, for
;                      slop ROMs that drive the TIA themselves)
;
; mus_frame counts the frames since the song started (wrapping at 256): the
; game reads the beat from it (songs are whole bars of 128 frames).
;
; Sonar: the game never sets the voice mask or the key mid-bar. It sets
; mus_pmask and mus_ptrans, and they take effect at the next bar line (and
; at a song's start), so a voice comes in, or the tune moves down a key,
; where a phrase does, not in the middle of one. mus_gtrans transposes the
; melodic voices (0-3: the drums don't).
;
; The player and its data live in bank 7 (Sonar): 7800basic's userinterrupt
; (sonar.bas) switches bank 7 in at $8000 for snd_tick and back, and
; sonar.asm's mus_call does the same for the game's calls. Its RAM is the
; cart's ($7100 up), there whatever bank is in. sfx_on is 0 (Sonar's
; effects are sonar.bas's own, on the TIA).
;
; Music data (gen/music.asm, from tools/music.py), per voice a stream:
;   $00-$7F n d   note n (plus the voice's transpose) for d frames
;   $80 d         rest (d frames)
;   $81 i         instrument i (envelope, arpeggio)
;   $82 lo hi     jump      $83 lo hi   call (one level)   $84 return
;   $85 t         transpose $86         end of the voice
; A song: speed (frames a sixteenth), voice mask, six stream addresses.
; Runs in the NMI (snd_tick, from 7800basic's userinterrupt), in vblank.
;
; From Man Yells at Cloud, from Cosmic Arc II (src/asm/sound.asm), from
; Super Mega Pinball 7800.
; Zero page $B0-$B5 is in 7800basic's tracker block, unused here.
; ===========================================================================

PKA     = $0450     ; POKEY 1
PKB     = $0440     ; POKEY 2 (cart type bit 10: tools/a78header.py)

PKA_AUDF1 = PKA+0
PKA_AUDC1 = PKA+1
PKA_AUDF2 = PKA+2
PKA_AUDC2 = PKA+3
PKA_AUDF3 = PKA+4
PKA_AUDC3 = PKA+5
PKA_AUDF4 = PKA+6
PKA_AUDC4 = PKA+7
PKA_AUDCTL = PKA+8
PKA_SKCTL = PKA+15
PKB_AUDF1 = PKB+0
PKB_AUDC1 = PKB+1
PKB_AUDF2 = PKB+2
PKB_AUDC2 = PKB+3
PKB_AUDF3 = PKB+4
PKB_AUDC3 = PKB+5
PKB_AUDF4 = PKB+6
PKB_AUDC4 = PKB+7
PKB_AUDCTL = PKB+8
PKB_SKCTL = PKB+15

musp    = $B0   ; 2
musq    = $B2   ; 2
mtmp    = $B4
mtmp2   = $B5


mus_on    = $7100
mus_speed = $7101
mus_mask  = $7102
m_ptrlo   = $7104 ; [6]
m_ptrhi   = $710A
m_wait    = $7110
m_note    = $7116
m_trans   = $711C
m_envlo   = $7122
m_envhi   = $7128
m_arplo   = $712E
m_arphi   = $7134
m_arpblo  = $713A
m_arpbhi  = $7140
m_retlo   = $7146
m_rethi   = $714C
m_ins     = $7152
m_vol     = $7158
m_off     = $715E ; arpeggio offset this frame
m_done    = $7164
m_guard   = $716A
sfx_id    = $717A ; [2] per TIA channel
sfx_lo    = $717C
sfx_hi    = $717E
pk2       = $7180 ; 1: a second POKEY at $0440
mus_frame = $7181
mus_gtrans = $7184 ; the transpose of the melodic voices (0-3), signed
mus_ptrans = $7185 ; and the next one: it takes effect at the next bar line
mus_pmask  = $7186 ; the next voice mask: at the next bar line too
mus_bar    = $7187 ; [2] frames to the next bar line
mus_blen   = $7189 ; [2] frames a bar (16 sixteenths at the song's speed)
sfx_on    = $7182
mus_cur   = $7183 ; the song mus_play started

snd_init
    jsr snd_detect
    lda #1
    sta sfx_on
    lda #0
    sta mus_on
    sta sfx_id
    sta sfx_id+1
    sta AUDV0
    sta AUDV1
mus_silence
; (POKEY 2's registers only if it's really there: on a cart that mirrors
; POKEY 1 at $0440 they'd undo POKEY 1's)
    lda #0
    sta PKA_SKCTL
    ldx #7
mus_silence_s
    sta PKA,x
    dex
    bpl mus_silence_s
    lda #3
    sta PKA_SKCTL
    lda #$50                ; one POKEY: 1+2 joined at 1.79 MHz, 3 and 4 at 64 kHz
    ldx pk2
    beq mus_silence_1
    lda #0
    sta PKB_SKCTL
    ldx #7
mus_silence_t
    sta PKB,x
    dex
    bpl mus_silence_t
    lda #3
    sta PKB_SKCTL
    lda #$00                ; POKEY 2: four 8-bit channels on the 64 kHz clock
    sta PKB_AUDCTL
    lda #$78                ; POKEY 1: 1+2 and 3+4 joined, both at 1.79 MHz
mus_silence_1
    sta PKA_AUDCTL
    rts

; mus_stop: the music off, both POKEYs quiet
mus_stop
    lda #0
    sta mus_on
    jmp mus_silence

; snd_detect: is there a second POKEY at $0440, apart from the one at $0450?
; Two checks on the RANDOM registers (offset 10), which only change while a
; POKEY is out of reset (SKCTL bits 0-1 set):
;   1. POKEY 1 running, $0440's SKCTL written 0. If POKEY 1's RANDOM stops,
;      that write reached it: $0440 is POKEY 1 again (a mirror). One POKEY.
;   2. POKEY 1 held in reset, $0440's SKCTL written 3. If $044A changes, a
;      chip is there (open bus stays put). Two POKEYs.
snd_detect
    lda #0
    sta pk2
    lda #3
    sta PKA_SKCTL
    lda #0
    sta PKB_SKCTL
    jsr snd_detect_a
    bcc snd_detect_out      ; POKEY 1 stopped: a mirror
    lda #0
    sta PKA_SKCTL
    lda #3
    sta PKB_SKCTL
    jsr snd_detect_b
    bcc snd_detect_out      ; nothing at $0440
    lda #1
    sta pk2
snd_detect_out
    lda #3
    sta PKA_SKCTL
    sta PKB_SKCTL
    rts
; carry set if POKEY 1's RANDOM changes over 16 reads
snd_detect_a
    lda PKA+10
    ldx #16
snd_detect_al
    nop
    nop
    cmp PKA+10
    bne snd_detect_yes
    dex
    bne snd_detect_al
    clc
    rts
; carry set if $044A changes over 16 reads
snd_detect_b
    lda PKB+10
    ldx #16
snd_detect_bl
    nop
    nop
    cmp PKB+10
    bne snd_detect_yes
    dex
    bne snd_detect_bl
    clc
    rts
snd_detect_yes
    sec
    rts

; mus_ensure: song A, unless it's already playing (a scene after a scene
; with the same song: it goes on, not from the top)
mus_ensure
    ldx mus_on
    beq mus_play
    cmp mus_cur
    bne mus_play
    rts

; mus_play: song A
mus_play
    sta mus_cur
    tax
    lda #0
    sta mus_on              ; keep the NMI out
    sta mus_frame
    lda song_lo,x
    sta musp
    lda song_hi,x
    sta musp+1
    ldy #0
    lda (musp),y
    sta mus_speed
    ; a bar: 16 sixteenths
    sta mus_blen
    lda #0
    sta mus_blen+1
    asl mus_blen
    rol mus_blen+1
    asl mus_blen
    rol mus_blen+1
    asl mus_blen
    rol mus_blen+1
    asl mus_blen
    rol mus_blen+1
    lda mus_blen
    sta mus_bar
    lda mus_blen+1
    sta mus_bar+1
    ; the mask and the key: the game's, from the start
    lda mus_pmask
    sta mus_mask
    lda mus_ptrans
    sta mus_gtrans
    iny
    ldx #0
mus_play_v
    iny
    lda (musp),y
    sta m_ptrlo,x
    iny
    lda (musp),y
    sta m_ptrhi,x
    lda #0
    sta m_wait,x
    sta m_trans,x
    sta m_vol,x
    sta m_done,x
    sta m_arphi,x
    lda #<env_off
    sta m_envlo,x
    lda #>env_off
    sta m_envhi,x
    inx
    cpx #6
    bne mus_play_v
    jsr mus_silence
    lda #1
    sta mus_on
    rts

env_off .byte 0, $FF

; ---------------------------------------------------------------------------
snd_tick
    lda sfx_on
    beq snd_tick_nosfx
    jsr sfx_tick
snd_tick_nosfx
    lda mus_on
    bne snd_tick_go
    rts
snd_tick_go
    inc mus_frame
    ; a bar line: the game's mask and key take effect
    lda mus_bar
    bne snd_tick_b1
    dec mus_bar+1
snd_tick_b1
    dec mus_bar
    lda mus_bar
    ora mus_bar+1
    bne snd_tick_b2
    lda mus_blen
    sta mus_bar
    lda mus_blen+1
    sta mus_bar+1
    lda mus_pmask
    sta mus_mask
    lda mus_ptrans
    sta mus_gtrans
snd_tick_b2
    ldx #5
snd_tick_voice
    lda m_done,x
    beq *+5
    jmp snd_tick_next
    lda m_wait,x
    beq snd_tick_read
    dec m_wait,x
    beq *+5
    jmp snd_tick_next
snd_tick_read
    lda #16
    sta m_guard
    lda m_ptrlo,x
    sta musp
    lda m_ptrhi,x
    sta musp+1
snd_tick_cmd
    dec m_guard
    bne *+5
    jmp snd_tick_store
    ldy #0
    lda (musp),y
    bmi snd_tick_ctl
    ; a note (the melodic voices in the game's key; below the bottom, an
    ; octave up)
    clc
    adc m_trans,x
    cpx #4
    bcs snd_tick_nk
    clc
    adc mus_gtrans
    bpl snd_tick_nk
    clc
    adc #12
snd_tick_nk
    sta m_note,x
    iny
    lda (musp),y
    jsr snd_tick_setwait
    jsr snd_tick_newnote
    lda #2
    jmp snd_tick_adv_store
snd_tick_ctl
    cmp #$80
    bne snd_tick_c1
    ; rest
    iny
    lda (musp),y
    jsr snd_tick_setwait
    lda #<env_off
    sta m_envlo,x
    lda #>env_off
    sta m_envhi,x
    lda #2
    jmp snd_tick_adv_store
snd_tick_c1
    cmp #$81
    bne snd_tick_c2
    iny
    lda (musp),y
    sta m_ins,x
    lda #2
    jsr snd_tick_adv
    jmp snd_tick_cmd
snd_tick_c2
    cmp #$82
    bne snd_tick_c3
    iny
    lda (musp),y
    pha
    iny
    lda (musp),y
    sta musp+1
    pla
    sta musp
    jmp snd_tick_cmd
snd_tick_c3
    cmp #$83
    bne snd_tick_c4
    clc
    lda musp
    adc #3
    sta m_retlo,x
    lda musp+1
    adc #0
    sta m_rethi,x
    iny
    lda (musp),y
    pha
    iny
    lda (musp),y
    sta musp+1
    pla
    sta musp
    jmp snd_tick_cmd
snd_tick_c4
    cmp #$84
    bne snd_tick_c5
    lda m_retlo,x
    sta musp
    lda m_rethi,x
    sta musp+1
    jmp snd_tick_cmd
snd_tick_c5
    cmp #$85
    bne snd_tick_c6
    iny
    lda (musp),y
    sta m_trans,x
    lda #2
    jsr snd_tick_adv
    jmp snd_tick_cmd
snd_tick_c6
    ; end
    lda #1
    sta m_done,x
    lda #0
    sta m_vol,x
    lda #<env_off
    sta m_envlo,x
    lda #>env_off
    sta m_envhi,x
    jmp snd_tick_next
snd_tick_adv_store
    jsr snd_tick_adv
snd_tick_store
    lda musp
    sta m_ptrlo,x
    lda musp+1
    sta m_ptrhi,x
snd_tick_next
    dex
    bmi snd_tick_out
    jmp snd_tick_voice
snd_tick_out
    jmp mus_output

snd_tick_adv
    clc
    adc musp
    sta musp
    bcc snd_tick_a1
    inc musp+1
snd_tick_a1
    rts

; the wait: the stream holds it in frames (tools/music.py multiplies)
snd_tick_setwait
    sta m_wait,x
    ldy #1
    rts

; start the instrument's envelope and arpeggio
snd_tick_newnote
    cpx #4                  ; voices 4 and 5: drums
    bcs snd_tick_drum
    ldy m_ins,x
    lda ins_env_lo,y
    sta m_envlo,x
    lda ins_env_hi,y
    sta m_envhi,x
    lda ins_arp_lo,y
    sta m_arplo,x
    sta m_arpblo,x
    lda ins_arp_hi,y
    sta m_arphi,x
    sta m_arpbhi,x
    ldy #1
    rts
snd_tick_drum
    ldy m_note,x
    lda drum_lo,y
    sta m_envlo,x
    lda drum_hi,y
    sta m_envhi,x
    ldy #1
    rts

; ---------------------------------------------------------------------------
mus_output
    ldx #3
mus_output_v
    lda m_done,x            ; (a finished voice: silent, nothing to do)
    bne mus_output_on
    ; volume: the envelope's next value (held at $FF)
    lda m_envlo,x
    sta musq
    lda m_envhi,x
    sta musq+1
    ldy #0
    lda (musq),y
    sta m_vol,x
    iny
    lda (musq),y
    cmp #$FF
    beq mus_output_hold
    inc m_envlo,x
    bne mus_output_hold
    inc m_envhi,x
mus_output_hold
    ; arpeggio offset
    lda #0
    sta m_off,x
    lda m_arphi,x
    beq mus_output_noarp
    sta musq+1
    lda m_arplo,x
    sta musq
    ldy #0
    lda (musq),y
    cmp #$FF
    bne mus_output_ao
    lda m_arpblo,x
    sta m_arplo,x
    sta musq
    lda m_arpbhi,x
    sta m_arphi,x
    sta musq+1
    lda (musq),y
mus_output_ao
    sta m_off,x
    inc m_arplo,x
    bne mus_output_noarp
    inc m_arphi,x
mus_output_noarp
    lda mus_mask
    and voicebit,x
    bne mus_output_on
    lda #0
    sta m_vol,x
mus_output_on
    dex
    bpl mus_output_v

    ; voice 0 -> POKEY 1 ch 1+2
    lda m_note
    clc
    adc m_off
    tay
    lda f16lo,y
    sta PKA_AUDF1
    lda f16hi,y
    sta PKA_AUDF2
    lda #0
    sta PKA_AUDC1
    lda m_vol
    ora #$A0
    sta PKA_AUDC2
    lda pk2
    bne mus_output_two
    jmp mus_output_one
mus_output_two
    ; voice 1 -> POKEY 1 ch 3+4
    lda m_note+1
    clc
    adc m_off+1
    tay
    lda f16lo,y
    sta PKA_AUDF3
    lda f16hi,y
    sta PKA_AUDF4
    lda #0
    sta PKA_AUDC3
    lda m_vol+1
    ora #$A0
    sta PKA_AUDC4
    ; voice 2 -> POKEY 2 ch 1, voice 3 -> ch 2 (8 bits, 64 kHz)
    lda m_note+2
    clc
    adc m_off+2
    tay
    lda f8tab,y
    sta PKB_AUDF1
    lda m_vol+2
    ora #$A0
    sta PKB_AUDC1
    lda m_note+3
    clc
    adc m_off+3
    tay
    lda f8tab,y
    sta PKB_AUDF2
    lda m_vol+3
    ora #$A0
    sta PKB_AUDC2
    ; voices 4 and 5: drum macros (AUDC/AUDF pairs, AUDC 0 = over) on POKEY
    ; 2 channels 3 and 4 (written out: the NMI's time is tight on a planet)
    lda mus_mask
    and #16
    beq mus_od4z
    lda m_envlo+4
    sta musq
    lda m_envhi+4
    sta musq+1
    ldy #0
    lda (musq),y
    sta PKB_AUDC3
    beq mus_od4
    iny
    lda (musq),y
    sta PKB_AUDF3
    lda musq
    clc
    adc #2
    sta m_envlo+4
    bcc mus_od4
    inc m_envhi+4
    bcs mus_od4
mus_od4z
    sta PKB_AUDC3
mus_od4
    lda mus_mask
    and #32
    beq mus_od5z
    lda m_envlo+5
    sta musq
    lda m_envhi+5
    sta musq+1
    ldy #0
    lda (musq),y
    sta PKB_AUDC4
    beq mus_od5
    iny
    lda (musq),y
    sta PKB_AUDF4
    lda musq
    clc
    adc #2
    sta m_envlo+5
    bcc mus_od5
    inc m_envhi+5
    rts
mus_od5z
    sta PKB_AUDC4
mus_od5
    rts


; one POKEY: voice 1 (bass) on channel 3, 8 bits, an octave up; voice 4
; (drums) on channel 4
mus_output_one
    lda m_note+1
    clc
    adc m_off+1
    adc #12
    tay
    lda f8tab,y
    sta PKA_AUDF3
    lda m_vol+1
    ora #$A0
    sta PKA_AUDC3
    lda mus_mask
    and #16
    beq mus_o1z
    lda m_envlo+4
    sta musq
    lda m_envhi+4
    sta musq+1
    ldy #0
    lda (musq),y
    sta PKA_AUDC4
    beq mus_o1r
    iny
    lda (musq),y
    sta PKA_AUDF4
    lda musq
    clc
    adc #2
    sta m_envlo+4
    bcc mus_o1r
    inc m_envhi+4
    rts
mus_o1z
    sta PKA_AUDC4
mus_o1r
    rts

voicebit .byte 1,2,4,8,16,32

; ---------------------------------------------------------------------------
; Effects on the TIA: sfx A. Each effect: AUDC, AUDF, AUDV a frame, AUDC $FF ends.
; Channel and priority from sfx_chan / sfx_pri.
sfx
    tay
    ldx sfx_chan,y
    lda sfx_id,x
    beq sfx_take
    tax
    lda sfx_pri,x
    ldx sfx_chan,y
    cmp sfx_pri,y
    beq sfx_take
    bcs sfx_r
sfx_take
    lda #0
    sta sfx_id,x            ; (the NMI leaves the channel alone meanwhile)
    lda sfx_dlo,y
    sta sfx_lo,x
    lda sfx_dhi,y
    sta sfx_hi,x
    tya
    sta sfx_id,x
sfx_r
    rts

sfx_tick
    ldx #1
sfx_tick_c
    lda sfx_id,x
    beq sfx_tick_off
    lda sfx_lo,x
    sta musq
    lda sfx_hi,x
    sta musq+1
    ldy #0
    lda (musq),y
    cmp #$FF
    beq sfx_tick_end
    sta AUDC0,x
    iny
    lda (musq),y
    sta AUDF0,x
    iny
    lda (musq),y
    sta AUDV0,x
    clc
    lda sfx_lo,x
    adc #3
    sta sfx_lo,x
    bcc sfx_tick_n
    inc sfx_hi,x
    jmp sfx_tick_n
sfx_tick_end
    lda #0
    sta sfx_id,x
sfx_tick_off
    lda #0
    sta AUDV0,x
sfx_tick_n
    dex
    bpl sfx_tick_c
    rts

; ---------------------------------------------------------------------------
; mu_switch: play song A, unless it's already playing
mu_song   = $24FF
mu_switch
    cmp mu_song
    beq mu_sw_r
    sta mu_song
    jmp mus_play
mu_sw_r
    rts
