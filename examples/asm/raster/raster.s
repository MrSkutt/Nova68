; Raster timing: how long do my routines take?
;
; The old trick from the Atari ST and the Amiga: change the background colour before
; a routine and back after it. The palette changes on the line the picture is being
; drawn on, so each routine leaves a band down the screen as tall as the time it took.
; A frame is 1,666,666 cycles and 360 lines: one line is about 4,630 cycles.
;
;   red     clearing 64 KB with move.l
;   green   a loop as long as you like: Up and Down change it
;   blue    3000 multiplications
;   grey    printing the numbers below (the ROM draws text a pixel at a time)
;
; Without music the edges stand perfectly still: the machine runs exactly the same
; cycles every frame. Space starts the music: its player runs in the timer interrupt
; and takes its time from whatever routine it lands in, so the edges move a little.

        include "nova68.i"

COLOUR0         equ     VID+VID_PALETTE         ; colour 0: the text screen's background
KEY_SPACE       equ     $2C
KEY_DOWN        equ     $51
KEY_UP          equ     $52
STEP            equ     5000                    ; Up and Down change the loop by this much
MAX_COUNT       equ     600000

        text
start:  rom     ROM_CLS
        moveq   #2,d1
        moveq   #1,d2
        rom     ROM_LOCATE
        lea     txt_title(pc),a0
        rom     ROM_PRINT
        moveq   #2,d1
        moveq   #36,d2
        rom     ROM_LOCATE
        lea     txt_legend(pc),a0
        rom     ROM_PRINT
        lea     txt_rows(pc),a2                 ; the rows below the bands, once
        moveq   #38,d2
.rows:  moveq   #2,d1
        rom     ROM_LOCATE
        move.l  a2,a0
        rom     ROM_PRINT
.end:   tst.b   (a2)+
        bne.s   .end
        addq.w  #1,d2
        tst.b   (a2)
        bne.s   .rows
        bsr     say_music

main:   rom     ROM_WAITVBL                     ; the frame starts: the beam is on line 0

        move.l  #$FFD02828,COLOUR0              ; red
        bsr     clear
        move.w  VID+VID_BEAM,line_red

        move.l  #$FF24A848,COLOUR0              ; green
        move.l  count,d7
        bsr     busy
        move.w  VID+VID_BEAM,line_green

        move.l  #$FF3868E0,COLOUR0              ; blue
        bsr     maths
        move.w  VID+VID_BEAM,line_blue

        move.l  #$FF505860,COLOUR0              ; grey: the printing has its cost too
        bsr     show
        move.l  #$FF000000,COLOUR0              ; black: the rest of the frame is free

        bsr     keys
        bra     main

; Clears 64 KB, eight longs a round
clear:  lea     buffer,a0
        moveq   #0,d0
        move.w  #(65536/32)-1,d1
.c:     move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        dbf     d1,.c
        rts

; D7 rounds of nothing
busy:   tst.l   d7
        beq.s   .done
.spin:  subq.l  #1,d7
        bne.s   .spin
.done:  rts

; 3000 multiplications
maths:  move.w  #3000-1,d6
        moveq   #0,d4
.m:     move.w  d6,d5
        muls.w  d6,d5
        add.l   d5,d4
        dbf     d6,.m
        rts

; The lines the routines ended on, and the loop's length: only the numbers
show:   moveq   #38,d2
        move.w  line_red,d3
        bsr.s   .number
        moveq   #39,d2
        move.w  line_green,d3
        bsr.s   .number
        moveq   #40,d2
        move.w  line_blue,d3
        bsr.s   .number
        moveq   #13,d1
        moveq   #42,d2
        rom     ROM_LOCATE
        move.l  count,d1
        rom     ROM_PRINTDEC
        lea     txt_spaces(pc),a0
        rom     ROM_PRINT
        rts
.number:
        moveq   #48,d1
        rom     ROM_LOCATE
        moveq   #0,d1
        move.w  d3,d1
        rom     ROM_PRINTDEC
        lea     txt_spaces(pc),a0
        rom     ROM_PRINT
        rts

; What the music does to the edges
say_music:
        moveq   #2,d1
        moveq   #44,d2
        rom     ROM_LOCATE
        lea     txt_quiet(pc),a0
        tst.l   music_on
        beq.s   .say
        lea     txt_music(pc),a0
.say:   rom     ROM_PRINT
        rts

; Up and Down change the loop, Space turns the music on and off
keys:   move.l  INP+INP_KEY,d0
        beq.s   .done
        bpl.s   keys                            ; let go of
        and.l   #$FFFF,d0
        cmp.w   #KEY_UP,d0
        bne.s   .k1
        add.l   #STEP,count
        cmp.l   #MAX_COUNT,count
        bls.s   keys
        move.l  #MAX_COUNT,count
        bra.s   keys
.k1:    cmp.w   #KEY_DOWN,d0
        bne.s   .k2
        sub.l   #STEP,count
        bpl.s   keys
        clr.l   count
        bra.s   keys
.k2:    cmp.w   #KEY_SPACE,d0
        bne.s   keys
        not.l   music_on
        beq.s   .stop
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        bsr     say_music
        bra.s   keys
.stop:  rom     ROM_MUSICSTOP
        bsr     say_music
        bra.s   keys
.done:  rts

        data
count:      dc.l    60000
music_on:   dc.l    0
line_red:   dc.w    0
line_green: dc.w    0
line_blue:  dc.w    0

txt_title:  dc.b    "RASTER TIMING  -  each routine changes the background colour while it runs",0
txt_legend: dc.b    "Up/Down: a longer or shorter green loop    Space: music on/off",0
txt_rows:   dc.b    "Red    clearing 64 KB          ended on line",0
            dc.b    "Green  the loop                ended on line",0
            dc.b    "Blue   3000 multiplications    ended on line",0
            dc.b    " ",0
            dc.b    "The loop:            rounds",0
            dc.b    0
txt_quiet:  dc.b    "Music off: the edges stand perfectly still     ",0
txt_music:  dc.b    "Music on: its interrupt makes the edges move   ",0
txt_spaces: dc.b    "   ",0
        even
song:   incbin  "../overdrive/overdrive.n68s"

        bss
buffer: ds.b    65536
