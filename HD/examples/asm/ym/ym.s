; The YM2149, the Atari ST's chip beside the voices, as ST music used it: a lead whose level a
; SID voice turns on and off a little faster than its note (a pulse that moves), a buzzer bass (the
; envelope's saw at the bass's pitch, its tone on with it) and a hi-hat of noise; a step every seven
; frames.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o ym.n68 ym.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- ym.n68

        include "nova68.i"

STEP_FRAMES     equ     7

        text

start:
        rom     ROM_CLS
        lea     title,a0
        rom     ROM_PRINT

        lea     AUD+AUD_YM,a5
        move.l  #$1C,7*4(a5)                    ; the tones of A and B, the noise on C
        move.l  #3,6*4(a5)                      ; the noise high: a hi-hat
        move.l  #-35<<16,AUD_YM_PAN-AUD_YM(a5)  ; A a little left, C a little right
        move.l  #35<<16,AUD_YM_PAN-AUD_YM+8(a5)

        moveq   #0,d6                           ; the step
loop:
        ; The lead (A): a note from its table, or its level falling while it is held
        moveq   #31,d0
        and.w   d6,d0
        lea     lead(pc),a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        beq.s   .hold
        bsr     period                          ; → D2
        move.l  d2,d0
        and.l   #$FF,d0
        move.l  d0,0*4(a5)
        move.l  d2,d0
        lsr.l   #8,d0
        move.l  d0,1*4(a5)
        move.l  #14,8*4(a5)
        fmove.l #125000,fp0                     ; its frequency: 2 MHz / 16 / the period …
        fdiv.l  d2,fp0
        fmul.d  #65798.144,fp0                  ; … 0.4 % faster, in 16.16: the SID voice's rate
        fmove.l fp0,AUD_YM_FX_RATE-AUD_YM(a5)
        move.l  #YMFX_SID,AUD_YM_FX-AUD_YM(a5)
        bra.s   .bass
.hold:  move.l  8*4(a5),d0
        subq.l  #2,d0
        bpl.s   .level
        moveq   #0,d0
.level: move.l  d0,8*4(a5)

.bass:  ; The bass (B), a note every two steps: its tone, and the envelope's saw at the same pitch
        btst    #0,d6
        bne.s   .hats
        move.w  d6,d0
        lsr.w   #1,d0
        and.w   #15,d0
        lea     bass(pc),a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        bsr     period
        move.l  d2,d0
        and.l   #$FF,d0
        move.l  d0,2*4(a5)
        move.l  d2,d0
        lsr.l   #8,d0
        move.l  d0,3*4(a5)
        move.l  d2,d0                           ; the envelope's period: the tone's / 16
        addq.l  #8,d0
        lsr.l   #4,d0
        move.l  d0,11*4(a5)
        clr.l   12*4(a5)
        move.l  #$10,9*4(a5)                    ; B at the envelope's level
        move.l  #8,13*4(a5)                     ; its saw, again from its start

.hats:  ; The hi-hat (C): closed, open or none
        moveq   #7,d0
        and.w   d6,d0
        lea     hats(pc),a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        beq.s   .wait0
        move.l  d1,10*4(a5)

.wait0: moveq   #STEP_FRAMES-1,d7
.wait:  rom     ROM_WAITVBL
        move.l  10*4(a5),d0                     ; the hi-hat dies away
        subq.l  #3,d0
        bpl.s   .hh
        moveq   #0,d0
.hh:    move.l  d0,10*4(a5)
        dbf     d7,.wait
        addq.w  #1,d6
        bra     loop

; D1 = a note (MIDI, 36–83) → D2 = its tone period at 2 MHz
period: lea     periods(pc),a0
        sub.w   #36,d1
        add.w   d1,d1
        moveq   #0,d2
        move.w  (a0,d1.w),d2
        rts

periods:                                        ; C2 – B5: 2 000 000 / 16 / the frequency
        dc.w    1911,1804,1703,1607,1517,1432,1351,1276,1204,1136,1073,1012
        dc.w    956,902,851,804,758,716,676,638,602,568,536,506
        dc.w    478,451,426,402,379,358,338,319,301,284,268,253
        dc.w    239,225,213,201,190,179,169,159,150,142,134,127

lead:   dc.b    69,0,72,0, 76,0,74,72, 71,0,72,74, 76,0,0,0
        dc.b    69,0,72,0, 77,0,76,74, 72,0,71,72, 69,0,0,0
bass:   dc.b    45,45,57,45, 41,41,53,41, 43,43,55,43, 40,40,52,40
hats:   dc.b    9,0,13,0, 9,9,13,0

        data

title:  dc.b    10,"  Nova 68's YM2149: a SID voice lead, a buzzer bass and a hi-hat",10
        dc.b    "  Cmd+Q quits, F12 resets.",10,0
