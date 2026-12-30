; A picture's window on the whole screen (F, or View → On the Whole Screen): the file read once more, not in NovaOS's
; 256 colours as the window has it but in all of its own, and shown by whole.s until a key or the button is pressed.
; The memory for it is some of the apps' that none of them has: nothing else runs meanwhile.

whole_picture:
        movem.l d0-d7/a0-a3,-(sp)
        jsr     front
        bmi     .done
        jsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_PICTURE,W_KIND(a3)
        bne     .done
        move.w  #1,busy
        jsr     draw_pointer
        jsr     read_file                       ; → D0 its length, into png_file
        ble     .cannot
        move.l  d0,d7
        move.l  png_file,a0
        moveq   #1,d6                           ; D6: its pixels as squares (few colours: drawn, not a photograph)
        cmp.l   #$89504E47,(a0)                 ; its size, as the file has it now: D4 × D5
        bne.s   .n68i
        move.l  16(a0),d4
        move.l  20(a0),d5
        cmp.b   #3,25(a0)
        beq.s   .size
        moveq   #0,d6
        bra.s   .size
.n68i:  cmp.l   #"N68I",(a0)
        bne     .cannot
        moveq   #0,d4
        move.w  IMG_W(a0),d4
        moveq   #0,d5
        move.w  IMG_H(a0),d5
        cmp.w   #IMGF_RGB565,IMG_FORMAT(a0)
        beq.s   .many
        cmp.w   #IMGF_RGB888,IMG_FORMAT(a0)
        bne.s   .size
.many:  moveq   #0,d6
.size:  move.l  d4,d0
        beq     .cannot
        cmp.l   #PNG_MAXW,d4
        bhi     .cannot
        tst.l   d5
        beq     .cannot
        cmp.l   #$FFFF,d5
        bhi     .cannot
        mulu.l  d5,d0
        cmp.l   #TEXT_MAX,d0
        bhi     .cannot
        lsl.l   #2,d0                           ; its pixels, and whole.s's room after them
        move.l  d0,d2
        move.l  d4,d1
        lsl.l   #2,d1
        add.l   d0,d1
        add.l   #WHOLE_ROOM+31,d1
        and.b   #$F0,d1
        jsr     pool_top                        ; → A1
        bmi.s   .cannot
        move.l  a1,a2
        move.l  d7,d0
        move.w  #1,png_true
        cmp.l   #$89504E47,(a0)
        bne.s   .planes
        jsr     png_decode
        bra.s   .read
.planes:
        jsr     n68i_decode
.read:  clr.w   png_true
        tst.l   d0
        bmi.s   .cannot
        clr.w   busy
        move.l  a2,a0
        lea     (a2,d2.l),a1
        move.l  d4,d0
        move.l  d5,d1
        move.w  d6,d2
        jsr     whole_show
        clr.w   rep_key                         ; (the F was let go while it was shown: not again)
        st      dirty
        bra.s   .done
.cannot:
        clr.w   busy
        jsr     beep
.done:  clr.w   busy
        movem.l (sp)+,d0-d7/a0-a3
        rts
