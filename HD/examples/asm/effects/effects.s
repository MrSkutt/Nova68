; The sound chip's reverb and delay: a slow arpeggio on a plucked synth voice, sent
; to the global reverb and to a ping-pong delay. R, D and P turn the reverb, the
; delay and ping-pong on and off. Esc ends the program.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o effects.n68 effects.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- effects.n68

        include "nova68.i"

STEP            equ     20              ; frames between the notes (3 per second)

        text

start:
        rom     ROM_CLS
        moveq   #3,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     title,a0
        rom     ROM_PRINT
        moveq   #14,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     help,a0
        rom     ROM_PRINT

        ; Voice 0: a soft pluck, a triangle with a falling filter
        lea     AUD,a5
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a5)
        move.l  #(OSC2_MIX<<8)|(WAVE_SQUARE+1),AUD_OSC2(a5)
        move.l  #1200<<16,AUD_OSC2_PITCH(a5)     ; an octave up
        move.l  #25<<16,AUD_OSC2_MIX(a5)
        move.l  #50<<16,AUD_VOLUME(a5)
        move.l  #2<<16,AUD_ATTACK(a5)
        move.l  #600<<16,AUD_DECAY(a5)
        clr.l   AUD_SUSTAIN(a5)
        move.l  #400<<16,AUD_RELEASE(a5)
        move.l  #FILTER_LOW,AUD_FILTER(a5)
        move.l  #800<<16,AUD_CUTOFF(a5)
        move.l  #4000<<16,AUD_FENV_DEPTH(a5)
        move.l  #300<<16,AUD_FENV_DECAY(a5)

        ; The effects: a large room, and a dotted-eighth delay (450 ms at 100 bpm)
        lea     AUD+AUD_GLOBAL,a4
        move.l  #80<<16,AUD_REVERB_SIZE(a4)
        move.l  #40<<16,AUD_REVERB_DAMP(a4)
        move.l  #450<<16,AUD_DELAY_TIME(a4)
        move.l  #45<<16,AUD_DELAY_FB(a4)
        move.l  #70<<16,AUD_DELAY_LEVEL(a4)
        st      reverb
        st      delay
        st      pingpong
        bsr     apply

        moveq   #0,d7                   ; the frame
        moveq   #0,d6                   ; the note in the pattern
loop:   rom     ROM_WAITVBL
        addq.l  #1,d7

        ; A new note every STEP frames
        move.l  d7,d0
        divu.w  #STEP,d0
        swap    d0
        tst.w   d0
        bne.s   .keys
        lea     pattern,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        swap    d0                      ; semitones as 16.16
        move.l  d0,AUD_PITCH(a5)
        move.l  #1,AUD_CMD(a5)          ; key on
        addq.w  #1,d6
        and.w   #15,d6

.keys:  moveq   #0,d1
        rom     ROM_GETCHAR
        cmp.l   #27,d0
        beq.s   quit
        or.b    #$20,d0                 ; lower case
        lea     reverb,a0
        cmp.b   #'r',d0
        beq.s   .toggle
        lea     delay,a0
        cmp.b   #'d',d0
        beq.s   .toggle
        lea     pingpong,a0
        cmp.b   #'p',d0
        bne.s   loop
.toggle:
        not.b   (a0)
        bsr     apply
        bra.s   loop

quit:   move.l  #3,AUD_CMD(a5)          ; silence
        clr.l   AUD_REVERB_SEND(a5)
        clr.l   AUD_DELAY_SEND(a5)
        moveq   #0,d0
        rts

; Writes the sends and the delay mode, and shows them.
apply:  moveq   #0,d0
        tst.b   reverb
        beq.s   .rev
        move.l  #35<<16,d0
.rev:   move.l  d0,AUD_REVERB_SEND(a5)
        moveq   #0,d0
        tst.b   delay
        beq.s   .del
        move.l  #60<<16,d0
.del:   move.l  d0,AUD_DELAY_SEND(a5)
        moveq   #0,d0
        tst.b   pingpong
        beq.s   .pp
        moveq   #1,d0
.pp:    move.l  d0,AUD_DELAY_MODE(a4)

        moveq   #2,d2
        lea     reverb,a1
        lea     txt_reverb,a2
        bsr     state
        lea     delay,a1
        lea     txt_delay,a2
        bsr     state
        lea     pingpong,a1
        lea     txt_pingpong,a2
        ; falls through

; Prints the text at A2 on row D2 + 7 with "on" or "off" from the flag at A1; D2 goes up.
state:  moveq   #2,d1
        move.l  d2,-(sp)
        addq.l  #7,d2
        rom     ROM_LOCATE
        move.l  a2,a0
        rom     ROM_PRINT
        lea     txt_on,a0
        tst.b   (a1)
        bne.s   .print
        lea     txt_off,a0
.print: rom     ROM_PRINT
        move.l  (sp)+,d2
        addq.l  #1,d2
        rts

        data

title:  dc.b    10,"  Nova 68 sound effects: reverb and delay",10,10,0
help:   dc.b    "  One synth voice sends to the chip's global reverb and delay.",10,10
        dc.b    "  R reverb, D delay, P ping-pong, Esc ends the program.",0
txt_reverb:   dc.b "Reverb     ",0
txt_delay:    dc.b "Delay      ",0
txt_pingpong: dc.b "Ping-pong  ",0
txt_on:       dc.b "on ",0
txt_off:      dc.b "off",0

; A minor pentatonic arpeggio, MIDI notes
pattern:
        dc.b    57,60,64,67,69,67,64,60,62,65,69,72,74,72,69,65

        bss

reverb:   ds.b  1
delay:    ds.b  1
pingpong: ds.b  1
