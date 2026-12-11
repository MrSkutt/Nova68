; Streaming sound: bytebeat, music from a formula of the sample number t. The sound
; chip plays an 8-bit ring buffer at 8 kHz and interrupts (level 4) each time it has
; played half of it; the interrupt routine then fills the half that was just played.
; Keys 1–3 choose the formula, Esc ends the program.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o stream.n68 stream.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- stream.n68

        include "nova68.i"

RATE            equ     8000
FRAMES          equ     2048            ; two halves of 1024 samples, 128 ms each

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

        ; Fill both halves, then start the stream and its interrupt
        clr.l   t
        lea     buffer,a0
        move.w  #FRAMES-1,d1
        bsr     fill
        move.l  #stream_irq,(VEC_LEVEL4).w
        lea     AUD+AUD_GLOBAL,a0
        move.l  #buffer,AUD_STREAM_ADDR(a0)
        move.l  #FRAMES,AUD_STREAM_FRAMES(a0)
        move.l  #RATE,AUD_STREAM_RATE(a0)
        move.l  #70<<16,AUD_STREAM_VOLUME(a0)
        move.l  #STREAM_ON|STREAM_IRQ|STREAM_MONO8,AUD_STREAM_CTRL(a0)
        or.l    #1<<IRQ_STREAM,SYS+SYS_IRQ_ENABLE

loop:   rom     ROM_WAITVBL
        moveq   #0,d1
        rom     ROM_GETCHAR
        cmp.l   #27,d0                  ; Esc
        beq.s   quit
        sub.l   #'1',d0
        cmp.l   #2,d0
        bhi.s   .show
        move.w  d0,formula
.show:  moveq   #2,d1
        moveq   #7,d2
        rom     ROM_LOCATE
        lea     names,a0
        move.w  formula,d0
        mulu.w  #NAME_LEN,d0
        add.l   d0,a0
        rom     ROM_PRINT
        moveq   #2,d1
        moveq   #9,d2
        rom     ROM_LOCATE
        move.l  t,d1
        rom     ROM_PRINTDEC
        bra.s   loop

quit:   ; Stop the stream before the program's memory is given back
        and.l   #~(1<<IRQ_STREAM),SYS+SYS_IRQ_ENABLE
        clr.l   AUD+AUD_GLOBAL+AUD_STREAM_CTRL
        moveq   #0,d0
        rts

; Level 4: half the buffer has been played. Fill that half while the other one plays.
stream_irq:
        movem.l d0-d5/a0,-(sp)
        lea     buffer,a0
        move.l  AUD+AUD_GLOBAL+AUD_STREAM_CTRL,d0
        btst    #8,d0                   ; the second half plays: fill the first
        bne.s   .first
        lea     FRAMES/2(a0),a0
.first: move.w  #FRAMES/2-1,d1
        bsr     fill
        move.l  #1<<IRQ_STREAM,SYS+SYS_IRQ_PENDING
        movem.l (sp)+,d0-d5/a0
        rte

; Fills D1 + 1 samples at A0 with the current formula.
fill:   move.l  t,d0
        move.w  formula,d2
.next:  cmp.w   #1,d2
        beq.s   .two
        bhi.s   .three
        ; t * (t>>5 | t>>8)
        move.l  d0,d3
        lsr.l   #5,d3
        move.l  d0,d4
        lsr.l   #8,d4
        or.l    d4,d3
        mulu.w  d0,d3
        bra.s   .out
        ; t * ((t>>12 | t>>8) & 63 & t>>4)
.two:   move.l  d0,d3
        lsr.l   #8,d3
        lsr.l   #4,d3
        move.l  d0,d4
        lsr.l   #8,d4
        or.l    d4,d3
        and.l   #63,d3
        move.l  d0,d4
        lsr.l   #4,d4
        and.l   d4,d3
        mulu.w  d0,d3
        bra.s   .out
        ; (t>>6 | t | t>>(t>>16)) * 10 + (t>>11 & 7)
.three: move.l  d0,d3
        lsr.l   #6,d3
        or.l    d0,d3
        move.l  d0,d4
        swap    d4
        move.l  d0,d5
        lsr.l   d4,d5
        or.l    d5,d3
        mulu.w  #10,d3
        move.l  d0,d4
        lsr.l   #8,d4
        lsr.l   #3,d4
        and.l   #7,d4
        add.l   d4,d3
.out:   sub.b   #128,d3                 ; 0–255 → signed
        move.b  d3,(a0)+
        addq.l  #1,d0
        dbf     d1,.next
        move.l  d0,t
        rts

        data

title:  dc.b    10,"  Nova 68 streaming sound: bytebeat at 8 kHz",10,10,0
help:   dc.b    "  The sound chip plays a ring buffer in RAM and interrupts at each half;",10
        dc.b    "  the interrupt fills the half that was just played.",10,10
        dc.b    "  Keys 1-3 choose the formula, Esc ends the program.",0
NAME_LEN equ    48
names:  dc.b    "1: t * (t>>5 | t>>8)                           ",0
        dc.b    "2: t * ((t>>12 | t>>8) & 63 & t>>4)            ",0
        dc.b    "3: (t>>6 | t | t>>(t>>16)) * 10 + (t>>11 & 7)  ",0
        even

        bss

t:      ds.l    1
formula: ds.w   1
buffer: ds.b    FRAMES
