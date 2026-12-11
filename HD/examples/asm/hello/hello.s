; Hello, world for Nova 68.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o hello.n68 hello.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- hello.n68

        include "nova68.i"

        text

start:
        rom     ROM_CLS
        moveq   #3,d1                   ; light blue on black
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     hello,a0
        rom     ROM_PRINT

        moveq   #14,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     info,a0
        rom     ROM_PRINT

; Count frames for 5 seconds, then back to the ROM.
loop:   rom     ROM_WAITVBL
        moveq   #2,d1
        moveq   #4,d2
        rom     ROM_LOCATE
        lea     frames,a0
        addq.l  #1,(a0)
        move.l  (a0),d1
        rom     ROM_PRINTDEC
        cmp.l   #5*60,(a0)
        blo.s   loop

        moveq   #0,d0
        rts

        data

hello:  dc.b    10,"  Hello, world from Nova 68!",10,10,0
info:   dc.b    "  Frames:",10,0

        bss

frames: ds.l    1
