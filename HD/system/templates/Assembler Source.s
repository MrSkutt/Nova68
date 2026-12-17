; A new program: Alt+X runs it, Alt+A only builds it (in the editor on the computer F5 and
; F7). It ends after three seconds, back where it was started from.

        include "nova68.i"

        text

start:  rom     ROM_CLS
        lea     hello,a0
        rom     ROM_PRINT
        move.w  #3*60,count                     ; three seconds, then back
.wait:  rom     ROM_WAITVBL
        subq.w  #1,count
        bne.s   .wait
        moveq   #0,d0
        rts

        data

hello:  dc.b    10,"  Hello from Nova 68!",10,0

        bss

count:  ds.w    1
