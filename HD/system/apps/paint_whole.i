; paint_whole.i — Paint's picture alone on the whole screen (Cmd+F, On the Whole Screen in its menu), until a key or the
; button is pressed (whole.s). A picture is painted in 256 colours; one opened from a PNG, or from an Atari's or an
; Amiga's file, and not changed since, is shown as the file has it, in all its colours. Else it is what is painted, the
; frame shown.

        text

whole_view:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  #(PIC_MAX*4)+WHOLE_ROOM+(PIC_MAXW*4),d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,whole_block
        beq     .full
        move.l  d0,a4                           ; A4 its pixels, D4 × D5, D6 squares
        tst.w   modified
        bne     .painted
        tst.w   own_pal
        bne     .painted
        tst.b   keep
        beq     .painted
        cmp.w   #1,frames
        bne     .painted
        lea     keep,a0                         ; the file, read as load_picture does
        move.l  fbuf,a2
        move.l  a0,HOST+HOST_ARG0
        move.l  a2,HOST+HOST_ARG1
        move.l  #FILE_MAX,HOST+HOST_ARG2
        move.l  #PIC_FIT,HOST+HOST_ARG3
        move.l  #HOST_PICREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #ERR_NOT_PICTURE,d0
        bne.s   .read
        move.l  a2,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
.read:  cmp.l   #64,d0
        blt     .painted
        cmp.l   #$89504E47,(a2)                 ; (an .n68i is as it is painted)
        bne     .painted
        moveq   #0,d4
        move.w  pw,d4
        moveq   #0,d5
        move.w  ph,d5
        cmp.l   16(a2),d4                       ; (another picture by now: no)
        bne     .painted
        cmp.l   20(a2),d5
        bne.s   .painted
        moveq   #0,d6
        cmp.b   #3,25(a2)
        bne.s   .many
        moveq   #1,d6
.many:  move.l  a2,a0
        move.l  a4,a1
        move.w  #1,png_true
        bsr     png_decode
        clr.w   png_true
        tst.l   d0
        bpl.s   .show
.painted:
        moveq   #1,d6                           ; its pixels through its colours: 0 is not there
        moveq   #0,d4
        move.w  pw,d4
        moveq   #0,d5
        move.w  ph,d5
        move.l  d4,d3
        mulu.l  d5,d3
        beq.s   .free
        move.l  pic,a0
        lea     pal,a1
        move.l  a4,a2
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .clear
        move.l  (a1,d0.l*4),d0
        lsl.l   #8,d0
        st      d0
.clear: move.l  d0,(a2)+
        subq.l  #1,d3
        bne.s   .pixel
.show:  move.l  a4,a0
        move.l  a4,a1
        add.l   #PIC_MAX*4,a1
        move.l  d4,d0
        move.l  d5,d1
        move.w  d6,d2
        jsr     whole_show
.free:  move.l  whole_block,a0
        rom     ROM_MEMFREE
        clr.l   msg
        bra.s   .done
.full:  move.l  #txt_nowhole,msg
        jsr     beep
.done:  movem.l (sp)+,d1-d7/a0-a6
        jmp     redraw

        data
txt_nowhole:    dc.b    "There is no memory for that",0
txt_m_whole:    dc.b    "On the Whole Screen",9,"Cmd+F",0
                even
        bss
whole_block:    ds.l    1
        text
