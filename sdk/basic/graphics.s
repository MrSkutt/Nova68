; Nova 68 Basic – graphics and sprites. Included by runtime.s.
;
; Drawing goes to the bitmap the video chip shows (VID_BITMAP, 8 bits per pixel in
; mode 1, the ROM's text screen), in the colour from INKG. Everything is clipped to
; the screen. Sprites are the video chip's hardware sprites; rt_spr keeps what the
; registers do not: the image, the position before the handle, and the handle.
;
; An image (from the compiler): [width.w][height.w][pictures.w][0.w][pixels, picture after picture]

RT_SPR_SIZE     equ     24              ; per sprite in rt_spr
RT_SPR_IMG      equ     0               ; L  the image, 0 = none
RT_SPR_X        equ     4               ; L  16.16, before the handle
RT_SPR_Y        equ     8               ; L
RT_SPR_HX       equ     12              ; W  the handle
RT_SPR_HY       equ     14              ; W
RT_SPR_FRAME    equ     16              ; L  the picture shown
RT_ANIM_SIZE    equ     12              ; per sprite in rt_anim (SPRITE ANIM; NB_ANIM: the program uses it)
RT_ANIM_SEQ     equ     0               ; L  its steps (nb_anims), 0 = none playing
RT_ANIM_LEFT    equ     4               ; L  the step's frames still to show
RT_ANIM_STEP    equ     8               ; W  the step shown
RT_ANIM_TIMES   equ     10              ; W  times it still plays, 0 = for ever
RT_ANIM_MOST    equ     30              ; frames at most counted at once (a program long without WAIT VBL)
RT_FILL_STACK   equ     16384           ; points waiting in FILL

        text

; Called by rt_init: the ROM's text screen, single buffered.
rt_ginit:
        move.l  VID+VID_BITMAP,d0
        move.l  d0,rt_gscr
        move.l  d0,rt_front
        clr.l   rt_dbl
        moveq   #0,d0
        move.w  VID+VID_WIDTH,d0
        move.l  d0,rt_gw
        move.l  d0,rt_gstride
        move.w  VID+VID_HEIGHT,d0
        move.l  d0,rt_gh
        move.l  #15,rt_inkg
        bra     rt_cinit

; ── Screens and double buffering ──────────────────────────────────
; rt_front is the bitmap shown, rt_gscr the one drawn in. They are the same unless
; DOUBLE BUFFER is on; then WAIT VBL shows the drawn one and drawing goes on in the other.

; Free RAM for a screen: D0 = bytes → A0, on 16 bytes.
rt_palloc:
        move.l  rt_perm,d1
        add.l   #15,d1
        and.b   #$F0,d1
        move.l  d1,a0
        add.l   d0,d1
        bcs     rt_err_memory
        cmp.l   rt_heap_base,d1
        bhi     rt_err_memory
        move.l  d1,rt_perm
        rts

; SCREEN D0 = width, D1 = height: 320 × 180, 640 × 360, 1280 × 720 (16:9),
; 320 × 240 or 640 × 480 (4:3).
rt_screen:
        bsr     rt_bob_reset
        movem.l d3-d4,-(sp)
        lea     rt_modes,a0
.find:  move.w  (a0)+,d3                ; the mode
        bmi     rt_err_screen
        cmp.w   (a0)+,d0
        bne.s   .no
        cmp.w   (a0),d1
        beq.s   .found
.no:    addq.l  #2,a0
        bra.s   .find
.found:
        ext.l   d3
        move.l  d0,rt_gw
        move.l  d0,rt_gstride
        move.l  d1,rt_gh
        mulu.l  d1,d0
        move.l  d0,d4                   ; the size
        bsr     rt_palloc
        move.l  a0,rt_front
        move.l  a0,rt_gscr
        tst.l   rt_dbl
        beq.s   .single
        move.l  d4,d0
        bsr     rt_palloc
        move.l  a0,rt_gscr
.single:
        move.w  d3,VID+VID_MODE
        move.l  rt_front,VID+VID_BITMAP
        bsr     rt_cinit
        ; both buffers cleared
        move.l  rt_gscr,-(sp)
        move.l  rt_front,rt_gscr
        bsr     rt_cls
        move.l  (sp)+,rt_gscr
        bsr     rt_cls
        movem.l (sp)+,d3-d4
        rts

; DOUBLE BUFFER: D0 = 1 on, 0 off
rt_double:
        bsr     rt_bob_reset
        tst.l   d0
        beq.s   .off
        tst.l   rt_dbl
        bne.s   .done
        move.l  rt_gw,d0
        mulu.l  rt_gh,d0
        bsr     rt_palloc
        move.l  a0,rt_gscr
        move.l  #1,rt_dbl
        ; the new buffer starts as a copy of what is shown
        move.l  rt_front,a1
        bra     rt_blit_screen
.off:   tst.l   rt_dbl
        beq.s   .done
        clr.l   rt_dbl
        bsr.s   rt_show_now
.done:  rts

; Shows the buffer being drawn in (DOUBLE BUFFER OFF, the end of the program, INPUT).
rt_show:
        tst.l   rt_dbl
        beq.s   rt_show_done
rt_show_now:
        move.l  rt_gscr,d0
        move.l  d0,VID+VID_BITMAP
        move.l  d0,rt_front
        tst.l   rt_dbl
        beq.s   rt_show_done
        ; keep drawing in a copy, so that the picture shown does not change under it
        move.l  rt_front,a1
        bra     rt_blit_screen
rt_show_done:
        rts

; WAIT VBL: with double buffering, the drawn picture is shown from this frame on, and
; drawing goes on in the other buffer, which has the picture from two frames ago.
rt_waitvbl:
        if      NB_OBJECTS
        st      rt_obj_new
        endif
        tst.l   rt_bobon
        beq.s   .nobobs
        movem.l d3-d7/a3-a5,-(sp)
        bsr     rt_bob_findset
        tst.l   rt_dbl
        bne.s   .draw
        bsr     rt_bob_restore          ; one screen: last frame's bobs go first
.draw:  bsr     rt_bob_draw
        movem.l (sp)+,d3-d7/a3-a5
.nobobs:
        tst.l   rt_dbl
        beq.s   .plain
        move.l  rt_gscr,VID+VID_BITMAP
        rom     ROM_WAITVBL
        move.l  rt_front,d0
        move.l  rt_gscr,rt_front
        move.l  d0,rt_gscr
        tst.l   rt_bobon
        beq.s   .done
        movem.l d3-d7/a3-a5,-(sp)       ; two screens: the bobs drawn in this one two
        bsr     rt_bob_findset          ; frames ago go before the program draws in it
        bsr     rt_bob_restore
        movem.l (sp)+,d3-d7/a3-a5
.done:
        if      NB_ANIM
        bra     rt_anim_tick
        else
        rts
        endif
.plain: rom     ROM_WAITVBL
        if      NB_ANIM
        bra     rt_anim_tick
        else
        rts
        endif

; Copies the screen at A1 to the one being drawn in, by the blitter.
rt_blit_screen:
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  a1,BLT_SRC(a0)
        move.l  rt_gstride,BLT_SRC_STRIDE(a0)
        move.l  rt_gscr,BLT_DST(a0)
        move.l  rt_gstride,BLT_DST_STRIDE(a0)
        move.w  rt_gw+2,BLT_W(a0)
        move.w  rt_gh+2,BLT_H(a0)
        clr.w   BLT_SRC_W(a0)
        clr.w   BLT_SRC_H(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.wait:  btst    #0,BLT_CMD+3(a0)
        bne.s   .wait
        rts

; ── The text console ──────────────────────────────────────────────

rt_cinit:
        move.l  rt_gw,d0
        lsr.l   #3,d0
        move.l  d0,rt_ccols
        move.l  rt_gh,d0
        lsr.l   #3,d0
        move.l  d0,rt_crows
        clr.l   rt_ccol
        clr.l   rt_crow
        rts

; CLS: the screen in the PAPER colour, the cursor at the top left.
rt_cls: clr.l   rt_ccol
        clr.l   rt_crow
        bra     rt_clsg

; D0 = a Unicode character: printed at the cursor in INK on PAPER. 10 is a new line.
rt_putc:
        tst.l   rt_outh
        bne     rt_fputc
        cmp.l   #10,d0
        beq     rt_cnl
        cmp.l   #13,d0
        bne.s   .char
        clr.l   rt_ccol
        rts
.char:  move.l  rt_ccol,d1
        cmp.l   rt_ccols,d1
        blo.s   .fits
        move.l  d0,-(sp)
        bsr     rt_cnl                  ; past the right edge: the next line
        move.l  (sp)+,d0
.fits:  cmp.l   #255,d0
        bls.s   .known
        moveq   #'?',d0
.known: bsr     rt_cglyph               ; the glyph
        move.l  rt_crow,d1
        lsl.l   #3,d1
        mulu.l  rt_gstride,d1
        move.l  rt_ccol,d2
        lsl.l   #3,d2
        add.l   d2,d1
        move.l  rt_gscr,a0
        add.l   d1,a0
        movem.l d3-d5,-(sp)
        move.b  rt_fg+3,d3
        move.b  rt_bg+3,d4
        moveq   #7,d5
.row:   move.b  (a1)+,d0
        moveq   #7,d1
.px:    add.b   d0,d0
        bcc.s   .bg
        move.b  d3,(a0)+
        dbf     d1,.px
        bra.s   .rend
.bg:    move.b  d4,(a0)+
        dbf     d1,.px
.rend:  add.l   rt_gstride,a0
        subq.l  #8,a0
        dbf     d5,.row
        movem.l (sp)+,d3-d5
        addq.l  #1,rt_ccol
        rts

; A new line; at the bottom the text scrolls up.
rt_cnl: clr.l   rt_ccol
        addq.l  #1,rt_crow
        move.l  rt_crow,d0
        cmp.l   rt_crows,d0
        blo.s   .ok
        subq.l  #1,rt_crow
        bra.s   rt_cscroll
.ok:    rts

; Moves the text up one line (8 pixels) and clears the bottom line, by the blitter.
rt_cscroll:
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  rt_gstride,d0
        move.l  rt_gscr,a1
        move.l  a1,BLT_DST(a0)
        lsl.l   #3,d0
        add.l   d0,a1
        move.l  a1,BLT_SRC(a0)
        move.l  rt_gstride,BLT_SRC_STRIDE(a0)
        move.l  rt_gstride,BLT_DST_STRIDE(a0)
        move.w  rt_gw+2,BLT_W(a0)
        move.l  rt_gh,d0
        subq.l  #8,d0
        move.w  d0,BLT_H(a0)
        clr.w   BLT_SRC_W(a0)
        clr.w   BLT_SRC_H(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.wait:  btst    #0,BLT_CMD+3(a0)
        bne.s   .wait
        ; the bottom line in the PAPER colour
        mulu.l  rt_gstride,d0
        add.l   rt_gscr,d0
        move.l  d0,BLT_DST(a0)
        move.w  #8,BLT_H(a0)
        move.l  rt_bg,BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
.wait2: btst    #0,BLT_CMD+3(a0)
        bne.s   .wait2
        rts

; INKG D0
rt_inkg_set:
        move.l  d0,rt_inkg
        rts

; A0 = the palette from the compiler: [count.l][colours $AARRGGBB …], from colour 128 on.
rt_setpal:
        move.l  (a0)+,d0
        lea     VID+VID_PALETTE+(128*4),a1
        bra.s   .t
.l:     move.l  (a0)+,(a1)+
.t:     subq.l  #1,d0
        bpl.s   .l
        rts

; PLOT D0 = x, D1 = y
rt_plot:
        cmp.l   rt_gw,d0
        bhs.s   .out                    ; also negative
        cmp.l   rt_gh,d1
        bhs.s   .out
        move.l  rt_gscr,a0
        move.l  d1,d2
        mulu.l  rt_gstride,d2
        add.l   d2,a0
        move.b  rt_inkg+3,(a0,d0.l)
.out:   rts

; POINT(D0, D1) → D0, the colour of the pixel, −1 outside the screen
rt_point:
        cmp.l   rt_gw,d0
        bhs.s   .out
        cmp.l   rt_gh,d1
        bhs.s   .out
        move.l  rt_gscr,a0
        mulu.l  rt_gstride,d1
        add.l   d1,a0
        move.b  (a0,d0.l),d1
        moveq   #0,d0
        move.b  d1,d0
        rts
.out:   moveq   #-1,d0
        rts

; A horizontal line: D0 = x1, D1 = x2, D2 = y
rt_hline:
        cmp.l   rt_gh,d2
        bhs.s   .out
        cmp.l   d0,d1
        bge.s   .ord
        exg     d0,d1
.ord:   tst.l   d0
        bpl.s   .l
        moveq   #0,d0
.l:     cmp.l   rt_gw,d1
        blt.s   .r
        move.l  rt_gw,d1
        subq.l  #1,d1
.r:     sub.l   d0,d1                   ; the count − 1
        bmi.s   .out
        move.l  rt_gscr,a0
        mulu.l  rt_gstride,d2
        add.l   d2,a0
        add.l   d0,a0
        move.b  rt_inkg+3,d0
.f:     move.b  d0,(a0)+
        dbf     d1,.f
.out:   rts

; LINE D0 = x1, D1 = y1, D2 = x2, D3 = y2 (Bresenham)
rt_drawline:
        movem.l d3-d7,-(sp)
        move.l  d2,d4                   ; x2
        move.l  d3,d5                   ; y2
        move.l  d0,d6                   ; x
        move.l  d1,d7                   ; y
        ; dx = |x2 − x|, sx = ±1; dy = −|y2 − y|, sy = ±1
        move.l  d4,d2
        sub.l   d6,d2
        moveq   #1,d0
        tst.l   d2
        bpl.s   .dx
        neg.l   d2
        moveq   #-1,d0
.dx:    move.l  d5,d3
        sub.l   d7,d3
        moveq   #1,d1
        tst.l   d3
        bpl.s   .dy
        neg.l   d3
        moveq   #-1,d1
.dy:    neg.l   d3
        ; keep sx, sy, dx, dy on the stack: err = dx + dy
        movem.l d0-d3,-(sp)             ; 0 sx, 4 sy, 8 dx, 12 dy
        add.l   d3,d2
        move.l  d2,-(sp)                ; 0 err, 4 sx, 8 sy, 12 dx, 16 dy
.loop:  move.l  d6,d0
        move.l  d7,d1
        bsr     rt_plot
        cmp.l   d4,d6
        bne.s   .step
        cmp.l   d5,d7
        beq.s   .done
.step:  move.l  (sp),d2
        add.l   d2,d2                   ; e2
        cmp.l   16(sp),d2
        blt.s   .noy
        move.l  16(sp),d0
        add.l   d0,(sp)
        add.l   4(sp),d6
.noy:   cmp.l   12(sp),d2
        bgt.s   .loop
        move.l  12(sp),d0
        add.l   d0,(sp)
        add.l   8(sp),d7
        bra.s   .loop
.done:  lea     20(sp),sp
        movem.l (sp)+,d3-d7
        rts

; BOX D0 = x1, D1 = y1, D2 = x2, D3 = y2: the edges
rt_box: movem.l d3-d6,-(sp)
        movem.l d0-d3,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        move.l  d2,d6
        ; top and bottom
        move.l  d4,d0
        move.l  d6,d1
        move.l  d5,d2
        bsr     rt_hline
        move.l  d4,d0
        move.l  d6,d1
        move.l  12(sp),d2
        bsr     rt_hline
        ; left and right
        move.l  d4,d0
        move.l  d5,d1
        move.l  d4,d2
        move.l  12(sp),d3
        bsr     rt_drawline
        move.l  d6,d0
        move.l  d5,d1
        move.l  d6,d2
        move.l  12(sp),d3
        bsr     rt_drawline
        lea     16(sp),sp
        movem.l (sp)+,d3-d6
        rts

; BAR D0 = x1, D1 = y1, D2 = x2, D3 = y2: filled, by the blitter
rt_bar: movem.l d3-d4,-(sp)
        cmp.l   d0,d2
        bge.s   .xo
        exg     d0,d2
.xo:    cmp.l   d1,d3
        bge.s   .yo
        exg     d1,d3
.yo:    tst.l   d0
        bpl.s   .x1
        moveq   #0,d0
.x1:    tst.l   d1
        bpl.s   .y1
        moveq   #0,d1
.y1:    move.l  rt_gw,d4
        cmp.l   d4,d2
        blt.s   .x2
        move.l  d4,d2
        subq.l  #1,d2
.x2:    move.l  rt_gh,d4
        cmp.l   d4,d3
        blt.s   .y2
        move.l  d4,d3
        subq.l  #1,d3
.y2:    sub.l   d0,d2                   ; width − 1
        bmi.s   .out
        sub.l   d1,d3                   ; height − 1
        bmi.s   .out
        lea     BLT,a1
.busy:  btst    #0,BLT_CMD+3(a1)
        bne.s   .busy
        move.l  rt_gscr,a0
        mulu.l  rt_gstride,d1
        add.l   d1,a0
        add.l   d0,a0
        move.l  a0,BLT_DST(a1)
        move.l  rt_gstride,BLT_DST_STRIDE(a1)
        addq.l  #1,d2
        addq.l  #1,d3
        move.w  d2,BLT_W(a1)
        move.w  d3,BLT_H(a1)
        clr.w   BLT_FORMAT(a1)
        clr.w   BLT_FLAGS(a1)
        move.l  rt_inkg,BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
.wait:  btst    #0,BLT_CMD+3(a1)
        bne.s   .wait
.out:   movem.l (sp)+,d3-d4
        rts

; CLSG: the whole bitmap in the PAPER colour
rt_clsg:
        bsr     rt_bob_forget
        if      NB_OBJECTS
        bra     rt_obj_clear                    ; (by the blitter)
        endif
        move.l  rt_inkg,-(sp)
        move.l  rt_bg,rt_inkg
        moveq   #0,d0
        moveq   #0,d1
        move.l  rt_gw,d2
        move.l  rt_gh,d3
        move.l  d3,-(sp)
        bsr     rt_bar
        move.l  (sp)+,d3
        move.l  (sp)+,rt_inkg
        rts

; ELLIPSE (D2 ≥ 0) or a filled one (CIRCLEF): D0 = x, D1 = y, D2 = rx, D3 = ry,
; D4 = 0: the edge, 1: filled. Row by row: the half width at row dy is
; rx · √(1 − (dy / ry)²); the edge joins each row to the next so it has no gaps.
rt_ellipse:
        movem.l d3-d7/a3,-(sp)
        fmove.x fp2,-(sp)
        move.l  d0,d5                   ; cx
        move.l  d1,d6                   ; cy
        move.l  d4,a3                   ; filled?
        tst.l   d2
        bpl.s   .rx
        neg.l   d2
.rx:    tst.l   d3
        bpl.s   .ry
        neg.l   d3
.ry:    fmove.l d2,fp2                  ; rx
        move.l  d3,d7                   ; ry
        bne.s   .round
        ; flat: one line
        move.l  d5,d0
        sub.l   d2,d0
        move.l  d5,d1
        add.l   d2,d1
        move.l  d6,d2
        bsr     rt_hline
        bra     .done
.round: moveq   #0,d4                   ; dy = −ry … ry, from the top
        sub.l   d7,d4
        move.l  #-1,-(sp)               ; the previous half width (none yet)
.row:   ; w = rx · √(1 − (dy/ry)²), rounded
        fmove.l d4,fp0
        fdiv.l  d7,fp0
        fmul.x  fp0,fp0
        fneg.x  fp0,fp0
        fadd.l  #1,fp0
        ftst.x  fp0
        fbge    .pos
        fmove.l #0,fp0
.pos:   fsqrt.x fp0,fp0
        fmul.x  fp2,fp0
        fmove.l fp0,d3                  ; w
        move.l  d6,d2
        add.l   d4,d2                   ; y
        cmp.l   #0,a3
        beq.s   .edge
        move.l  d5,d0
        sub.l   d3,d0
        move.l  d5,d1
        add.l   d3,d1
        bsr     rt_hline
        bra.s   .next
.edge:  ; from the previous width to this one, on both sides
        move.l  (sp),d1
        bpl.s   .have
        move.l  d3,d1                   ; the first row
.have:  cmp.l   d3,d1
        bge.s   .wide
        move.l  d3,d1                   ; widening: from the old width + 1 out to w
        move.l  (sp),d0
        addq.l  #1,d0
        cmp.l   d1,d0
        ble.s   .span
        move.l  d1,d0
        bra.s   .span
.wide:  ; narrowing: from w out to the old width − 1 (at least w)
        move.l  d3,d0
        subq.l  #1,d1
        cmp.l   d0,d1
        bge.s   .span
        move.l  d0,d1
.span:  movem.l d0-d2,-(sp)
        neg.l   d0
        neg.l   d1
        add.l   d5,d0
        add.l   d5,d1
        bsr     rt_hline                ; the left side
        movem.l (sp)+,d0-d2
        add.l   d5,d0
        add.l   d5,d1
        bsr     rt_hline                ; the right side
.next:  move.l  d3,(sp)
        addq.l  #1,d4
        cmp.l   d7,d4
        ble     .row
        addq.l  #4,sp
.done:  fmove.x (sp)+,fp2
        movem.l (sp)+,d3-d7/a3
        rts

; FILL D0 = x, D1 = y: the area of the colour at x, y, in the INKG colour
rt_fill:
        movem.l d3-d7/a3-a5,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        bsr     rt_point
        tst.l   d0
        bmi     .done
        cmp.b   rt_inkg+3,d0
        beq     .done                   ; already that colour
        move.b  d0,d7                   ; the colour being replaced
        move.l  rt_gscr,a3
        lea     rt_fillstack,a4         ; points: x.w, y.w
        lea     rt_fillstack+(RT_FILL_STACK*4),a5
        move.w  d4,(a4)+
        move.w  d5,(a4)+
.pop:   cmp.l   #rt_fillstack,a4
        beq     .done
        move.w  -(a4),d5
        ext.l   d5
        move.w  -(a4),d4
        ext.l   d4
        ; the row's address
        move.l  d5,d0
        mulu.l  rt_gstride,d0
        lea     (a3,d0.l),a0
        cmp.b   (a0,d4.l),d7
        bne.s   .pop
        ; the span: left and right while the colour is the old one
        move.l  d4,d2
.left:  tst.l   d2
        beq.s   .lend
        cmp.b   -1(a0,d2.l),d7
        bne.s   .lend
        subq.l  #1,d2
        bra.s   .left
.lend:  move.l  d4,d3
.right: move.l  d3,d0
        addq.l  #1,d0
        cmp.l   rt_gw,d0
        bhs.s   .rend
        cmp.b   (a0,d0.l),d7
        bne.s   .rend
        move.l  d0,d3
        bra.s   .right
.rend:  ; fill d2..d3
        move.b  rt_inkg+3,d0
        move.l  d2,d1
.fl:    move.b  d0,(a0,d1.l)
        addq.l  #1,d1
        cmp.l   d3,d1
        ble.s   .fl
        ; seeds in the rows above and below: the start of each run of the old colour
        moveq   #-1,d6                  ; the row offset: −1, then +1
.rows:  move.l  d5,d1
        add.l   d6,d1
        cmp.l   rt_gh,d1
        bhs.s   .nextrow
        move.l  d1,d0
        mulu.l  rt_gstride,d0
        lea     (a3,d0.l),a1
        move.l  d2,d0
        moveq   #0,d4                   ; in a run?
.scan:  cmp.b   (a1,d0.l),d7
        bne.s   .not
        tst.l   d4
        bne.s   .cont
        moveq   #1,d4
        cmp.l   a5,a4
        bhs.s   .cont                   ; the stack is full: that part is left
        move.w  d0,(a4)+
        move.w  d1,(a4)+
        bra.s   .cont
.not:   moveq   #0,d4
.cont:  addq.l  #1,d0
        cmp.l   d3,d0
        ble.s   .scan
.nextrow:
        neg.l   d6
        bmi.s   .rows_done              ; −1 → 1 → −1: both done
        bra.s   .rows
.rows_done:
        bra     .pop
.done:  movem.l (sp)+,d3-d7/a3-a5
        rts

; TEXT D0 = x, D1 = y, A0 = the text: 8×8 characters from the ROM's font (or the font FONT
; chose), in the INKG colour, the background left as it is.
rt_text:
        tst.l   rt_font
        bne     rt_ftext
        movem.l d3-d7/a3-a4,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        bsr     rt_bytes                ; D0 bytes at A2
        move.l  d0,d6
        move.l  a2,a4
        move.l  ROM_BASE+$10,a3         ; the font: 256 × 8 bytes
.char:  subq.l  #1,d6
        bmi     .done
        ; decode one UTF-8 character into d0
        moveq   #0,d0
        move.b  (a4)+,d0
        cmp.b   #$C0,d0
        blo.s   .glyph
        moveq   #0,d1
        cmp.b   #$E0,d0
        bhs.s   .c3
        and.b   #$1F,d0
        moveq   #1,d1
        bra.s   .cc
.c3:    cmp.b   #$F0,d0
        bhs.s   .c4
        and.b   #$0F,d0
        moveq   #2,d1
        bra.s   .cc
.c4:    and.b   #$07,d0
        moveq   #3,d1
.cc:    tst.l   d6
        beq.s   .glyph
        lsl.l   #6,d0
        move.b  (a4)+,d2
        subq.l  #1,d6
        and.b   #$3F,d2
        or.b    d2,d0
        subq.l  #1,d1
        bne.s   .cc
.glyph: cmp.l   #255,d0
        bls.s   .ok
        moveq   #'?',d0
.ok:    lea     (a3,d0.l*8),a2
        moveq   #0,d7                   ; the row
.row:   move.b  (a2)+,d3
        moveq   #0,d2                   ; the column
.px:    btst    #7,d3
        beq.s   .skip
        move.l  d4,d0
        add.l   d2,d0
        move.l  d5,d1
        add.l   d7,d1
        movem.l d2/a2,-(sp)
        bsr     rt_plot
        movem.l (sp)+,d2/a2
.skip:  lsl.b   #1,d3
        addq.l  #1,d2
        cmp.l   #8,d2
        bne.s   .px
        addq.l  #1,d7
        cmp.l   #8,d7
        bne.s   .row
        addq.l  #8,d4
        bra     .char
.done:  movem.l (sp)+,d3-d7/a3-a4
        rts

; ── Fonts: FONT LOAD, FONT, and TEXT and PRINT with them ──────────
; A font is an .n68f (the editor's Graphics → Font Editor makes them; FNT_… in nova68.i), put in
; the program when it is compiled. A letter it lacks is drawn as its ?.

; FONT LOAD: D0 = the font's number (1–15), A0 = the font
rt_font_set:
        and.l   #15,d0
        lea     rt_fonts,a1
        move.l  a0,(a1,d0.l*4)
        rts

; FONT: D0 = a font's number (0: the ROM's 8 × 8) → TEXT draws with it, PRINT too if it is 8 × 8
rt_font_use:
        cmp.l   #15,d0
        bhi     rt_err_nofont
        tst.l   d0
        beq.s   .set
        lea     rt_fonts,a1
        move.l  (a1,d0.l*4),d0
        beq     rt_err_nofont
.set:   move.l  d0,rt_font
        rts

; (A4, D6 bytes left) → D0 = the next character's code point, −1 at the end; A4, D6 move on
rt_utf8_next:
        subq.l  #1,d6
        bmi.s   .end
        moveq   #0,d0
        move.b  (a4)+,d0
        cmp.b   #$C0,d0
        blo.s   .done
        movem.l d1-d2,-(sp)
        moveq   #0,d1
        cmp.b   #$E0,d0
        bhs.s   .c3
        and.b   #$1F,d0
        moveq   #1,d1
        bra.s   .cc
.c3:    cmp.b   #$F0,d0
        bhs.s   .c4
        and.b   #$0F,d0
        moveq   #2,d1
        bra.s   .cc
.c4:    and.b   #$07,d0
        moveq   #3,d1
.cc:    tst.l   d6
        beq.s   .cut
        lsl.l   #6,d0
        move.b  (a4)+,d2
        subq.l  #1,d6
        and.b   #$3F,d2
        or.b    d2,d0
        subq.l  #1,d1
        bne.s   .cc
.cut:   movem.l (sp)+,d1-d2
.done:  rts
.end:   moveq   #-1,d0
        rts

; A3 = a font, D0 = a code point → A5 = its letter's rows, D7 = its width; its ? if it lacks
; it, D7 = −1 if it has no ? either
rt_fletter:
        movem.l d0-d2,-(sp)
        moveq   #1,d2                   ; (once more, as ?)
.try:   moveq   #0,d1
        move.w  FNT_FIRST(a3),d1
        sub.l   d1,d0                   ; its index
        bmi.s   .none
        move.w  FNT_COUNT(a3),d1
        cmp.l   d1,d0
        bhs.s   .none
        moveq   #0,d7
        move.w  FNT_FIXED(a3),d7
        bne.s   .has
        move.b  FNT_WIDTHS(a3,d0.l),d7
        beq.s   .none
.has:   addq.l  #1,d1                   ; its rows: after the widths (even), so many a letter
        and.l   #$FFFE,d1
        add.l   #FNT_WIDTHS,d1
        lea     (a3,d1.l),a5
        mulu.w  FNT_H(a3),d0
        mulu.w  FNT_RB(a3),d0
        add.l   d0,a5
        movem.l (sp)+,d0-d2
        rts
.none:  moveq   #'?',d0
        dbf     d2,.try
        moveq   #-1,d7
        movem.l (sp)+,d0-d2
        rts

; D7 = a letter's width, A3 = its font → D0 = how far it moves the pen
rt_fadvance:
        moveq   #0,d0
        move.w  FNT_FIXED(a3),d0
        bne.s   .done
        move.l  d7,d0
        add.w   FNT_SPACE(a3),d0
.done:  rts

; TEXT with the font FONT chose: D0 = x, D1 = y (its letters' top), A0 = the text
rt_ftext:
        movem.l d3-d7/a3-a5,-(sp)
        move.l  d0,d4                   ; the pen
        move.l  d1,d5                   ; the letters' top
        bsr     rt_bytes                ; D0 bytes at A2
        move.l  d0,d6
        move.l  a2,a4
        move.l  rt_font,a3
.char:  bsr     rt_utf8_next
        tst.l   d0
        bmi.s   .done
        bsr     rt_fletter
        tst.l   d7
        bmi.s   .char
        moveq   #0,d3                   ; the row
.row:   moveq   #0,d2
        move.b  (a5)+,d2
        lsl.w   #8,d2
        cmp.w   #2,FNT_RB(a3)
        bne.s   .bits
        move.b  (a5)+,d2
.bits:  moveq   #0,d1                   ; the column
.col:   cmp.l   d7,d1
        bhs.s   .rowdone
        btst    #15,d2
        beq.s   .next
        movem.l d0-d2,-(sp)
        move.l  d4,d0
        add.l   d1,d0
        move.l  d5,d1
        add.l   d3,d1
        bsr     rt_plot
        movem.l (sp)+,d0-d2
.next:  add.w   d2,d2
        addq.l  #1,d1
        bra.s   .col
.rowdone:
        addq.l  #1,d3
        cmp.w   FNT_H(a3),d3
        blo.s   .row
        bsr     rt_fadvance
        add.l   d0,d4
        bra.s   .char
.done:  movem.l (sp)+,d3-d7/a3-a5
        rts

; TEXT WIDTH(A0) → D0, its width in pixels as TEXT draws it
rt_textwidth:
        movem.l d3-d7/a3-a5,-(sp)
        bsr     rt_bytes
        move.l  d0,d6
        move.l  a2,a4
        moveq   #0,d4
        move.l  rt_font,a3
.char:  bsr     rt_utf8_next
        tst.l   d0
        bmi.s   .done
        move.l  a3,d1
        bne.s   .font
        addq.l  #8,d4                   ; (the ROM's: 8 each)
        bra.s   .char
.font:  bsr     rt_fletter
        tst.l   d7
        bmi.s   .char
        bsr     rt_fadvance
        add.l   d0,d4
        bra.s   .char
.done:  move.l  d4,d0
        movem.l (sp)+,d3-d7/a3-a5
        rts

; D0 = a character (0–255) → A1 = its 8 rows for PRINT: the font FONT chose if it is 8 × 8 and
; has it, else the ROM's
rt_cglyph:
        move.l  rt_font,d1
        beq.s   .rom
        move.l  d1,a1
        cmp.w   #8,FNT_FIXED(a1)
        bne.s   .rom
        cmp.w   #8,FNT_H(a1)
        bne.s   .rom
        cmp.w   #1,FNT_RB(a1)
        bne.s   .rom
        move.l  d0,d1
        sub.w   FNT_FIRST(a1),d1
        bmi.s   .rom
        cmp.w   FNT_COUNT(a1),d1
        bhs.s   .rom
        move.l  d2,-(sp)
        moveq   #0,d2
        move.w  FNT_COUNT(a1),d2
        addq.l  #1,d2
        and.l   #$FFFE,d2
        add.l   #FNT_WIDTHS,d2
        add.l   d2,a1
        move.l  (sp)+,d2
        and.l   #$FFFF,d1
        lea     (a1,d1.l*8),a1
        rts
.rom:   move.l  ROM_BASE+$10,a1
        lea     (a1,d0.l*8),a1
        rts

; ── Sprites ───────────────────────────────────────────────────────

; D0 = the sprite → A1 = its registers, A2 = its place in rt_spr
rt_spr_regs:
        and.l   #255,d0
        move.l  d0,d1
        lsl.l   #5,d1                   ; × VID_SPRITE_SIZE (32)
        lea     VID+VID_SPRITE,a1
        add.l   d1,a1
        move.l  d0,d1
        mulu.w  #RT_SPR_SIZE,d1
        lea     rt_spr,a2
        add.l   d1,a2
        rts

; SPRITE LOAD / IMAGE: D0 = the sprite, A0 = the image, D1 = the picture.
rt_spr_image:
        move.l  d1,-(sp)
        if      NB_ANIM
        bsr     rt_anim_stop
        endif
        bsr.s   rt_spr_regs
        move.l  (sp)+,d1
        move.l  a0,RT_SPR_IMG(a2)
        move.w  (a0),SPR_W(a1)
        move.w  2(a0),SPR_H(a1)
        bra.s   rt_spr_setframe

; SPRITE FRAME: D0 = the sprite, D1 = the picture (from 0)
rt_spr_frame:
        move.l  d1,-(sp)
        if      NB_ANIM
        bsr     rt_anim_stop
        endif
        bsr.s   rt_spr_regs
        move.l  (sp)+,d1
        move.l  RT_SPR_IMG(a2),d0
        bne.s   .have
        rts
.have:  move.l  d0,a0
rt_spr_setframe:
        ; a0 = the image, a1 = registers, a2 = rt_spr, d1 = the picture
        moveq   #0,d0
        move.w  4(a0),d0                ; pictures
        tst.l   d1
        bpl.s   .lo
        moveq   #0,d1
.lo:    cmp.l   d0,d1
        blo.s   .in
        move.l  d0,d1
        subq.l  #1,d1
.in:    move.l  d1,RT_SPR_FRAME(a2)
        moveq   #0,d0
        move.w  (a0),d0
        mulu.w  2(a0),d0                ; the bytes per picture
        mulu.l  d1,d0
        lea     8(a0,d0.l),a0
        move.l  a0,SPR_IMAGE(a1)
        rts

; SPRITE POS: D0 = the sprite, FP0 = x, FP1 = y. Also turns it on.
rt_spr_pos:
        bsr.s   rt_spr_regs
        fmul.l  #65536,fp0
        fmul.l  #65536,fp1
        fmove.l fp0,d0
        fmove.l fp1,d1
        move.l  d0,RT_SPR_X(a2)
        move.l  d1,RT_SPR_Y(a2)
rt_spr_place:
        ; the registers: the position minus the handle, and on. The chip zooms and turns a sprite over about
        ; its middle, so the handle is taken from the middle as large as the zoom and turned over with it
        movem.l d2-d4,-(sp)
        move.l  RT_SPR_X(a2),d0
        move.w  RT_SPR_HX(a2),d1
        move.w  SPR_W(a1),d2
        move.l  SPR_SCALEX(a1),d3
        moveq   #SPR_FLIPX,d4
        bsr.s   .handle
        move.l  d0,SPR_X(a1)
        move.l  RT_SPR_Y(a2),d0
        move.w  RT_SPR_HY(a2),d1
        move.w  SPR_H(a1),d2
        move.l  SPR_SCALEY(a1),d3
        moveq   #SPR_FLIPY,d4
        bsr.s   .handle
        move.l  d0,SPR_Y(a1)
        movem.l (sp)+,d2-d4
        bra.s   .ctrl
        ; D0 the place (16.16), D1.W the handle, D2.W the size, D3 the zoom (16.16, 0 = 1), D4.W the flip's bit
        ; → D0 the edge: the place − (size / 2 + (handle − size / 2) × zoom, the other way when turned over)
.handle:
        swap    d1
        clr.w   d1                      ; the handle, 16.16
        and.l   #$FFFF,d2
        swap    d2
        lsr.l   #1,d2                   ; half the size, 16.16
        sub.l   d2,d1                   ; the handle from the middle
        and.w   SPR_CTRL(a1),d4
        beq.s   .way
        neg.l   d1                      ; turned over: on the other side of the middle
.way:   tst.l   d3
        beq.s   .one
        muls.l  d3,d4:d1                ; × the zoom: 16.16 × 16.16, 64 bits …
        swap    d1                      ; … of which the middle 32 are the product in 16.16
        and.l   #$FFFF,d1
        swap    d4
        clr.w   d4
        or.l    d4,d1
.one:   add.l   d2,d1
        sub.l   d1,d0
        rts
.ctrl:  move.w  SPR_CTRL(a1),d0
        btst    #0,d0
        bne.s   .on
        and.w   #SPR_FLIPX|SPR_FLIPY,d0
        or.w    #SPR_ON|(3<<SPR_PRIO),d0
        move.w  d0,SPR_CTRL(a1)
.on:    rts

; SPRITE MOVE: D0 = the sprite, FP0 = dx, FP1 = dy
rt_spr_move:
        bsr     rt_spr_regs
        fmul.l  #65536,fp0
        fmul.l  #65536,fp1
        fmove.l fp0,d0
        fmove.l fp1,d1
        add.l   d0,RT_SPR_X(a2)
        add.l   d1,RT_SPR_Y(a2)
        bra     rt_spr_place

; SPRITE HANDLE: D0 = the sprite, D1 = x, D2 = y
rt_spr_handle:
        movem.l d1-d2,-(sp)
        bsr     rt_spr_regs
        movem.l (sp)+,d1-d2
        move.w  d1,RT_SPR_HX(a2)
        move.w  d2,RT_SPR_HY(a2)
        btst    #0,SPR_CTRL+1(a1)
        bne     rt_spr_place
        rts

; SPRITE ON / OFF: D0 = the sprite, D1 = 1 on, 0 off
rt_spr_onoff:
        move.l  d1,-(sp)
        bsr     rt_spr_regs
        move.l  (sp)+,d1
        move.w  SPR_CTRL(a1),d0
        tst.l   d1
        beq.s   .off
        btst    #0,d0
        bne.s   .done
        and.w   #SPR_FLIPX|SPR_FLIPY|(3<<SPR_PRIO),d0
        bne.s   .prio
        or.w    #3<<SPR_PRIO,d0         ; the first time: in front of everything
.prio:  or.w    #SPR_ON,d0
        bra.s   .set
.off:   and.w   #~SPR_ON,d0
.set:   move.w  d0,SPR_CTRL(a1)
.done:  rts

; SPRITE ZOOM: D0 = the sprite, FP0 = percent x, FP1 = percent y. Negative mirrors.
rt_spr_zoom:
        bsr     rt_spr_regs
        move.w  SPR_CTRL(a1),d2
        and.w   #~(SPR_FLIPX|SPR_FLIPY),d2
        ftst.x  fp0
        fbge    .px
        or.w    #SPR_FLIPX,d2
        fneg.x  fp0,fp0
.px:    ftst.x  fp1
        fbge    .py
        or.w    #SPR_FLIPY,d2
        fneg.x  fp1,fp1
.py:    move.w  d2,SPR_CTRL(a1)
        fmul.d  #655.36,fp0             ; percent → 16.16
        fmul.d  #655.36,fp1
        fmove.l fp0,SPR_SCALEX(a1)
        fmove.l fp1,SPR_SCALEY(a1)
        btst    #0,SPR_CTRL+1(a1)
        bne     rt_spr_place            ; (on: its handle is where it was, at the new size)
        rts

; SPRITE ROTATE: D0 = the sprite, FP0 = degrees
rt_spr_rotate:
        bsr     rt_spr_regs
        fmul.d  #182.04444444444445,fp0 ; 65536 / 360
        fmove.l fp0,d0
        move.w  d0,SPR_ANGLE(a1)
        rts

; SPRITE ALPHA: D0 = the sprite, D1 = 0 (invisible) – 255 (solid)
rt_spr_alpha:
        move.l  d1,-(sp)
        bsr     rt_spr_regs
        move.l  (sp)+,d1
        tst.l   d1
        bpl.s   .lo
        moveq   #0,d1
.lo:    cmp.l   #255,d1
        bls.s   .hi
        move.l  #255,d1
.hi:    not.b   d1                      ; the chip counts transparency
        and.w   #255,d1
        move.w  d1,SPR_ALPHA(a1)
        rts

; SPRITE PRIORITY: D0 = the sprite, D1 = 0–3
rt_spr_priority:
        move.l  d1,-(sp)
        bsr     rt_spr_regs
        move.l  (sp)+,d1
        and.w   #3,d1
        lsl.w   #4,d1
        move.w  SPR_CTRL(a1),d0
        and.w   #~(3<<SPR_PRIO),d0
        or.w    d1,d0
        move.w  d0,SPR_CTRL(a1)
        rts

; Values of a sprite: D0 = the sprite, D1 = which (0 x, 1 y, 2 width, 3 height, 4 picture,
; 5 on). Out: FP0 for x and y, D0 for the others.
rt_spr_get:
        move.l  d1,-(sp)
        bsr     rt_spr_regs
        move.l  (sp)+,d1
        moveq   #0,d0
        tst.l   d1
        bne.s   .y
        fmove.l RT_SPR_X(a2),fp0
        fdiv.l  #65536,fp0
        rts
.y:     cmp.l   #1,d1
        bne.s   .w
        fmove.l RT_SPR_Y(a2),fp0
        fdiv.l  #65536,fp0
        rts
.w:     cmp.l   #2,d1
        bne.s   .h
        move.w  SPR_W(a1),d0
        rts
.h:     cmp.l   #3,d1
        bne.s   .f
        move.w  SPR_H(a1),d0
        rts
.f:     cmp.l   #4,d1
        bne.s   .v
        move.l  RT_SPR_FRAME(a2),d0
        rts
.v:     move.w  SPR_CTRL(a1),d0
        and.l   #1,d0
        rts

; HITBOX(D0, D1): 1 if the two sprites are on and their rectangles (with the zoom) overlap.
; HIT: D0, D1 = sprites → D0 = 1 if visible pixels of them overlap. The video chip
; tests it (VID_HIT) as it draws them: with zoom, rotation and flips.
rt_hit: and.l   #255,d0
        and.l   #255,d1
        swap    d0
        or.l    d1,d0
        move.l  d0,VID+VID_HIT
        move.l  VID+VID_HIT,d0
        rts

; HITCIRCLE: D0, D1 = sprites → D0 = 1 if their circles overlap: each around its
; picture's middle, as wide as its shorter side (with the zoom)
rt_hitcircle:
        move.l  d1,-(sp)
        lea     rt_circ,a0
        bsr.s   .circle
        movem.l (sp)+,d0                ; the second sprite (movem keeps the flags)
        bmi.s   .no
        lea     rt_circ+24,a0
        bsr.s   .circle
        bmi.s   .no
        lea     rt_circ,a0
        fmove.d (a0),fp0                ; (cx1 − cx2)²
        fsub.d  24(a0),fp0
        fmul.x  fp0,fp0
        fmove.d 8(a0),fp1               ; + (cy1 − cy2)²
        fsub.d  32(a0),fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fmove.d 16(a0),fp1              ; ≤ (r1 + r2)²
        fadd.d  40(a0),fp1
        fmul.x  fp1,fp1
        fcmp.x  fp1,fp0
        fbole   .yes
.no:    moveq   #0,d0
        rts
.yes:   moveq   #1,d0
        rts
; Sprite D0's circle → [cx.d][cy.d][r.d] at A0; N set if it is off
.circle:
        move.l  a0,-(sp)
        bsr     rt_spr_regs
        move.l  (sp)+,a0
        btst    #0,SPR_CTRL+1(a1)
        bne.s   .on
        moveq   #-1,d0
        rts
.on:    moveq   #0,d0
        move.w  SPR_W(a1),d0
        fmove.l d0,fp1
        fmove.l SPR_X(a1),fp0
        fdiv.l  #65536,fp0
        fdiv.l  #2,fp1
        fadd.x  fp1,fp0
        fmove.d fp0,(a0)                ; cx = x + w / 2
        move.w  SPR_H(a1),d0
        fmove.l d0,fp1
        fmove.l SPR_Y(a1),fp0
        fdiv.l  #65536,fp0
        fdiv.l  #2,fp1
        fadd.x  fp1,fp0
        fmove.d fp0,8(a0)
        ; the radius: the shorter of w · zoom x and h · zoom y, halved
        move.l  SPR_SCALEX(a1),d1
        bne.s   .zx
        move.l  #$10000,d1
.zx:    fmove.l d1,fp0
        move.w  SPR_W(a1),d0
        fmul.l  d0,fp0
        move.l  SPR_SCALEY(a1),d1
        bne.s   .zy
        move.l  #$10000,d1
.zy:    fmove.l d1,fp1
        move.w  SPR_H(a1),d0
        fmul.l  d0,fp1
        fcmp.x  fp1,fp0
        fbole   .min
        fmove.x fp1,fp0
.min:   fdiv.l  #131072,fp0             ; 16.16, halved
        fmove.d fp0,16(a0)
        moveq   #0,d0
        rts

; ── Sprite groups ─────────────────────────────────────────────────
; Up to RT_GROUPS groups, each [name: 16 bytes, padded with 0][a bit for each sprite: 32 bytes]

RT_GROUPS       equ     32
RT_GRP_SIZE     equ     48

; A0 = a group's name (a string), D1 = 1 to make it if it is missing → A1 = its bits, or 0
rt_grp_find:
        movem.l d3/a3,-(sp)
        move.l  d1,d3
        bsr     rt_bytes                ; D0 bytes at A2
        lea     rt_grpkey,a3
        clr.l   (a3)
        clr.l   4(a3)
        clr.l   8(a3)
        clr.l   12(a3)
        cmp.l   #15,d0
        bls.s   .len
        moveq   #15,d0                  ; longer names: the first 15 bytes count
.len:   move.l  a3,a0
        bra.s   .ct
.copy:  move.b  (a2)+,(a0)+
.ct:    subq.l  #1,d0
        bpl.s   .copy
        lea     rt_groups,a1
        moveq   #RT_GROUPS-1,d1
.find:  move.l  (a1),d0
        beq.s   .free
        cmp.l   (a3),d0
        bne.s   .next
        move.l  4(a1),d0
        cmp.l   4(a3),d0
        bne.s   .next
        move.l  8(a1),d0
        cmp.l   8(a3),d0
        bne.s   .next
        move.l  12(a1),d0
        cmp.l   12(a3),d0
        beq.s   .found
.next:  lea     RT_GRP_SIZE(a1),a1
        dbf     d1,.find
        tst.l   d3
        bne     rt_err_groups
        bra.s   .none
.free:  tst.l   d3                      ; the first free one: make it here
        beq.s   .none
        move.l  (a3),(a1)
        move.l  4(a3),4(a1)
        move.l  8(a3),8(a1)
        move.l  12(a3),12(a1)
.found: lea     16(a1),a1
        movem.l (sp)+,d3/a3
        rts
.none:  sub.l   a1,a1
        movem.l (sp)+,d3/a3
        rts

; SPRITE GROUP: D0 = the sprite, A0 = the group
rt_spr_group:
        move.l  d0,-(sp)
        moveq   #1,d1
        bsr     rt_grp_find
        move.l  (sp)+,d0
        and.l   #255,d0
        move.l  d0,d1
        lsr.l   #3,d1
        bset    d0,(a1,d1.l)            ; bit d0 mod 8 of byte d0 / 8
        rts

; SPRITE UNGROUP: D0 = the sprite, A0 = the group
rt_spr_ungroup:
        move.l  d0,-(sp)
        moveq   #0,d1
        bsr     rt_grp_find
        move.l  (sp)+,d0
        move.l  a1,d1
        beq.s   .none
        and.l   #255,d0
        move.l  d0,d1
        lsr.l   #3,d1
        bclr    d0,(a1,d1.l)
.none:  rts

; SPRITE CLEARGROUP: A0 = the group
rt_spr_cleargroup:
        moveq   #0,d1
        bsr     rt_grp_find
        move.l  a1,d1
        beq.s   .none
        moveq   #8-1,d1
.clr:   clr.l   (a1)+
        dbf     d1,.clr
.none:  rts

; HITGROUP, HITBOXGROUP, HITCIRCLEGROUP: D0 = the sprite, A0 = the group, D1 = 0 pixels,
; 1 rectangles, 2 circles → D0 = the first sprite in the group it touches, or 0
rt_hitgroup:
        movem.l d3-d5/a3,-(sp)
        move.l  d0,d3
        and.l   #255,d3
        move.l  d1,d5
        moveq   #0,d1
        bsr     rt_grp_find
        move.l  a1,d0
        beq.s   .none
        move.l  a1,a3
        moveq   #0,d4                   ; the sprite in the group
.next:  move.l  d4,d0
        lsr.l   #3,d0
        btst    d4,(a3,d0.l)
        beq.s   .skip
        cmp.l   d3,d4
        beq.s   .skip
        move.l  d3,d0
        move.l  d4,d1
        tst.l   d5
        bne.s   .box
        bsr     rt_hit
        bra.s   .test
.box:   cmp.l   #1,d5
        bne.s   .circle
        bsr     rt_hitbox
        bra.s   .test
.circle:
        bsr     rt_hitcircle
.test:  tst.l   d0
        bne.s   .hit
.skip:  addq.l  #1,d4
        cmp.l   #256,d4
        blo.s   .next
.none:  moveq   #0,d0
        bra.s   .done
.hit:   move.l  d4,d0
.done:  movem.l (sp)+,d3-d5/a3
        rts

rt_hitbox:
        movem.l d3-d7,-(sp)
        move.l  d1,d7
        bsr     .rect                   ; d3..d6 = left, top, right, bottom of sprite d0
        bmi.s   .no
        movem.l d3-d6,-(sp)
        move.l  d7,d0
        bsr     .rect
        movem.l (sp)+,d0-d2/d7          ; the first: d0 left, d1 top, d2 right, d7 bottom
        bmi.s   .no
        cmp.l   d5,d0                   ; left1 < right2
        bge.s   .no
        cmp.l   d2,d3                   ; left2 < right1
        bge.s   .no
        cmp.l   d6,d1                   ; top1 < bottom2
        bge.s   .no
        cmp.l   d7,d4                   ; top2 < bottom1
        bge.s   .no
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d3-d7
        rts
; the rectangle of sprite d0 in 16.16 → d3 left, d4 top, d5 right, d6 bottom; N set if off
.rect:  bsr     rt_spr_regs
        btst    #0,SPR_CTRL+1(a1)
        bne.s   .on
        moveq   #-1,d0
        rts
.on:    move.l  SPR_X(a1),d3
        move.l  SPR_Y(a1),d4
        moveq   #0,d0
        move.w  SPR_W(a1),d0
        move.l  SPR_SCALEX(a1),d1
        bne.s   .sx
        move.l  #$10000,d1
.sx:    mulu.l  d1,d0                   ; width · scale (16.16)
        move.l  d3,d5
        add.l   d0,d5
        moveq   #0,d0
        move.w  SPR_H(a1),d0
        move.l  SPR_SCALEY(a1),d1
        bne.s   .sy
        move.l  #$10000,d1
.sy:    mulu.l  d1,d0
        move.l  d4,d6
        add.l   d0,d6
        moveq   #0,d0
        rts

; IMAGE LOAD: D0 = the bank (0–255), A0 = the image
rt_bank_set:
        and.l   #255,d0
        lea     rt_banks,a1
        move.l  a0,(a1,d0.l*4)
        rts

; D0 = the bank → A0 = its image
rt_bank_get:
        and.l   #255,d0
        lea     rt_banks,a1
        move.l  (a1,d0.l*4),a0
        move.l  a0,d0
        beq     rt_err_nobank
        rts

        if      NB_ANIM
; SPRITE ANIM: D0 = the sprite, A0 = a tag's name (0 or empty: it stops, at the picture it shows). The tag is
; looked for among those of the sprite's picture (an Aseprite file's, nb_anims); one it plays already plays on.
rt_spr_anim:
        movem.l d2-d4/a3-a5,-(sp)
        move.l  a0,a3                   ; the name
        bsr     rt_spr_regs             ; A1 = its registers, A2 = its place in rt_spr, D0 = the sprite
        move.l  a1,a4
        move.l  a2,a5
        mulu.w  #RT_ANIM_SIZE,d0
        lea     rt_anim,a0
        add.l   d0,a0
        move.l  a0,d4                   ; its animation
        move.l  a3,a0
        bsr     rt_bytes                ; D0 = the name's length, A2 = its bytes
        tst.l   d0
        beq     .stop
        move.l  RT_SPR_IMG(a5),d1
        beq     .stop
        lea     nb_anims,a3
.find:  move.l  (a3),d2
        beq.s   .stop                   ; its picture has no such tag
        cmp.l   d1,d2
        bne.s   .next
        move.l  4(a3),a0                ; the tag's name, ending in 0
        move.l  a2,a1
        move.l  d0,d3
.cmp:   move.b  (a0)+,d2
        cmp.b   (a1)+,d2
        bne.s   .next
        subq.l  #1,d3
        bne.s   .cmp
        tst.b   (a0)
        beq.s   .found
.next:  lea     12(a3),a3
        bra.s   .find
.found: move.l  8(a3),a0                ; its steps: [steps.w][times.w], then [picture.w][frames.w] each
        move.l  d4,a3
        cmp.l   RT_ANIM_SEQ(a3),a0
        beq.s   .done                   ; playing it already: on as it is
        move.l  a0,RT_ANIM_SEQ(a3)
        clr.w   RT_ANIM_STEP(a3)
        move.w  2(a0),RT_ANIM_TIMES(a3)
        moveq   #0,d0
        move.w  6(a0),d0                ; the first step's frames …
        move.l  SYS+SYS_FRAME_COUNT,d1
        sub.l   rt_anim_seen,d1         ; … and those the next WAIT VBL counts that were before it
        cmp.l   #RT_ANIM_MOST,d1
        bls.s   .few
        moveq   #RT_ANIM_MOST,d1
.few:   add.l   d1,d0
        move.l  d0,RT_ANIM_LEFT(a3)
        moveq   #0,d1
        move.w  4(a0),d1                ; the first step's picture
        move.l  RT_SPR_IMG(a5),a0
        move.l  a4,a1
        move.l  a5,a2
        bsr     rt_spr_setframe
.done:  movem.l (sp)+,d2-d4/a3-a5
        rts
.stop:  move.l  d4,a0
        clr.l   RT_ANIM_SEQ(a0)
        bra.s   .done

; SPRITE#ANIM(D0) → D0 = 1 while the sprite plays a tag, 0 when it has played as often as it should or was stopped
rt_anim_playing:
        and.l   #255,d0
        mulu.w  #RT_ANIM_SIZE,d0
        lea     rt_anim,a0
        tst.l   RT_ANIM_SEQ(a0,d0.l)
        sne     d0
        and.l   #1,d0
        rts

; D0 = the sprite: its animation stops (SPRITE FRAME, SPRITE IMAGE and SPRITE LOAD choose its picture). D0 and D1 kept.
rt_anim_stop:
        move.l  d0,-(sp)
        and.l   #255,d0
        mulu.w  #RT_ANIM_SIZE,d0
        add.l   #rt_anim,d0
        exg     d0,a0
        clr.l   RT_ANIM_SEQ(a0)
        exg     d0,a0
        move.l  (sp)+,d0
        rts

; After each frame waited for (WAIT VBL, WAIT, the end): the sprites that play a tag move on by the frames that
; went by since the last time, each step shown as long as Aseprite showed its frame
rt_anim_tick:
        movem.l d0-d5/a0-a4,-(sp)
        move.l  SYS+SYS_FRAME_COUNT,d5
        move.l  d5,d4
        sub.l   rt_anim_seen,d4
        move.l  d5,rt_anim_seen
        tst.l   d4
        ble     .out
        cmp.l   #RT_ANIM_MOST,d4
        bls.s   .some
        moveq   #RT_ANIM_MOST,d4
.some:  lea     rt_anim,a3
        moveq   #0,d3                   ; the sprite
.each:  move.l  RT_ANIM_SEQ(a3),d0
        beq.s   .next
        move.l  d0,a4                   ; its steps
        sub.l   d4,RT_ANIM_LEFT(a3)
        bgt.s   .next
.step:  moveq   #0,d0
        move.w  RT_ANIM_STEP(a3),d0
        addq.w  #1,d0
        cmp.w   (a4),d0
        blo.s   .in
        moveq   #0,d0                   ; past the last step: from the first again …
        tst.w   RT_ANIM_TIMES(a3)
        beq.s   .in
        subq.w  #1,RT_ANIM_TIMES(a3)
        bne.s   .in
        clr.l   RT_ANIM_SEQ(a3)         ; … unless it has played as often as it should: its last picture stays
        bra.s   .next
.in:    move.w  d0,RT_ANIM_STEP(a3)
        moveq   #0,d1
        move.w  6(a4,d0.l*4),d1         ; the step's frames
        add.l   d1,RT_ANIM_LEFT(a3)
        ble.s   .step                   ; (more frames went by than it is shown)
        move.l  d3,d0
        bsr     rt_spr_regs             ; A1, A2
        move.l  RT_SPR_IMG(a2),d0
        beq.s   .next
        move.l  d0,a0
        moveq   #0,d1
        move.w  RT_ANIM_STEP(a3),d1
        move.w  4(a4,d1.l*4),d1         ; its picture
        bsr     rt_spr_setframe
.next:  lea     RT_ANIM_SIZE(a3),a3
        addq.l  #1,d3
        cmp.l   #256,d3
        blo.s   .each
.out:   movem.l (sp)+,d0-d5/a0-a4
        rts
        endif

; ── Bobs, PASTE IMAGE and GET IMAGE ─────────────────────────────
; Bobs are pictures the blitter draws into the screen at WAIT VBL; what was under them is
; kept and put back before the next frame is drawn in that screen. With double buffering
; each of the two screens has its own set of what was under the bobs.

RT_BOBS         equ     64
RT_BOB_STORE    equ     1024*1024       ; bytes for what is under the bobs, per set
RT_BS_SIZE      equ     16+RT_BOBS*12   ; a set: [screen.l][count.l][store.l][—] + records
                                        ; of [screen address.l][w.w][h.w][kept at.l]

; A0 = source, A1 = destination, D0 / D1 = their bytes per row, D2 × D3 pixels,
; D4 = BLT_MASK to skip colour 0, else 0
rt_blit8:
        move.l  a2,-(sp)
        lea     BLT,a2
.busy:  btst    #0,BLT_CMD+3(a2)
        bne.s   .busy
        move.l  a0,BLT_SRC(a2)
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.l   BLT_SRC_W(a2)           ; and BLT_SRC_H: no scaling
        clr.w   BLT_FORMAT(a2)
        move.w  d4,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
.wait:  btst    #0,BLT_CMD+3(a2)
        bne.s   .wait
        move.l  (sp)+,a2
        rts

; Clips D0 x, D1 y, D2 w, D3 h to the screen. D5 / D6 = how much was cut off at the left /
; top. D7 = −1 when nothing is left, else 0.
rt_clip:
        moveq   #0,d5
        moveq   #0,d6
        tst.l   d0
        bpl.s   .l
        sub.l   d0,d5
        add.l   d0,d2
        moveq   #0,d0
.l:     tst.l   d1
        bpl.s   .t
        sub.l   d1,d6
        add.l   d1,d3
        moveq   #0,d1
.t:     move.l  d0,d7
        add.l   d2,d7
        sub.l   rt_gw,d7
        ble.s   .r
        sub.l   d7,d2
.r:     move.l  d1,d7
        add.l   d3,d7
        sub.l   rt_gh,d7
        ble.s   .b
        sub.l   d7,d3
.b:     moveq   #-1,d7
        tst.l   d2
        ble.s   .none
        tst.l   d3
        ble.s   .none
        moveq   #0,d7
.none:  rts

; A1 = an image, D4 = the picture (from 0; outside the image gives 0).
; Out: A0 = its pixels, D2 × D3 its size. Uses D7.
rt_imgframe:
        moveq   #0,d2
        move.w  (a1),d2
        moveq   #0,d3
        move.w  2(a1),d3
        moveq   #0,d7
        move.w  4(a1),d7
        cmp.l   d7,d4
        blo.s   .in
        moveq   #0,d4
.in:    move.l  d2,d7
        mulu.l  d3,d7
        mulu.l  d4,d7
        lea     8(a1,d7.l),a0
        rts

; After rt_imgframe and rt_clip (A1 the image, A0 its pixels, D0–D3 on the screen): A0 = the
; first pixel shown, A1 = where on the screen, D0 = the picture's bytes per row.
rt_imgplace:
        moveq   #0,d7
        move.w  (a1),d7
        move.l  d7,-(sp)
        mulu.l  d6,d7
        add.l   d5,d7
        add.l   d7,a0
        mulu.l  rt_gstride,d1
        add.l   d0,d1
        move.l  rt_gscr,a1
        add.l   d1,a1
        move.l  (sp)+,d0
        rts

; PASTE IMAGE: D0 = x, D1 = y, D2 = the image bank, D3 = the picture (from 0)
rt_paste:
        movem.l d3-d7,-(sp)
        move.l  d3,d4
        movem.l d0-d1,-(sp)
        move.l  d2,d0
        bsr     rt_bank_get
        move.l  a0,a1
        bsr     rt_imgframe
        movem.l (sp)+,d0-d1
        bsr     rt_clip
        tst.l   d7
        bmi.s   .out
        bsr     rt_imgplace
        move.l  rt_gstride,d1
        moveq   #BLT_MASK,d4
        bsr     rt_blit8
.out:   movem.l (sp)+,d3-d7
        rts

; GET IMAGE: D0 = the image bank, D1 / D2 = the top left corner, D3 / D4 = the bottom right
; corner (not included). The part of the screen becomes a new image.
rt_getimg:
        movem.l d3-d7,-(sp)
        move.l  d0,-(sp)
        move.l  d1,d0
        move.l  d2,d1
        move.l  d3,d2
        sub.l   d0,d2
        move.l  d4,d3
        sub.l   d1,d3
        bsr     rt_clip
        tst.l   d7
        bmi     rt_err_getimg
        movem.l d0-d3,-(sp)
        move.l  d2,d0
        mulu.l  d3,d0
        addq.l  #8,d0
        bsr     rt_palloc
        movem.l (sp)+,d0-d3
        move.w  d2,(a0)
        move.w  d3,2(a0)
        move.w  #1,4(a0)
        clr.w   6(a0)
        move.l  a0,-(sp)
        lea     8(a0),a1
        mulu.l  rt_gstride,d1
        add.l   d0,d1
        move.l  rt_gscr,a0
        add.l   d1,a0
        move.l  rt_gstride,d0
        move.l  d2,d1
        moveq   #0,d4
        bsr     rt_blit8
        move.l  (sp)+,a0
        move.l  (sp)+,d0
        bsr     rt_bank_set
        movem.l (sp)+,d3-d7
        rts

; BOB: D0 = the bob (0–63), D1 = x, D2 = y, D3 = the image bank, D4 = the picture (from 0)
rt_bob:
        cmp.l   #RT_BOBS,d0
        bhs     rt_err_bob
        lea     rt_bobs,a2
        lsl.l   #4,d0
        add.l   d0,a2
        move.l  d1,(a2)
        move.l  d2,4(a2)
        move.l  d3,d0
        bsr     rt_bank_get
        move.l  a0,8(a2)
        move.w  d4,12(a2)
        move.w  #1,14(a2)
        move.l  #1,rt_bobon
        rts

; BOB OFF: D0 = the bob, or −1 for all of them
rt_bob_off:
        lea     rt_bobs,a0
        tst.l   d0
        bmi.s   .all
        cmp.l   #RT_BOBS,d0
        bhs     rt_err_bob
        lsl.l   #4,d0
        clr.w   14(a0,d0.l)
        rts
.all:   move.w  #RT_BOBS-1,d0
.l:     clr.w   14(a0)
        lea     16(a0),a0
        dbra    d0,.l
        rts

; What is under the bobs is forgotten for the screen being drawn (CLS: it is cleared anyway)
rt_bob_forget:
        movem.l d0/a0,-(sp)
        lea     rt_bobsets,a0
        move.l  rt_gscr,d0
        cmp.l   (a0),d0
        bne.s   .b
        clr.l   4(a0)
.b:     cmp.l   RT_BS_SIZE(a0),d0
        bne.s   .c
        clr.l   RT_BS_SIZE+4(a0)
.c:     movem.l (sp)+,d0/a0
        rts

; ... and for both screens (SCREEN, DOUBLE BUFFER: they are new)
rt_bob_reset:
        clr.l   rt_bobsets
        clr.l   rt_bobsets+4
        clr.l   rt_bobsets+RT_BS_SIZE
        clr.l   rt_bobsets+RT_BS_SIZE+4
        rts

; A3 = the set of the screen being drawn
rt_bob_findset:
        lea     rt_bobsets,a3
        move.l  rt_gscr,d0
        cmp.l   (a3),d0
        beq.s   .ok
        lea     RT_BS_SIZE(a3),a3
        cmp.l   (a3),d0
        beq.s   .ok
        ; a screen without a set: the second if the first belongs to the screen shown
        move.l  rt_front,d1
        cmp.l   -RT_BS_SIZE(a3),d1
        bne.s   .first
        tst.l   rt_dbl
        bne.s   .take
.first: lea     -RT_BS_SIZE(a3),a3
.take:  move.l  d0,(a3)
        clr.l   4(a3)
.ok:    tst.l   8(a3)
        bne.s   .have
        move.l  #RT_BOB_STORE,d0
        bsr     rt_palloc
        move.l  a0,8(a3)
.have:  rts

; Puts back what was under the bobs of the set A3, the last one first
rt_bob_restore:
        move.l  4(a3),d6
        beq.s   .done
        move.l  d6,d0
        mulu.l  #12,d0
        lea     16(a3,d0.l),a4
.loop:  lea     -12(a4),a4
        move.l  8(a4),a0
        move.l  (a4),a1
        moveq   #0,d2
        move.w  4(a4),d2
        moveq   #0,d3
        move.w  6(a4),d3
        move.l  d2,d0
        move.l  rt_gstride,d1
        moveq   #0,d4
        bsr     rt_blit8
        subq.l  #1,d6
        bne.s   .loop
        clr.l   4(a3)
.done:  rts

; Draws the bobs that are on into the screen, keeping what is under them in the set A3
rt_bob_draw:
        move.l  8(a3),a5
        lea     rt_bobs,a4
        move.w  #RT_BOBS-1,-(sp)
.next:  tst.w   14(a4)
        beq     .skip
        move.l  8(a4),a1
        moveq   #0,d4
        move.w  12(a4),d4
        bsr     rt_imgframe
        move.l  (a4),d0
        move.l  4(a4),d1
        bsr     rt_clip
        tst.l   d7
        bmi.s   .skip
        bsr     rt_imgplace
        move.l  d0,-(sp)                ; the picture's bytes per row
        ; room left in the store?
        move.l  d2,d0
        mulu.l  d3,d0
        add.l   a5,d0
        move.l  8(a3),d1
        add.l   #RT_BOB_STORE,d1
        cmp.l   d1,d0
        bhi.s   .full
        move.l  4(a3),d0
        mulu.l  #12,d0
        lea     16(a3,d0.l),a2
        move.l  a1,(a2)
        move.w  d2,4(a2)
        move.w  d3,6(a2)
        move.l  a5,8(a2)
        addq.l  #1,4(a3)
        movem.l a0-a1,-(sp)
        move.l  a1,a0                   ; keep what is under it
        move.l  a5,a1
        move.l  rt_gstride,d0
        move.l  d2,d1
        moveq   #0,d4
        bsr     rt_blit8
        move.l  d2,d0
        mulu.l  d3,d0
        add.l   d0,a5
        movem.l (sp)+,a0-a1
        move.l  (sp)+,d0
        move.l  rt_gstride,d1
        moveq   #BLT_MASK,d4
        bsr     rt_blit8
        bra.s   .skip
.full:  addq.l  #4,sp
.skip:  lea     16(a4),a4
        subq.w  #1,(sp)
        bpl     .next
        addq.l  #2,sp
        rts

; ── Sound effects and samples ─────────────────────────────────────
; PLAY LASER and SAM PLAY / LOOP use voices 24–31 in turn, so up to 8 sound at once;
; songs use the voices from 0.

RT_SFX_FIRST    equ     24

; A0 = a sound from the compiler: [frames.l][rate.l][16-bit samples …]. D0 = 1 to loop it.
rt_sfx_play:
        move.l  rt_sfxnext,d1
        addq.l  #1,d1
        and.l   #7,d1
        move.l  d1,rt_sfxnext
        lea     rt_sfxsound,a2
        move.l  a0,(a2,d1.l*4)          ; which sound the voice plays, for SAM STOP
        add.l   #RT_SFX_FIRST,d1
        lsl.l   #8,d1                   ; × AUD_VOICE
        lea     AUD,a1
        add.l   d1,a1
        move.l  #CMD_CUT,AUD_CMD(a1)
        move.l  #100<<16,AUD_VOLUME(a1)
        tst.l   rt_sfxvolset
        beq.s   .vol
        move.l  rt_sfxvol,AUD_VOLUME(a1)        ; TRACK SFX VOLUME
.vol:
        clr.l   AUD_PAN(a1)
        clr.l   AUD_ATTACK(a1)
        clr.l   AUD_DECAY(a1)
        move.l  #100<<16,AUD_SUSTAIN(a1)
        move.l  #5<<16,AUD_RELEASE(a1)
        move.l  #60<<16,AUD_PITCH(a1)
        move.l  #60<<16,AUD_SMP_NOTE(a1)
        move.l  #2,AUD_SMP_FORMAT(a1)
        move.l  4(a0),AUD_SMP_RATE(a1)
        move.l  (a0),d1
        move.l  d1,AUD_SMP_LENGTH(a1)
        clr.l   AUD_LOOP_START(a1)
        tst.l   d0
        bne.s   .loop
        moveq   #0,d1                   ; the end at the start: no loop
.loop:  move.l  d1,AUD_LOOP_END(a1)
        lea     8(a0),a0
        move.l  a0,AUD_SMP_ADDR(a1)
        move.l  #CMD_KEYON,AUD_CMD(a1)
        rts

; SAM STOP: A0 = the sound, or 0 for all of them
rt_sfx_stop:
        lea     rt_sfxsound,a2
        lea     AUD+(RT_SFX_FIRST*AUD_VOICE),a1
        moveq   #7,d1
.l:     move.l  a0,d0
        beq.s   .cut
        cmp.l   (a2),d0
        bne.s   .n
.cut:   move.l  #CMD_CUT,AUD_CMD(a1)
        clr.l   (a2)
.n:     addq.l  #4,a2
        lea     AUD_VOICE(a1),a1
        dbra    d1,.l
        rts

; SAY A0: the words of a string spoken by the host into one of two buffers in the free RAM
; (taken the first time), and played as a sound; the sound that buffer held is stopped.
RT_SAY_ROOM     equ     512*1024        ; a buffer: almost 12 s of speech

rt_say: move.l  a0,d0
        beq     .none                   ; "": nothing
        tst.l   4(a0)
        beq     .none
        move.l  a0,-(sp)
        tst.l   rt_saybuf
        bne.s   .have
        move.l  rt_perm,d0
        move.l  d0,d1
        add.l   #2*RT_SAY_ROOM,d1
        bcs     rt_err_memory
        cmp.l   rt_heap_base,d1
        bhi     rt_err_memory
        move.l  d1,rt_perm
        move.l  d0,rt_saybuf
.have:  eor.l   #1,rt_sayturn
        move.l  rt_saybuf,a0
        tst.l   rt_sayturn
        beq.s   .buf
        add.l   #RT_SAY_ROOM,a0
.buf:   move.l  a0,-(sp)
        bsr     rt_sfx_stop             ; what played from it
        move.l  (sp)+,a1
        move.l  (sp)+,a0
        lea     rt_saytalk,a2
        move.l  4(a0),SPK_LENGTH(a2)
        addq.l  #8,a0
        move.l  a0,SPK_TEXT(a2)
        move.l  a2,HOST+HOST_ARG0
        move.l  a1,HOST+HOST_ARG1
        move.l  #RT_SAY_ROOM,HOST+HOST_ARG2
        move.l  #HOST_SAY,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .none                   ; nothing to say (or an error)
        move.l  a1,a0
        moveq   #0,d0
        bra     rt_sfx_play
.none:  rts

; SAY VOICE "Eleanor": the modern voice for the next SAY, fetched by the host meanwhile
rt_say_modern:
        lea     rt_saytalk,a2
        clr.l   SPK_LENGTH(a2)
        move.l  #SPK_ELEANOR,SPK_VOICE(a2)
        move.l  a2,HOST+HOST_ARG0
        move.l  #HOST_SAY,HOST+HOST_CMD
        rts

; ── Tile layers ───────────────────────────────────────────────────
; Basic's layer 1 is the chip's tile layer 1 (behind), layer 2 its layer 0 (in front);
; layer 0 is the bitmap. A Basic tile (8–64 pixels) is made of k × k hardware tiles of
; 8 or 16 pixels; hardware tile 0 is empty, and Basic tile n starts at 1 + n · k · k.
; A tileset from the compiler: [cell.w][hardware size.w][k.w][count.w][hardware tiles…]

RT_TL_SIZE      equ     32              ; per layer in rt_tl
RT_TL_MAP       equ     0               ; L  the Basic map: one word per cell, −1 = empty
RT_TL_W         equ     4               ; L  in cells
RT_TL_H         equ     8               ; L
RT_TL_SET       equ     12              ; L  the tileset
RT_TL_HW        equ     16              ; L  the hardware map
RT_TL_HWSIZE    equ     20              ; L  its size in bytes (to reuse it)

; D0 = the Basic layer → A1 = the chip's layer registers, A2 = its place in rt_tl
rt_tl_regs:
        cmp.l   #1,d0
        beq.s   .ok
        cmp.l   #2,d0
        bne     rt_err_layer
.ok:    lea     rt_tl,a2
        lea     VID+VID_TILE,a1
        cmp.l   #2,d0
        beq.s   .front
        lea     RT_TL_SIZE(a2),a2
        lea     VID_TILE_SIZE(a1),a1
.front: rts

; SCREEN SELECT D0
rt_tl_select:
        move.l  d0,-(sp)
        tst.l   d0
        beq.s   .ok
        bsr.s   rt_tl_regs
.ok:    move.l  (sp)+,rt_tlcur
        rts

; SCREEN ON / OFF: D0 = the layer, D1 = 1 on, 0 off
rt_layer_onoff:
        tst.l   d0
        bne.s   .tiles
        move.w  VID+VID_CTRL,d0
        and.w   #~VID_CTRL_BITMAP,d0
        tst.l   d1
        beq.s   .bm
        or.w    #VID_CTRL_BITMAP,d0
.bm:    move.w  d0,VID+VID_CTRL
        rts
.tiles: move.l  d1,-(sp)
        bsr.s   rt_tl_regs
        move.l  (sp)+,d1
        move.w  TL_CTRL(a1),d0
        and.w   #~TL_ON,d0
        tst.l   d1
        beq.s   .set
        or.w    #TL_ON,d0
.set:   move.w  d0,TL_CTRL(a1)
        rts

; TILE LOAD: A0 = the tileset, for the selected layer
rt_tl_load:
        move.l  a0,-(sp)
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        move.l  (sp)+,a0
        move.l  a0,RT_TL_SET(a2)
        lea     8(a0),a0
        move.l  a0,TL_TILES(a1)
        bra     rt_tl_build

; TILE MAP: D0 = width, D1 = height in cells, for the selected layer
rt_tl_map:
        movem.l d0-d1,-(sp)
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        movem.l (sp)+,d0-d1
        move.l  d0,RT_TL_W(a2)
        move.l  d1,RT_TL_H(a2)
        mulu.l  d1,d0
        add.l   d0,d0
        move.l  a2,-(sp)
        move.l  d0,-(sp)
        bsr     rt_palloc
        move.l  (sp)+,d0
        move.l  (sp)+,a2
        move.l  a0,RT_TL_MAP(a2)
.fill:  move.w  #-1,(a0)+               ; every cell empty
        subq.l  #2,d0
        bne.s   .fill
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        ; fall through

; Makes the hardware map from the Basic map, once both the map and the tileset are there.
; A1 = the layer's registers, A2 = rt_tl.
rt_tl_build:
        movem.l d3-d7/a3-a4,-(sp)
        tst.l   RT_TL_MAP(a2)
        beq     .done
        move.l  RT_TL_SET(a2),d0
        beq     .done
        move.l  d0,a3
        moveq   #0,d7
        move.w  4(a3),d7                ; k
        move.l  RT_TL_W(a2),d3
        mulu.l  d7,d3                   ; the hardware width
        move.l  RT_TL_H(a2),d4
        mulu.l  d7,d4
        cmp.l   #256,d3
        bhi     rt_err_mapsize
        cmp.l   #256,d4
        bhi     rt_err_mapsize
        move.l  d3,d0
        mulu.l  d4,d0
        add.l   d0,d0
        cmp.l   RT_TL_HWSIZE(a2),d0
        bls.s   .reuse
        move.l  d0,RT_TL_HWSIZE(a2)
        movem.l a1-a2,-(sp)
        bsr     rt_palloc
        movem.l (sp)+,a1-a2
        move.l  a0,RT_TL_HW(a2)
.reuse: move.w  d3,TL_MAPW(a1)
        move.w  d4,TL_MAPH(a1)
        move.l  RT_TL_HW(a2),TL_MAP(a1)
        move.w  TL_CTRL(a1),d0
        and.w   #TL_ON,d0
        cmp.w   #16,2(a3)
        bne.s   .size8
        or.w    #TL_16,d0
.size8: move.w  d0,TL_CTRL(a1)
        ; every cell
        moveq   #0,d6                   ; y
.row:   cmp.l   RT_TL_H(a2),d6
        bhs.s   .done
        moveq   #0,d5                   ; x
.cell:  cmp.l   RT_TL_W(a2),d5
        bhs.s   .nextrow
        move.l  RT_TL_W(a2),d0
        mulu.l  d6,d0
        add.l   d5,d0
        move.l  RT_TL_MAP(a2),a0
        move.w  (a0,d0.l*2),d2
        ext.l   d2
        move.l  d5,d0
        move.l  d6,d1
        bsr.s   rt_tl_put
        addq.l  #1,d5
        bra.s   .cell
.nextrow:
        addq.l  #1,d6
        bra.s   .row
.done:  movem.l (sp)+,d3-d7/a3-a4
        rts

; Writes Basic tile D2 (−1 empty) to cell D0, D1 in the hardware map. A2 = rt_tl.
; With NB_FLIPS (a map from Tiled with tiles turned over) the tile may have MAP_FLIPX and MAP_FLIPY
; in it: its k x k hardware tiles are then each turned over and put the other way round.
rt_tl_put:
        if NB_FLIPS
        tst.l   d2
        bmi.s   .plain
        move.l  d2,-(sp)
        and.l   #MAP_FLIPX|MAP_FLIPY,(sp)
        bne     rt_tl_turned
        addq.l  #4,sp
.plain:
        endif
        movem.l d3-d7,-(sp)
        move.l  RT_TL_HW(a2),d3
        beq.s   .done
        move.l  RT_TL_SET(a2),a0
        moveq   #0,d7
        move.w  4(a0),d7                ; k
        move.l  RT_TL_W(a2),d3
        mulu.l  d7,d3                   ; hardware map width
        moveq   #0,d4                   ; the first hardware tile, 0 = empty
        tst.l   d2
        bmi.s   .first
        move.l  d7,d4
        mulu.l  d7,d4
        mulu.l  d2,d4
        addq.l  #1,d4
.first: mulu.l  d7,d0                   ; the cell's hardware x, y
        mulu.l  d7,d1
        moveq   #0,d6                   ; j
.j:     cmp.l   d7,d6
        bhs.s   .done
        move.l  d1,a1
        add.l   d6,a1
        move.l  a1,d2
        mulu.l  d3,d2
        add.l   d0,d2                   ; the entry of (x, y + j)
        add.l   d2,d2
        move.l  RT_TL_HW(a2),a1
        add.l   d2,a1
        moveq   #0,d5                   ; i
.i:     move.w  d4,(a1)+
        tst.l   d4
        beq.s   .empty
        addq.l  #1,d4
.empty: addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .i
        addq.l  #1,d6
        bra.s   .j
.done:  movem.l (sp)+,d3-d7
        rts

        if NB_FLIPS
; rt_tl_put's tile turned over: (SP) = its MAP_FLIPX | MAP_FLIPY, taken off
rt_tl_turned:
        and.l   #$FFF,d2
        movem.l d3-d7/a3,-(sp)
        move.l  24(sp),a3               ; the turning
        move.l  RT_TL_SET(a2),a0
        moveq   #0,d7
        move.w  4(a0),d7                ; k
        move.l  RT_TL_W(a2),d3
        mulu.l  d7,d3                   ; hardware map width
        move.l  d7,d4
        mulu.l  d7,d4
        mulu.l  d2,d4
        addq.l  #1,d4                   ; its first hardware tile
        mulu.l  d7,d0                   ; the cell's hardware x, y
        mulu.l  d7,d1
        moveq   #0,d6                   ; j
.j:     cmp.l   d7,d6
        bhs.s   .done
        move.l  d1,a1
        add.l   d6,a1
        move.l  a1,d2
        mulu.l  d3,d2
        add.l   d0,d2                   ; the entry of (x, y + j)
        add.l   d2,d2
        move.l  RT_TL_HW(a2),a1
        add.l   d2,a1
        moveq   #0,d5                   ; i
.i:     move.l  d6,a0                   ; the part's row: j, or k − 1 − j turned over top to bottom
        move.l  a3,d2
        and.w   #MAP_FLIPY,d2
        beq.s   .rows
        move.l  d7,a0
        subq.l  #1,a0
        sub.l   d6,a0
.rows:  move.l  a0,d2
        mulu.l  d7,d2
        move.l  d2,a0
        move.l  a3,d2                   ; its column: i, or k − 1 − i
        and.w   #MAP_FLIPX,d2
        beq.s   .cols
        move.l  d7,d2
        subq.l  #1,d2
        sub.l   d5,d2
        bra.s   .col
.cols:  move.l  d5,d2
.col:   add.l   a0,d2
        add.l   d4,d2
        move.l  a3,a0
        exg     a0,d5                   ; (or the turning in: d5 lent for it)
        or.l    d5,d2
        exg     a0,d5
        move.w  d2,(a1)+
        addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .i
        addq.l  #1,d6
        bra.s   .j
.done:  movem.l (sp)+,d3-d7/a3
        addq.l  #4,sp
        rts
        endif

; MAP LOAD: A0 = [width.l][height.l][cells .w …] from the compiler, into the selected layer.
rt_map_load:
        move.l  a3,-(sp)
        move.l  a0,a3
        move.l  (a0),d0
        move.l  4(a0),d1
        bsr     rt_tl_map               ; an empty map of that size
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        move.l  RT_TL_MAP(a2),a0
        move.l  (a3)+,d0
        mulu.l  (a3)+,d0
.copy:  move.w  (a3)+,(a0)+
        subq.l  #1,d0
        bne.s   .copy
        move.l  (sp)+,a3
        bra     rt_tl_build

; MAP OBJECTS: D0 = the tile, A0 / A1 = the array variables for x and y, D2 / D3 = their
; element sizes (4 whole, 8 decimal), D1 = 1 to keep the cells. Finds every cell of the
; selected layer's map with that tile; their places in pixels go into the arrays, which are
; made (or made bigger) to hold them, and the cells are emptied. Out: D0 = how many.
rt_map_objects:
        movem.l d3-d7/a3-a5,-(sp)
        move.l  d0,d4                   ; the tile
        move.l  d1,d5                   ; keep?
        move.l  a0,a4
        move.l  a1,a5
        movem.l d2-d3,-(sp)             ; the element sizes
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        move.l  a2,a3
        move.l  RT_TL_MAP(a3),d0
        beq     rt_err_nomap
        ; count them
        move.l  d0,a0
        move.l  RT_TL_W(a3),d0
        mulu.l  RT_TL_H(a3),d0
        moveq   #0,d6
.count: cmp.w   (a0)+,d4
        bne.s   .nc
        addq.l  #1,d6
.nc:    subq.l  #1,d0
        bne.s   .count
        ; the arrays: big enough, or made anew
        move.l  a4,a0
        move.l  (sp),d0
        bsr     rt_mo_array
        move.l  a5,a0
        move.l  4(sp),d0
        bsr     rt_mo_array
        ; fill them
        moveq   #0,d7                   ; the index
        move.l  RT_TL_SET(a3),d0
        moveq   #32,d3                  ; the cell size (32 if there is no tileset yet)
        tst.l   d0
        beq.s   .cell
        move.l  d0,a0
        move.w  (a0),d3
.cell:  moveq   #0,d1                   ; y
.row:   cmp.l   RT_TL_H(a3),d1
        bhs     .done
        moveq   #0,d0                   ; x
.col:   cmp.l   RT_TL_W(a3),d0
        bhs.s   .nextrow
        move.l  RT_TL_W(a3),d2
        mulu.l  d1,d2
        add.l   d0,d2
        move.l  RT_TL_MAP(a3),a0
        cmp.w   (a0,d2.l*2),d4
        bne.s   .nextcol
        movem.l d0-d1,-(sp)
        mulu.l  d3,d0
        move.l  (a4),a0
        move.l  8(sp),d2                ; x.s element size
        bsr.s   rt_mo_store
        move.l  4(sp),d0
        mulu.l  d3,d0
        move.l  (a5),a0
        move.l  12(sp),d2
        bsr.s   rt_mo_store
        addq.l  #1,d7
        movem.l (sp)+,d0-d1
        tst.l   d5
        bne.s   .nextcol
        movem.l d0-d1,-(sp)             ; empty the cell
        moveq   #-1,d2
        move.l  RT_TL_W(a3),d6
        mulu.l  d1,d6
        add.l   d0,d6
        move.l  RT_TL_MAP(a3),a0
        move.w  d2,(a0,d6.l*2)
        move.l  a3,a2
        bsr     rt_tl_put
        movem.l (sp)+,d0-d1
.nextcol:
        addq.l  #1,d0
        bra.s   .col
.nextrow:
        addq.l  #1,d1
        bra.s   .row
.done:  move.l  d7,d0
        addq.l  #8,sp
        movem.l (sp)+,d3-d7/a3-a5
        rts

; Element d7 of the array at A0 (8 bytes + 4 for its one count) = D0, as whole or decimal (D2 = 4 or 8)
rt_mo_store:
        lea     12(a0),a0
        cmp.l   #8,d2
        beq.s   .float
        move.l  d0,(a0,d7.l*4)
        rts
.float: fmove.l d0,fp0
        fmove.d fp0,(a0,d7.l*8)
        rts

; The array variable at A0 must hold d6 elements of size D0 in one dimension
rt_mo_array:
        move.l  (a0),d1
        beq.s   .new
        move.l  d1,a1
        cmp.l   #1,(a1)
        bne.s   .new
        cmp.l   8(a1),d6
        bls.s   .fits
.new:   move.l  a0,-(sp)
        move.l  d6,d1
        subq.l  #1,d1
        bpl.s   .size
        moveq   #0,d1
.size:  move.l  d1,-(sp)                ; the highest index
        moveq   #1,d1
        bsr     rt_dim
        addq.l  #4,sp
        move.l  (sp)+,a1
        move.l  a0,(a1)
.fits:  rts

        if NB_THINGS
; MAP OBJECTS "level.tmx", "name", X(), Y(): A2 = the objects read from the Tiled map when the program was built
; ([count.l], then [x.l][y.l] each, in pixels), A0 / A1 = the array variables, D2 / D3 = their element sizes
; (4 whole, 8 decimal). The arrays are made, or made bigger, to hold them. Out: D0 = how many.
rt_map_things:
        movem.l d3-d7/a3-a5,-(sp)
        move.l  a2,a3
        move.l  a0,a4
        move.l  a1,a5
        movem.l d2-d3,-(sp)             ; the element sizes
        move.l  (a3)+,d6                ; how many
        move.l  a4,a0
        move.l  (sp),d0
        bsr     rt_mo_array
        move.l  a5,a0
        move.l  4(sp),d0
        bsr     rt_mo_array
        moveq   #0,d7                   ; the index
.next:  cmp.l   d6,d7
        bhs.s   .done
        move.l  (a3)+,d0
        move.l  (a4),a0
        move.l  (sp),d2
        bsr     rt_mo_store
        move.l  (a3)+,d0
        move.l  (a5),a0
        move.l  4(sp),d2
        bsr     rt_mo_store
        addq.l  #1,d7
        bra.s   .next
.done:  move.l  d6,d0
        addq.l  #8,sp
        movem.l (sp)+,d3-d7/a3-a5
        rts
        endif

; TILE SET D0 = x, D1 = y, D2 = the tile (−1 empty), in the selected layer
rt_tl_set:
        movem.l d0-d2,-(sp)
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        movem.l (sp)+,d0-d2
        tst.l   RT_TL_MAP(a2)
        beq     rt_err_nomap
        cmp.l   RT_TL_W(a2),d0
        bhs.s   .out
        cmp.l   RT_TL_H(a2),d1
        bhs.s   .out
        move.l  d3,-(sp)
        move.l  RT_TL_MAP(a2),a0
        move.l  RT_TL_W(a2),d3
        mulu.l  d1,d3
        add.l   d0,d3
        move.w  d2,(a0,d3.l*2)
        move.l  (sp)+,d3
        bra     rt_tl_put
.out:   rts

; TILE DRAW D0 = x, D1 = y: shows the selected layer with the map's corner at x, y
rt_tl_draw:
        movem.l d0-d1,-(sp)
        move.l  rt_tlcur,d0
        bsr     rt_tl_regs
        movem.l (sp)+,d0-d1
        neg.l   d0
        neg.l   d1
        move.l  d0,TL_SCROLLX(a1)
        move.l  d1,TL_SCROLLY(a1)
        or.w    #TL_ON,TL_CTRL(a1)
        rts

; SCROLL D0 = the layer, D1 = x, D2 = y: the point x, y of the layer at the screen's corner
rt_scroll:
        movem.l d1-d2,-(sp)
        bsr     rt_tl_regs
        movem.l (sp)+,d1-d2
        move.l  d1,TL_SCROLLX(a1)
        move.l  d2,TL_SCROLLY(a1)
        rts

; TILE(D0 = layer, D1 = x, D2 = y): the tile at the point x, y of the level, −1 if empty
; or outside the map.
rt_tl_get:
        movem.l d1-d2,-(sp)
        bsr     rt_tl_regs
        movem.l (sp)+,d1-d2
        move.l  RT_TL_MAP(a2),d0
        beq.s   .none
        move.l  RT_TL_SET(a2),a0
        moveq   #0,d0
        move.w  (a0),d0                 ; the cell size
        tst.l   d1
        bmi.s   .none
        tst.l   d2
        bmi.s   .none
        divu.l  d0,d1
        divu.l  d0,d2
        cmp.l   RT_TL_W(a2),d1
        bhs.s   .none
        cmp.l   RT_TL_H(a2),d2
        bhs.s   .none
        move.l  RT_TL_W(a2),d0
        mulu.l  d2,d0
        add.l   d1,d0
        move.l  RT_TL_MAP(a2),a0
        move.w  (a0,d0.l*2),d0
        ext.l   d0
        rts
.none:  moveq   #-1,d0
        rts

; ── Controllers and the mouse ─────────────────────────────────────

; JOYSTATE: D0 = the controller 1–4, D1 = the button's bit → D0 = 1 while it is held
rt_joystate:
        subq.l  #1,d0
        cmp.l   #3,d0
        bhi.s   .no
        lsl.l   #4,d0
        lea     INP+INP_PAD+PAD_BUTTONS,a0
        move.w  (a0,d0.l),d0
        btst    d1,d0
        sne     d0
        and.l   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; JOYAXIS: D0 = the controller 1–4, D1 = 0 LeftX, 1 LeftY, 2 RightX, 3 RightY, 4 LT, 5 RT
; → D0 = −100…100 (the triggers 0…100)
rt_joyaxis:
        subq.l  #1,d0
        cmp.l   #3,d0
        bhi.s   .no
        lsl.l   #4,d0
        add.l   d1,d1
        add.l   d1,d0
        lea     INP+INP_PAD+PAD_LX,a0
        move.w  (a0,d0.l),d0
        ext.l   d0
        muls.l  #100,d0
        divs.l  #32767,d0
        cmp.l   #-100,d0
        bge.s   .ok
        moveq   #-100,d0
.ok:    rts
.no:    moveq   #0,d0
        rts

        data

rt_modes:       dc.w    0,320,180, 1,640,360, 3,1280,720, 4,320,240, 5,640,480, -1
        even

        bss

rt_gscr:        ds.l    1
rt_tl:          ds.b    2*RT_TL_SIZE
rt_tlcur:       ds.l    1
rt_front:       ds.l    1
rt_dbl:         ds.l    1
rt_bobon:       ds.l    1
rt_sfxnext:     ds.l    1
rt_sfxvol:      ds.l    1
rt_sfxvolset:   ds.l    1
rt_circ:        ds.d    6
rt_grpkey:      ds.l    4
rt_groups:      ds.b    RT_GROUPS*RT_GRP_SIZE
rt_files:       ds.b    RT_FILES*12
rt_fbyte:       ds.l    1
rt_lprinted:    ds.l    1               ; LPRINT has sent something (not yet printed)
rt_lprn_open:   ds.l    1               ; an app's printout to be opened in the Printer …
rt_lprn_path:   ds.b    264             ; … its path
rt_outh:        ds.l    1               ; PRINT #: the handle + 1, 0 = the screen
rt_outnet:      ds.l    1               ; PRINT #: −1 (its low byte) into a connection, 0 a file
rt_errmode:     ds.l    1
rt_onerr:       ds.l    1
rt_inerr:       ds.l    1
rt_errmsg:      ds.l    1
rt_errline:     ds.l    1
rt_errsp:       ds.l    1
rt_errpc:       ds.l    1
rt_errnext:     ds.l    1
rt_stmtsp:      ds.l    1
rt_stmtpc:      ds.l    1
rt_stmtnext:    ds.l    1
rt_sfxsound:    ds.l    8
rt_saybuf:      ds.l    1               ; SAY's two buffers, 0 until the first SAY
rt_sayturn:     ds.l    1               ; which of them is used next
rt_saytalk:     ds.b    SPK_SIZE        ; SAY's speech block (the voice: 0, the default)
rt_bobs:        ds.b    RT_BOBS*16      ; [x.l][y.l][image.l][picture.w][on.w]
rt_bobsets:     ds.b    2*RT_BS_SIZE
rt_ccol:        ds.l    1
rt_crow:        ds.l    1
rt_ccols:       ds.l    1
rt_crows:       ds.l    1
rt_gw:          ds.l    1
rt_gstride:     ds.l    1               ; the bitmap's bytes a line (an app's window: its canvas's)
rt_gh:          ds.l    1
rt_inkg:        ds.l    1
rt_spr:         ds.b    256*RT_SPR_SIZE
rt_banks:       ds.l    256
rt_fonts:       ds.l    16              ; FONT LOAD's
rt_font:        ds.l    1               ; FONT's: TEXT's (and PRINT's, if 8 × 8), 0 the ROM's
rt_fillstack:   ds.l    RT_FILL_STACK
        if      NB_ANIM
rt_anim:        ds.b    256*RT_ANIM_SIZE
rt_anim_seen:   ds.l    1               ; SYS_FRAME_COUNT when they last moved on
        endif

        text

        include "synth.s"
