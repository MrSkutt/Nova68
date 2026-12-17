; ════════════════════════════════════════════════════════════════════════
; Windows of other kinds: finding one, a new one
; ════════════════════════════════════════════════════════════════════════

; The window of kind D1 on the path A0 → D0 (N clear), or −1 (N set)
find_window:
        movem.l a1-a2,-(sp)
        move.l  a0,a2
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   W_KIND(a1),d1
        bne.s   .next
        movem.l a0-a1,-(sp)
        lea     W_PATH(a1),a0
        move.l  a2,a1
        jsr     same_text
        movem.l (sp)+,a0-a1
        beq.s   .found
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        bra.s   .done
.found: tst.l   d0
.done:  movem.l (sp)+,a1-a2
        rts

; A new window of kind D1 on the path A2, cascaded, not yet shown → D0 its number, A3 it (N set if none)
new_window:
        movem.l d1-d2/a0/a2,-(sp)
        bsr     free_window
        bmi.s   .done
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_FLAGS(a3)
        move.w  d1,W_KIND(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a0)+
        dbeq    d1,.copy
        clr.b   (a0)
        move.w  zcount,d1
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #80,d1
        move.w  d1,W_X(a3)
        mulu.w  #22,d2
        add.w   #MENU_H+34,d2
        move.w  d2,W_Y(a3)
        move.w  #360,W_W(a3)
        move.w  #240,W_H(a3)
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_VIEW(a3)
        clr.w   W_SORT(a3)
        clr.w   W_COUNT(a3)
        bsr     first_window
        tst.l   d0
.done:  movem.l (sp)+,d1-d2/a0/a2
        rts

; Window A3 a first window, not one of an app's later ones
first_window:
        clr.w   W_SUB(a3)
        clr.w   W_MODAL(a3)
        move.l  a3,W_MAIN(a3)
        clr.l   W_SUBTITLE(a3)
        clr.w   W_FRESH(a3)
        clr.w   W_SHUT(a3)
        rts

; Z set if the name A0 has the extension A1 (lower case, without its .)
has_ext:
        movem.l d0-d1/a0-a2,-(sp)
        sub.l   a2,a2
.end:   move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a0,a2
        bra.s   .end
.ended: move.l  a2,d0
        beq.s   .no
.cmp:   move.b  (a2)+,d0
        cmp.b   #'A',d0
        blo.s   .low
        cmp.b   #'Z',d0
        bhi.s   .low
        add.b   #32,d0
.low:   move.b  (a1)+,d1
        cmp.b   d0,d1
        bne.s   .done
        tst.b   d1
        bne.s   .cmp
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts
