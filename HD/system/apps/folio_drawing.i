; folio_drawing.i — Folio: Draft's drawings as pictures. One is kept as the picture of lines Draft has put in its
; file (../vector.s), among the pictures of pixels (px_tab, px_vec), and drawn anew in each size.

; The picture of lines A0 (D0 bytes, looked through) kept → D0 which of px_tab's, or −1 (N set)
vec_new:
        movem.l d1-d3/a0-a3,-(sp)
        move.l  a0,a3
        move.l  d0,d3
        move.l  d0,d1                           ; room for its bytes
        moveq   #1,d2
        jsr     px_new                          ; → D0, A1
        bmi.s   .done
        lea     px_vec,a2
        move.l  d3,(a2,d0.l*4)
        lea     px_tab,a2
        lea     (a2,d0.l*8),a2
        move.w  VH_W(a3),PXT_W(a2)
        move.w  VH_H(a3),PXT_H(a2)
        addq.l  #1,d3
        lsr.l   #1,d3
.copy:  move.w  (a3)+,(a1)+
        subq.l  #1,d3
        bne.s   .copy
.done:  movem.l (sp)+,d1-d3/a0-a3
        tst.l   d0
        rts

; Is the frame's picture A0 a drawing? D0, D1 how large it is on its own paper, in tenths of a millimetre, and Z
; clear; else they are as they were
vec_size:
        movem.l d2/a1-a2,-(sp)
        moveq   #0,d2
        cmp.l   #"PIXS",(a0)
        bne.s   .not
        move.w  PD_ID(a0),d2
        cmp.w   #MAX_PX,d2
        bhs.s   .not
        lea     px_vec,a1
        tst.l   (a1,d2.l*4)
        beq.s   .not
        lea     px_tab,a1
        move.l  PXT_PTR(a1,d2.l*8),a2
        moveq   #0,d2
        move.w  VH_UNIT(a2),d2
        moveq   #0,d0
        move.w  VH_W(a2),d0
        mulu.l  d2,d0
        divu.l  #10,d0
        moveq   #0,d1
        move.w  VH_H(a2),d1
        mulu.l  d2,d1
        divu.l  #10,d1
        moveq   #1,d2
        bra.s   .done
.not:   moveq   #0,d2
.done:  movem.l (sp)+,d2/a1-a2                  ; (the flags kept)
        rts

; The picture of lines A3 at pic_bm, pic_dw × pic_dh: on the screen its edges smoothed, on paper dots of ink only,
; black, or on a printer with colours in its own
draw_vec:
        movem.l d0-d7/a0-a6,-(sp)
        move.w  printing,vec_bold
        moveq   #0,d0
        move.w  pic_dw,d0
        moveq   #0,d1
        move.w  pic_dh,d1
        move.l  d0,d3
        mulu.l  d1,d3
        move.l  a3,a0
        move.l  pic_bm,a1
        bsr     vec_draw
        beq.s   .done
        tst.w   printing
        bne.s   .print
        bsr     vec_screen
        bra.s   .map
.print: moveq   #0,d0
        move.w  colour,d0
        bsr     vec_print
.map:   move.l  d3,d1
        bsr     vec_map
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The scrap's picture in fbuf (A0, D7 bytes) has come from Draft: the drawing copied with it there instead, D7 its
; bytes. If it cannot be read, or another has been copied after it, the pixels stay
scrap_drawing:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  d7,d0
        bsr     vec_scrap
        beq.s   .done
        move.l  d0,d3
        lea     txt_scrapdoc,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        move.l  d0,d2
        move.l  fbuf,a0
        bmi.s   .pixels
        bsr     vec_find
        beq.s   .pixels
        cmp.l   VH_STAMP(a0),d3
        bne.s   .pixels
        move.l  d2,d7
        bra.s   .done
.pixels:
        lea     txt_scrap,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts
