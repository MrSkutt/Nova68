; The sound chip: an acid bass and an arpeggio with echo, eight frames per step.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o synth.n68 synth.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- synth.n68

        include "nova68.i"

STEP_FRAMES     equ     8

        text

start:
        rom     ROM_CLS
        lea     title,a0
        rom     ROM_PRINT

        ; Voice 0: acid bass. A sawtooth through a resonant low-pass with a filter envelope.
        lea     AUD,a5
        move.l  #WAVE_SAW,AUD_WAVE(a5)
        move.l  #19<<16,AUD_VOLUME(a5)
        move.l  #1<<16,AUD_ATTACK(a5)
        clr.l   AUD_DECAY(a5)
        move.l  #100<<16,AUD_SUSTAIN(a5)
        move.l  #40<<16,AUD_RELEASE(a5)
        move.l  #FILTER_LOW,AUD_FILTER(a5)
        move.l  #260<<16,AUD_CUTOFF(a5)
        move.l  #78<<16,AUD_RESONANCE(a5)
        move.l  #2600<<16,AUD_FENV_DEPTH(a5)
        move.l  #1<<16,AUD_FENV_ATTACK(a5)
        move.l  #180<<16,AUD_FENV_DECAY(a5)

        ; Voice 1: arpeggio. A pulse wave with PWM, echo and a little vibrato after a while.
        lea     AUD+AUD_VOICE,a4
        move.l  #WAVE_PULSE,AUD_WAVE(a4)
        move.l  #12<<16,AUD_VOLUME(a4)
        move.l  #30<<16,AUD_PULSEWIDTH(a4)
        move.l  #20<<16,AUD_PWM_DEPTH(a4)
        move.l  #3<<16,AUD_PWM_RATE(a4)
        move.l  #3<<16,AUD_ATTACK(a4)
        move.l  #150<<16,AUD_DECAY(a4)
        move.l  #40<<16,AUD_SUSTAIN(a4)
        move.l  #200<<16,AUD_RELEASE(a4)
        move.l  #-40<<16,AUD_PAN(a4)
        move.l  #LFO_SINE|(LFOT_PITCH<<8)|LFO_RETRIGGER,AUD_LFO1(a4)
        move.l  #6<<16,AUD_LFO1_RATE(a4)
        move.l  #15<<16,AUD_LFO1_DEPTH(a4)
        move.l  #150<<16,AUD_LFO1_DELAY(a4)
        move.l  #200<<16,AUD_ECHO_TIME(a4)
        move.l  #45<<16,AUD_ECHO_FB(a4)
        move.l  #35<<16,AUD_ECHO_MIX(a4)

        moveq   #0,d6                   ; step
loop:
        ; Bass: one note per step from the table
        moveq   #15,d0
        and.w   d6,d0
        moveq   #0,d1
        move.b  bass(pc,d0.w),d1
        beq.s   .rest
        swap    d1
        move.l  d1,AUD_PITCH(a5)
        move.l  #CMD_KEYON,AUD_CMD(a5)
        bra.s   .arp
.rest:  move.l  #CMD_KEYOFF,AUD_CMD(a5)

.arp:   ; Arpeggio: the chord changes every 16 steps
        move.w  d6,d0
        lsr.w   #4,d0
        and.w   #3,d0
        lsl.w   #2,d0                   ; four notes per chord
        moveq   #3,d1
        and.w   d6,d1
        add.w   d1,d0
        moveq   #0,d1
        move.b  chords(pc,d0.w),d1
        swap    d1
        move.l  d1,AUD_PITCH(a4)
        move.l  #CMD_KEYON,AUD_CMD(a4)

        moveq   #STEP_FRAMES-1,d7
.wait:  rom     ROM_WAITVBL
        dbf     d7,.wait
        addq.w  #1,d6
        bra     loop

bass:   dc.b    36,36,48,36, 0,36,46,36, 36,48,36,0, 39,36,43,36
chords: dc.b    60,63,67,72, 58,62,65,70, 56,60,63,68, 55,59,62,67

        data

title:  dc.b    10,"  Nova 68 sound chip: acid bass and arpeggio with echo",10
        dc.b    "  Cmd+Q quits, F12 resets.",10,0
