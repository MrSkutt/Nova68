; solid_colour.i — a colour of one's own in Solid: a small panel under the sixteen (Edit → Own Colour, or one of them
; pressed twice) with how much red, green and blue there is in it. What is chosen gets it when a slider is let go. A
; colour that was only tried is not kept in the document.

CP_W            equ     244
CP_H            equ     76
CP_ROW          equ     20                      ; the first slider …
CP_STEP         equ     18                      ; … and the next
CP_SL_X         equ     42
CP_SL_W         equ     138                     ; 129 places: two and two of the 256
CP_NUM_X        equ     184
CP_SAMPLE_X     equ     208
CP_SHUT_X       equ     (CP_W-14)
CP_OWN_Y        equ     76                      ; the document's others, if it has more than the sixteen
OWN_N           equ     20

        text

colour_open:
        move.w  #1,colour_on
        jmp     redraw
colour_shut:
        clr.w   colour_on
        jmp     redraw

; Is it there? → Z clear if so, and cp_x where
colour_where:
        move.l  d0,-(sp)
        move.l  win_w,d0
        sub.l   #CP_W+4,d0
        bpl.s   .room
        moveq   #0,d0
.room:  cmp.l   #PAL_X,d0
        ble.s   .left
        move.l  #PAL_X,d0
.left:  move.l  d0,cp_x
        moveq   #CP_H,d0
        tst.w   own_n
        beq.s   .low
        moveq   #CP_H+PAL_STEP+6,d0
.low:   move.l  d0,cp_h
        move.l  (sp)+,d0
        tst.w   colour_on
        rts

draw_colour:
        movem.l d0-d7/a0-a2,-(sp)
        bsr.s   colour_where
        beq     .done
        cmp.w   #D_RED,doing                    ; (in hand: as it is; else the one there is)
        bhs.s   .this
        move.l  cur_rgb,cp_rgb
.this:  move.l  cp_x,d1
        moveq   #BAND_H,d2
        move.l  #CP_W,d3
        move.l  cp_h,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFRAME
        lea     txt_own,a0
        addq.l  #8,d1
        addq.l  #5,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_shut,a0
        move.l  cp_x,d1
        add.l   #CP_SHUT_X,d1
        moveq   #C_TEXTDIM,d3
        rom     ROM_GFXTEXT
        lea     txt_rgb,a2
        moveq   #0,d7
.row:   move.l  d7,d2
        mulu.w  #CP_STEP,d2
        add.l   #BAND_H+CP_ROW+3,d2
        move.l  a2,a0
        move.l  cp_x,d1
        addq.l  #8,d1
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.name:  tst.b   (a2)+
        bne.s   .name
        lea     cp_rgb+1,a0
        moveq   #0,d6
        move.b  (a0,d7.l),d6
        lea     line,a1
        move.l  d6,d0
        jsr     put_num
        clr.b   (a1)
        lea     line,a0
        move.l  cp_x,d1
        add.l   #CP_NUM_X,d1
        rom     ROM_GFXTEXT
        subq.l  #3,d2
        move.l  cp_x,d1
        add.l   #CP_SL_X,d1
        move.l  #CP_SL_W,d3
        move.l  d6,d5
        mulu.w  #1000,d5
        divu.w  #255,d5
        and.l   #$FFFF,d5
        rom     ROM_GUISLIDER
        addq.l  #1,d7
        cmp.l   #3,d7
        bne     .row
        move.l  cp_x,d1                         ; how it looks here
        add.l   #CP_SAMPLE_X,d1
        moveq   #BAND_H+CP_ROW,d2
        moveq   #28,d3
        moveq   #3*CP_STEP-4,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        move.l  cp_rgb,d0
        bsr     ink_of
        move.l  d0,d5
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFILL
        moveq   #0,d7
        lea     own,a2
        bra.s   .onext
.own:   move.l  (a2)+,d6
        moveq   #PAL_STEP,d3
        moveq   #PAL_STEP,d4
        move.w  d7,d1
        mulu.w  d3,d1
        addq.l  #8,d1
        add.l   cp_x,d1
        moveq   #BAND_H+CP_OWN_Y,d2
        moveq   #C_SEPARATOR,d5
        cmp.l   cur_rgb,d6
        bne.s   .other
        moveq   #C_TEXT,d5
.other: rom     ROM_GFXFILL
        move.l  d6,d0
        bsr     ink_of
        move.l  d0,d5
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFILL
        addq.w  #1,d7
.onext: cmp.w   own_n,d7
        blo.s   .own
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; NovaOS's nearest to the colour D0 → D0
ink_of: movem.l d1-d3,-(sp)
        moveq   #0,d3
        move.b  d0,d3
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        lsr.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        jsr     ms_nearest
        and.l   #255,d0
        movem.l (sp)+,d1-d3
        rts

; The document's colours that are not among the sixteen (pal): the last twenty
own_read:
        movem.l d0-d3/a0-a2,-(sp)
        clr.w   own_n
        move.l  doc,d0
        beq.s   .done
        move.l  d0,a0
        moveq   #0,d1
        move.w  8(a0),d1
        lea     32(a0,d1.l*4),a0
        lea     own,a1
        bra.s   .next
.each:  move.l  -(a0),d0
        and.l   #$FFFFFF,d0
        lea     pal,a2
        moveq   #PAL_N-1,d2
.look:  cmp.l   (a2)+,d0
        beq.s   .next
        dbf     d2,.look
        move.l  d0,(a1)+
        addq.w  #1,own_n
        cmp.w   #OWN_N,own_n
        bhs.s   .done
.next:  dbf     d1,.each
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; Pressed at D1, D2 in the window: on the panel? → Z clear, and D0 the answer
colour_press:
        bsr     colour_where
        bne.s   .there
        rts
.there: movem.l d1-d3,-(sp)
        sub.l   cp_x,d1
        bmi     .not
        cmp.l   #CP_W,d1
        bge     .not
        sub.l   #BAND_H,d2
        bmi     .not
        cmp.l   cp_h,d2
        bge     .not
        clr.w   doing
        moveq   #0,d0
        sub.l   #CP_ROW-2,d2
        bpl.s   .slider
        cmp.l   #CP_SHUT_X-6,d1
        blt.s   .taken
        bsr     colour_shut
        bra.s   .taken
.slider:
        divu.w  #CP_STEP,d2
        cmp.w   #3,d2
        bhs.s   .own
        cmp.l   #CP_SL_X-4,d1
        blt.s   .taken
        cmp.l   #CP_SL_X+CP_SL_W+4,d1
        bge.s   .taken
        move.l  cur_rgb,cp_rgb
        add.w   #D_RED,d2
        move.w  d2,doing
        move.w  #1,held
        bsr.s   colour_slide
        move.l  #txt_h_own,msg
        jsr     redraw_asking
.taken: movem.l (sp)+,d1-d3
        move.w  #0,ccr
        rts
.own:   subq.l  #8,d1                           ; one of the others
        bmi.s   .taken
        divu.w  #PAL_STEP,d1
        cmp.w   own_n,d1
        bhs.s   .taken
        lea     own,a0
        move.l  (a0,d1.w*4),cur_rgb
        jsr     colour_chosen
        jsr     read_palette
        bra.s   .taken
.not:   movem.l (sp)+,d1-d3
        cmp.w   d0,d0
        rts

; The slider in hand to D1 of the panel
colour_slide:
        movem.l d0-d1/a0,-(sp)
        sub.l   #CP_SL_X+5,d1
        bpl.s   .least
        moveq   #0,d1
.least: add.l   d1,d1
        cmp.l   #255,d1
        bls.s   .most
        move.l  #255,d1
.most:  move.w  doing,d0
        sub.w   #D_RED,d0
        lea     cp_rgb+1,a0
        move.b  d1,(a0,d0.w)
        movem.l (sp)+,d0-d1/a0
        rts

; Held, the pointer at D1, D2 in the window
colour_drag:
        move.l  cp_rgb,-(sp)
        sub.l   cp_x,d1
        bsr.s   colour_slide
        move.l  (sp)+,d0
        cmp.l   cp_rgb,d0
        beq.s   .same
        jmp     redraw_asking
.same:  jmp     none

; Let go: it is the colour now, also of what is chosen
colour_let_go:
        clr.l   msg
        move.l  cp_rgb,cur_rgb
        moveq   #-1,d3                          ; one the document did not have: the next one tried takes its place
        cmp.w   #PART_CORNERS,part
        beq.s   .kept
        jsr     any_chosen
        beq.s   .kept
        move.l  cp_last,cp_drop
        move.l  doc,a0
        moveq   #0,d0
        move.w  8(a0),d0
        lea     32(a0),a0
        move.l  cur_rgb,d3
        bra.s   .next
.look:  cmp.l   (a0)+,d3
        bne.s   .next
        moveq   #-1,d3
        bra.s   .known
.next:  dbf     d0,.look
.known: move.l  d3,cp_last
.kept:  jsr     colour_chosen
        move.l  #-1,cp_drop
        jsr     read_palette
        jmp     redraw

; Before im_end: the colour cp_drop gone from the document being made (im_mem, up to A1), if no face has it
colour_drop:
        movem.l d0-d7/a0/a2-a3,-(sp)
        move.l  cp_drop,d4
        bmi     .done
        move.l  im_mem,a0
        moveq   #0,d5
        move.w  8(a0),d5
        lea     32(a0),a2                       ; A2 its colours
        moveq   #0,d6                           ; D6 which it is
.look:  cmp.l   (a2,d6.l*4),d4
        beq.s   .found
        addq.l  #1,d6
        cmp.l   d5,d6
        blo.s   .look
        bra.s   .done
.found: moveq   #0,d7                           ; first is it looked for, then those after it get one less
.again: lea     (a2,d5.l*4),a3
        move.l  im_objs,d3
        bra.s   .onext
.object:
        moveq   #0,d0
        move.w  OB_NV(a3),d0
        mulu.l  #6,d0
        moveq   #0,d1
        move.w  OB_NF(a3),d1
        lea     OB_HEAD(a3),a3
        add.l   d0,a3
        bra.s   .fnext
.face:  move.b  7(a3),d2
        cmp.b   d6,d2
        bne.s   .other
        tst.w   d7
        beq.s   .done                           ; (it is somebody's)
.other: bls.s   .same
        tst.w   d7
        beq.s   .same
        subq.b  #1,7(a3)
.same:  addq.l  #8,a3
.fnext: subq.l  #1,d1
        bpl.s   .face
.onext: subq.l  #1,d3
        bpl.s   .object
        addq.w  #1,d7
        cmp.w   #2,d7
        bne.s   .again
        subq.w  #1,8(a0)
        lea     (a2,d6.l*4),a2                  ; and everything after it closer
        lea     4(a2),a3
.close: cmp.l   a1,a3
        bhs.s   .closed
        move.w  (a3)+,(a2)+
        bra.s   .close
.closed:
        subq.l  #4,a1
.done:  movem.l (sp)+,d0-d7/a0/a2-a3
        rts

        data
        even
cp_last:        dc.l    -1                      ; the last one tried that the document did not have
cp_drop:        dc.l    -1
txt_own:        dc.b    "Own Colour",0
txt_m_own:      dc.b    "Own Colour...",0
txt_rgb:        dc.b    "Red",0,"Green",0,"Blue",0
txt_h_own:      dc.b    "Shown in NovaOS's nearest ink; a picture has it as it is",0
        even

        bss
        even
colour_on:      ds.w    1
cp_x:           ds.l    1
cp_cell:        ds.l    1                       ; pressed last
cp_rgb:         ds.l    1
cp_h:           ds.l    1
own_n:          ds.w    1
own:            ds.l    OWN_N
        even

        text
