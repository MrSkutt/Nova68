; Hej världen för Nova 68.
;
; Bygg:  vasmm68k_mot -Ftos -m68040 -quiet -I../../sdk -o hello.n68 hello.s
; Kör:   dotnet run --project ../../src/Nova68.Host -- hello.n68

        include "nova68.i"

        section text

start:
        rom     ROM_CLS
        moveq   #3,d1                   ; ljusblå på svart
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     hello,a0
        rom     ROM_PRINT

        moveq   #14,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     info,a0
        rom     ROM_PRINT

; Räkna bildrutor i 5 sekunder, sedan tillbaka till ROM:en.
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

        section data

hello:  dc.b    10,"  Hej världen från Nova 68!",10,10,0
info:   dc.b    "  Bildrutor:",10,0

        section bss

frames: ds.l    1
