; draft_edit.i — Draft: what is done with what is chosen (mirrored, turned, moved so far, its corners
; rounded, hatched), the layers, and the line that asks for a number or a name.

; ── How far it reaches ───────────────────────────────────────────────────────

; ex_l, ex_b, ex_r, ex_t: how far what is chosen (D0 = 1), or all that is shown (0), goes on the
; drawing; D0 = 2: the same, but a measure's own points only → Z set if there is nothing
extents:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  #$7FFFFFFF,ex_l
        move.l  #$7FFFFFFF,ex_b
        move.l  #$80000001,ex_r
        move.l  #$80000001,ex_t
        move.l  d0,d7
        bsr     keep_view
        fmove.d one,fp0                         ; a pixel a hundredth of a millimetre
        fmove.d fp0,v_scale
        fmove.d zero,fp0
        fmove.d fp0,v_ox
        fmove.d fp0,v_oy
        moveq   #0,d0
        move.w  den,d0
        mulu.l  #UNIT,d0
        fmove.l d0,fp0
        fmove.d fp0,v_ppm
        clr.w   em_draw
        move.l  #ex_line,em_to
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  tst.l   d7
        beq.s   .all
        tst.w   IT_CHOSEN(a0)
        beq.s   .not
        cmp.l   #2,d7
        bne.s   .walk
        cmp.b   #T_ARROW,IT_TYPE(a0)
        beq.s   .walk
        lea     IT_X1(a0),a1
        moveq   #1-1,d5                         ; (a radius, an angle: where its middle is)
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bhi.s   .point
        cmp.b   #T_DIM,IT_TYPE(a0)
        bne.s   .walk
        moveq   #3-1,d5
.point: move.l  (a1)+,d0
        move.l  (a1)+,d1
        bsr     ex_point
        dbf     d5,.point
        bra.s   .not
.all:   bsr     shown
        beq.s   .not
.walk:  bsr     walk
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        bsr     back_view
        cmp.l   #$80000001,ex_r
        movem.l (sp)+,d0-d7/a0-a1               ; (the flags kept)
        rts
; em_to: the ends of ln reached
ex_line:
        movem.l d0-d1,-(sp)
        fmove.d ln,fp0
        fmove.l fp0,d0
        fmove.d ln+8,fp0
        fneg.x  fp0,fp0
        fmove.l fp0,d1
        bsr.s   ex_point
        fmove.d ln+16,fp0
        fmove.l fp0,d0
        fmove.d ln+24,fp0
        fneg.x  fp0,fp0
        fmove.l fp0,d1
        bsr.s   ex_point
        movem.l (sp)+,d0-d1
        rts
ex_point:
        cmp.l   ex_l,d0
        bge.s   .left
        move.l  d0,ex_l
.left:  cmp.l   ex_r,d0
        ble.s   .right
        move.l  d0,ex_r
.right: cmp.l   ex_b,d1
        bge.s   .low
        move.l  d1,ex_b
.low:   cmp.l   ex_t,d1
        ble.s   .high
        move.l  d1,ex_t
.high:  rts

; The view (v_scale … v_ppm, and the clip) put by, and back
keep_view:
        movem.l d0/a0-a1,-(sp)
        lea     vk_view,a1
        bra.s   view_into
keep_view2:
        movem.l d0/a0-a1,-(sp)
        lea     vk_view2,a1
view_into:
        lea     v_scale,a0
        moveq   #8-1,d0
.v:     move.l  (a0)+,(a1)+
        dbf     d0,.v
        lea     clip_l,a0
        moveq   #4-1,d0
.c:     move.l  (a0)+,(a1)+
        dbf     d0,.c
        movem.l (sp)+,d0/a0-a1
        rts
back_view:
        movem.l d0/a0-a1,-(sp)
        lea     vk_view,a1
        bra.s   view_from
back_view2:
        movem.l d0/a0-a1,-(sp)
        lea     vk_view2,a1
view_from:
        lea     v_scale,a0
        moveq   #8-1,d0
.v:     move.l  (a1)+,(a0)+
        dbf     d0,.v
        lea     clip_l,a0
        moveq   #4-1,d0
.c:     move.l  (a1)+,(a0)+
        dbf     d0,.c
        movem.l (sp)+,d0/a0-a1
        rts

; How many are chosen → D0, Z set if none is
how_many:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        addq.l  #1,d0
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        tst.l   d0
        movem.l (sp)+,d1/a0
        rts

; A sum of two places rounded so that what is on the grid stays on it (D0)
sum_grid:
        tst.w   to_grid
        beq.s   .done
        movem.l d1-d2,-(sp)
        move.l  grid,d1
        move.l  d1,d2
        lsr.l   #1,d2
        tst.l   d0
        bpl.s   .pos
        sub.l   d2,d0
        bra.s   .div
.pos:   add.l   d2,d0
.div:   divs.l  d1,d0
        muls.l  d1,d0
        movem.l (sp)+,d1-d2
.done:  rts

; ── Mirrored, turned ─────────────────────────────────────────────────────────

; Left to right (D7 = 0) or top to bottom (1), about its own middle
mirror_x:
        moveq   #0,d7
        bra.s   mirror
mirror_y:
        moveq   #1,d7
mirror: jsr     join_marks                      ; (and what is joined to it goes along)
        moveq   #2,d0
        bsr     extents
        beq     unjoined
        move.l  ex_l,d4
        add.l   ex_r,d4
        tst.l   d7
        beq.s   .sum
        move.l  ex_b,d4
        add.l   ex_t,d4
.sum:   move.l  d4,d0
        bsr     sum_grid
        move.l  d0,d4
        bsr     mirror_items
        jsr     join_take
        bsr     changed
        bra     redraw
; Nothing was chosen after all
unjoined:
        jsr     join_take
        bra     nothing

; Each chosen, D4 less its places along (D7 = 0) or up (1)
mirror_items:
        move.l  items,a2
        move.l  count,d6
.item:  subq.l  #1,d6
        bmi     .done
        tst.w   IT_CHOSEN(a2)
        beq     .next
        bsr     radius_keep
        cmp.b   #T_TEXT,IT_TYPE(a2)
        beq     .text
        cmp.b   #T_ARROW,IT_TYPE(a2)
        beq     .arrow
        lea     IT_X1(a2),a1
        moveq   #3-1,d5
        cmp.b   #T_CIRCLE,IT_TYPE(a2)
        bne.s   .points
        moveq   #0,d5
.points:
        tst.l   d7
        beq.s   .xs
        addq.l  #4,a1
.xs:    move.l  d4,d0
        sub.l   (a1),d0
        move.l  d0,(a1)
        addq.l  #8,a1
        dbf     d5,.xs
        cmp.b   #T_ARC,IT_TYPE(a2)              ; (a line and a rectangle have no third)
        bhs.s   .next
        cmp.b   #T_CIRCLE,IT_TYPE(a2)
        beq.s   .next
        clr.l   IT_X3(a2)
        clr.l   IT_Y3(a2)
        bra.s   .next
.arrow: jsr     arrow_mirror
        bra     .next
.middle:
        lea     IT_X1(a2),a1
        tst.l   d7
        beq.s   .along
        addq.l  #4,a1
.along: move.l  d4,d0
        sub.l   (a1),d0
        move.l  d0,(a1)
        bra.s   .angle
.text:  move.l  a2,a0                           ; a text can still be read: from its other end, or as
        jsr     middle_text                     ;   high as a capital further down
        beq.s   .middle
        tst.l   d7
        bne.s   .under
        bsr     text_end
        move.l  d4,d0
        sub.l   d1,d0
        move.l  d0,IT_X1(a2)
        move.l  d2,IT_Y1(a2)
        bra.s   .angle
.under: bsr     text_top
        move.l  d1,IT_X1(a2)
        move.l  d4,d0
        sub.l   d2,d0
        move.l  d0,IT_Y1(a2)
.angle: move.l  IT_Y2(a2),d0
        neg.l   d0
        bsr     round_angle
        move.l  d0,IT_Y2(a2)
.next:  bsr     radius_back
        lea     IT_SIZE(a2),a2
        bra     .item
.done:  rts

; D0 hundredths of a degree → 0 to 35999
round_angle:
        divsl.l #36000,d1:d0
        move.l  d1,d0
        bpl.s   .pos
        add.l   #36000,d0
.pos:   rts

; A quarter against the clock, about its middle
turn_quarter:
        jsr     join_marks
        moveq   #2,d0
        bsr     extents
        beq     unjoined
        move.l  ex_l,d4
        add.l   ex_r,d4
        move.l  ex_b,d5
        add.l   ex_t,d5
        move.l  d4,d3
        add.l   d5,d4
        asr.l   #1,d4
        sub.l   d3,d5
        asr.l   #1,d5
        move.l  d4,d0
        bsr     sum_grid
        move.l  d0,d4
        move.l  d5,d0
        bsr     sum_grid
        move.l  d0,d5
        bsr     quarter_items
        jsr     join_take
        bsr     changed
        bra     redraw

; Each chosen, (x, y) to (D4 − y, D5 + x)
quarter_items:
        move.l  items,a2
        move.l  count,d6
.item:  subq.l  #1,d6
        bmi.s   .done
        tst.w   IT_CHOSEN(a2)
        beq.s   .next
        bsr     radius_keep
        lea     IT_X1(a2),a1
        moveq   #0,d7
        cmp.b   #T_CIRCLE,IT_TYPE(a2)
        beq.s   .points
        cmp.b   #T_TEXT,IT_TYPE(a2)
        beq.s   .text
        cmp.b   #T_ARROW,IT_TYPE(a2)
        beq.s   .arrow
        moveq   #1,d7
        cmp.b   #T_ARC,IT_TYPE(a2)
        blo.s   .points
        moveq   #2,d7
.points:
        movem.l (a1),d0-d1
        neg.l   d1
        add.l   d4,d1
        add.l   d5,d0
        move.l  d1,(a1)+
        move.l  d0,(a1)+
        dbf     d7,.points
        bra.s   .next
.text:  move.l  IT_Y2(a2),d0
        add.l   #9000,d0
        bsr     round_angle
        move.l  d0,IT_Y2(a2)
        bra.s   .points
.arrow: jsr     arrow_quarter
.next:  bsr     radius_back
        lea     IT_SIZE(a2),a2
        bra     .item
.done:  rts

; By D0 hundredths of a degree, about its middle; a rectangle becomes four lines
turn_by:
        bsr     round_angle
        move.l  d0,d7
        beq     redraw
        cmp.l   #9000,d7
        beq     turn_quarter
        jsr     join_marks
        moveq   #2,d0
        bsr     extents
        beq     unjoined
        fmove.l ex_l,fp0
        fadd.l  ex_r,fp0
        fmul.d  half,fp0
        fmove.d fp0,tu_x
        fmove.l ex_b,fp0
        fadd.l  ex_t,fp0
        fmul.d  half,fp0
        fmove.d fp0,tu_y
        bsr     turn_items
        bne.s   .full
        jsr     join_take
        bsr     changed
        bra     redraw
.full:  jsr     join_take
        bra     full

; Each chosen by D7 hundredths of a degree about tu_x, tu_y → Z clear, and nothing done, if there is no
; room for the rectangles' sides
turn_items:
        bsr     open_rects
        bne     .full
        fmove.l d7,fp0
        fdiv.d  c_radians,fp0
        fcos.x  fp0,fp1
        fmove.d fp1,tu_cos
        fsin.x  fp0,fp1
        fmove.d fp1,tu_sin
        move.l  items,a2
        move.l  count,d6
.item:  subq.l  #1,d6
        bmi     .done
        tst.w   IT_CHOSEN(a2)
        beq     .next
        bsr     radius_keep
        lea     IT_X1(a2),a1
        moveq   #0,d5
        cmp.b   #T_CIRCLE,IT_TYPE(a2)
        beq.s   .points
        cmp.b   #T_TEXT,IT_TYPE(a2)
        beq     .text
        moveq   #1,d5
        cmp.b   #T_ARC,IT_TYPE(a2)
        blo.s   .points
        cmp.b   #T_ARROW,IT_TYPE(a2)            ; (an arrow: its ends, and its corners as they come)
        beq.s   .arrow
        moveq   #2,d5
.points:
        fmove.l (a1),fp0
        fsub.d  tu_x,fp0
        fmove.l 4(a1),fp1
        fsub.d  tu_y,fp1
        fmove.x fp0,fp2
        fmul.d  tu_cos,fp2
        fmove.x fp1,fp3
        fmul.d  tu_sin,fp3
        fsub.x  fp3,fp2
        fadd.d  tu_x,fp2
        fmul.d  tu_sin,fp0
        fmul.d  tu_cos,fp1
        fadd.x  fp1,fp0
        fadd.d  tu_y,fp0
        fmove.l fp2,d0
        move.l  d0,(a1)+
        fmove.l fp0,d0
        move.l  d0,(a1)+
        dbf     d5,.points
        bra.s   .next
.text:  move.l  IT_Y2(a2),d0
        add.l   d7,d0
        bsr     round_angle
        move.l  d0,IT_Y2(a2)
        bra     .points
.arrow: clr.l   IT_X3(a2)
        and.l   #AR_ALL&(~$3F),IT_Y3(a2)
        bra     .points
.next:  bsr     radius_back
        lea     IT_SIZE(a2),a2
        bra     .item
.done:  moveq   #0,d0
.full:  rts

; So many that there is no room
full:   move.l  #txt_full,msg
        bsr     beep
        bra     redraw

; The rectangles chosen as four lines each → Z clear (and nothing done) if there is no room
open_rects:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d0
        move.l  items,a0
        move.l  count,d1
        bra.s   .cnext
.count: tst.w   IT_CHOSEN(a0)
        beq.s   .cnot
        cmp.b   #T_RECT,IT_TYPE(a0)
        bne.s   .cnot
        addq.l  #3,d0
.cnot:  lea     IT_SIZE(a0),a0
.cnext: subq.l  #1,d1
        bpl.s   .count
        add.l   count,d0
        cmp.l   #ITEMS_MAX,d0
        bhi     .out                            ; (Z clear)
        move.l  items,a2
        move.l  count,d6
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a2)
        beq.s   .not
        cmp.b   #T_RECT,IT_TYPE(a2)
        bne.s   .not
        movem.l IT_X1(a2),d2-d5                 ; its other sides after the others, itself the first
        move.b  #T_LINE,IT_TYPE(a2)
        move.l  d3,IT_Y2(a2)
        move.l  d4,d0
        move.l  d3,d1
        bsr     .side
        move.l  d4,d0
        move.l  d5,d1
        exg     d2,d4
        bsr     .side
        move.l  d4,d0
        move.l  d5,d1
        exg     d3,d5
        bsr     .side
.not:   lea     IT_SIZE(a2),a2
.next:  subq.l  #1,d6
        bpl.s   .item
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d7/a0-a2
        rts
; A line as A2 after the others, from D0, D1 to D4, D5
.side:  movem.l d0-d1/a1,-(sp)
        bsr     item_after
        movem.l (sp),d0-d1
        movem.l d0-d1,IT_X1(a1)
        movem.l d4-d5,IT_X2(a1)
        clr.l   IT_X3(a1)
        clr.l   IT_Y3(a1)
        movem.l (sp)+,d0-d1/a1
        rts

; Item A2 once more after the others (there is room) → A1
item_after:
        movem.l d0/a2,-(sp)
        move.l  count,d0
        addq.l  #1,count
        lsl.l   #5,d0
        move.l  items,a1
        add.l   d0,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a2)+,(a1)+
        dbf     d0,.copy
        lea     -IT_SIZE(a1),a1
        movem.l (sp)+,d0/a2
        rts

; ── Its corners rounded ──────────────────────────────────────────────────────

; Two lines chosen meet in an arc of the radius D0 (0: in a corner); one rectangle: all its four
round_corner:
        move.l  d0,rd_r
        bsr     chosen_one                      ; (with a text in its middle, or without)
        beq.s   .rect
        bsr     how_many
        cmp.l   #2,d0
        bne     .cannot
        sub.l   a3,a3                           ; A2, A3 the two
        move.l  items,a0
        move.l  count,d1
.find:  subq.l  #1,d1
        bmi.s   .found
        tst.w   IT_CHOSEN(a0)
        beq.s   .fnext
        cmp.b   #T_LINE,IT_TYPE(a0)
        bne     .cannot
        move.l  a3,a2
        move.l  a0,a3
.fnext: lea     IT_SIZE(a0),a0
        bra.s   .find
.found: cmp.l   #ITEMS_MAX,count
        bhs     full
        bsr     round_two
        bne     .cannot
        bsr     changed
        bra     redraw
.rect:  cmp.b   #T_RECT,IT_TYPE(a0)
        bne     .cannot
        move.l  count,d0
        addq.l  #7,d0
        cmp.l   #ITEMS_MAX,d0
        bhi     full
        movem.l IT_X1(a0),d0-d3                 ; no more than half its shorter side
        sub.l   d0,d2
        bpl.s   .wide
        neg.l   d2
.wide:  sub.l   d1,d3
        bpl.s   .high
        neg.l   d3
.high:  cmp.l   d2,d3
        bge.s   .short
        move.l  d3,d2
.short: lsr.l   #1,d2
        cmp.l   rd_r,d2
        ble     .cannot
        tst.l   rd_r
        beq     .cannot
        move.l  a0,a3
        move.l  a0,rd_it
        jsr     box_middle                      ; (one with a text in it is still a box: a group)
        jsr     text_in
        beq.s   .opens
        jsr     free_group
        move.b  d0,IT_GROUP(a3)
.opens: bsr     open_rects                      ; its sides: itself, and the three last
        move.l  count,d0
        subq.l  #3,d0
        lsl.l   #5,d0
        move.l  items,a4
        add.l   d0,a4                           ; A4 the second
        move.l  a3,a2
        move.l  a4,a3
        bsr     round_two
        move.l  a3,a2
        lea     IT_SIZE(a3),a3
        bsr     round_two
        move.l  a3,a2
        lea     IT_SIZE(a3),a3
        bsr     round_two
        move.l  a3,a2
        bsr     .first
        bsr     round_two
        bsr     changed
        bra     redraw
.first: move.l  rd_it,a3
        rts
.cannot:
        move.l  #txt_noround,msg
        bsr     beep
        bra     redraw

; Lines A2 and A3 cut, or made longer, to where they meet, with an arc of rd_r between → Z clear if
; they do not meet, or are too short for it
round_two:
        movem.l d0-d7/a0-a4,-(sp)
        fmove.l IT_X2(a2),fp0                   ; r the one's way, s the other's
        fsub.l  IT_X1(a2),fp0
        fmove.l IT_Y2(a2),fp1
        fsub.l  IT_Y1(a2),fp1
        fmove.l IT_X2(a3),fp2
        fsub.l  IT_X1(a3),fp2
        fmove.l IT_Y2(a3),fp3
        fsub.l  IT_Y1(a3),fp3
        fmove.x fp0,fp4
        fmul.x  fp3,fp4
        fmove.x fp1,fp5
        fmul.x  fp2,fp5
        fsub.x  fp5,fp4                         ; r × s (nothing: side by side)
        fabs.x  fp4,fp5
        fcmp.d  one,fp5
        fblt    .no
        fmove.l IT_X1(a3),fp5                   ; where they meet: p + r · ((q − p) × s) / (r × s)
        fsub.l  IT_X1(a2),fp5
        fmul.x  fp3,fp5
        fmove.l IT_Y1(a3),fp6
        fsub.l  IT_Y1(a2),fp6
        fmul.x  fp2,fp6
        fsub.x  fp6,fp5
        fdiv.x  fp4,fp5
        fmul.x  fp5,fp0
        fadd.l  IT_X1(a2),fp0
        fmove.d fp0,rd_px
        fmul.x  fp5,fp1
        fadd.l  IT_Y1(a2),fp1
        fmove.d fp1,rd_py
        fabs.x  fp0,fp0                         ; (kilometres away: no)
        fcmp.d  c_far,fp0
        fbgt    .no
        fabs.x  fp1,fp1
        fcmp.d  c_far,fp1
        fbgt    .no
        move.l  a2,a0                           ; from there each to its end that is further away
        lea     rd_u,a1
        bsr     .ray
        move.l  a3,a0
        lea     rd_v,a1
        bsr     .ray
        tst.l   rd_r
        beq     .sharp
        fmove.d rd_u,fp0                        ; the angle between: cos = u · v; the arc touches each
        fmul.d  rd_v,fp0                        ;   r / tan(half of it) from there
        fmove.d rd_u+8,fp1
        fmul.d  rd_v+8,fp1
        fadd.x  fp1,fp0
        fmove.d one,fp2
        fsub.x  fp0,fp2                         ; tan(half) = √((1 − cos) / (1 + cos))
        fmove.d one,fp3
        fadd.x  fp0,fp3
        fcmp.d  tiny,fp3
        fble    .no
        fcmp.d  tiny,fp2
        fble    .no
        fmove.x fp3,fp4
        fdiv.x  fp2,fp4
        fsqrt.x fp4,fp4
        fmul.l  rd_r,fp4                        ; FP4 so far along each
        fcmp.d  rd_u+16,fp4
        fbgt    .no
        fcmp.d  rd_v+16,fp4
        fbgt    .no
        fmove.d fp4,rd_t
        fmove.x fp2,fp5                         ; the middle: r / sin(half) along between them
        fmul.d  half,fp5
        fsqrt.x fp5,fp5
        fmove.l rd_r,fp6
        fdiv.x  fp5,fp6
        fsub.l  rd_r,fp6                        ; … and the arc's own middle r nearer the corner
        fmove.d rd_u,fp0
        fadd.d  rd_v,fp0
        fmove.d rd_u+8,fp1
        fadd.d  rd_v+8,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fdiv.x  fp2,fp0
        fdiv.x  fp2,fp1
        fmul.x  fp6,fp0
        fadd.d  rd_px,fp0
        fmul.x  fp6,fp1
        fadd.d  rd_py,fp1
        fmove.l fp0,d6                          ; D6, D7 the point it goes through
        fmove.l fp1,d7
        lea     rd_u,a1
        bsr     .along
        movem.l d0-d1,rd_a
        move.l  a2,a0
        bsr     .cut
        lea     rd_v,a1
        bsr     .along
        movem.l d0-d1,rd_a+8
        move.l  a3,a0
        bsr     .cut
        bsr     item_after                      ; the arc as the first line is
        move.b  #T_ARC,IT_TYPE(a1)
        lea     rd_a,a0
        movem.l (a0),d0-d3
        movem.l d0-d3,IT_X1(a1)
        movem.l d6-d7,IT_X3(a1)
        bra.s   .yes
.sharp: fmove.d rd_px,fp0
        fmove.l fp0,d0
        fmove.d rd_py,fp0
        fmove.l fp0,d1
        lea     rd_u,a1
        move.l  a2,a0
        bsr     .cut
        lea     rd_v,a1
        move.l  a3,a0
        bsr     .cut
.yes:   movem.l (sp)+,d0-d7/a0-a4
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d7/a0-a4
        move.w  #0,ccr
        rts
; Line A0 from where they meet to its further end: which way and how far → A1 (three doubles), and
; which end that is (24(a1).l: 0 its first)
.ray:   lea     IT_X1(a0),a4
        moveq   #0,d0
        fmove.d zero,fp7
.end:   fmove.l (a4)+,fp0
        fsub.d  rd_px,fp0
        fmove.l (a4)+,fp1
        fsub.d  rd_py,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.x  fp7,fp2
        fble    .nearer
        fmove.x fp2,fp7
        fdiv.x  fp2,fp0
        fdiv.x  fp2,fp1
        fmove.d fp0,(a1)
        fmove.d fp1,8(a1)
        fmove.d fp2,16(a1)
        move.l  d0,24(a1)
.nearer:
        addq.l  #1,d0
        cmp.l   #2,d0
        blo.s   .end
        rts
; Where the arc touches the ray A1 → D0, D1
.along: fmove.d rd_t,fp0
        fmove.x fp0,fp1
        fmul.d  (a1),fp0
        fadd.d  rd_px,fp0
        fmul.d  8(a1),fp1
        fadd.d  rd_py,fp1
        fmove.l fp0,d0
        fmove.l fp1,d1
        rts
; Line A0's nearer end at D0, D1
.cut:   tst.l   24(a1)
        beq.s   .second
        movem.l d0-d1,IT_X1(a0)
        rts
.second:
        movem.l d0-d1,IT_X2(a0)
        rts

; ── Hatched ──────────────────────────────────────────────────────────────────

; What the lines chosen go round is hatched with the pattern D0 (0 no longer)
set_hatch:
        move.l  d0,d7
        moveq   #0,d5
        move.l  items,a2
        move.l  count,d6
        bra.s   .cnext
.check: tst.w   IT_CHOSEN(a2)
        beq.s   .cnot
        cmp.b   #T_DIM,IT_TYPE(a2)
        bhs.s   .cnot
        addq.l  #1,d5
.cnot:  lea     IT_SIZE(a2),a2
.cnext: subq.l  #1,d6
        bpl.s   .check
        tst.l   d5
        beq     .none
        tst.l   d7
        beq.s   .set
        bsr     all_round
        bne.s   .open
        bsr     new_group
.set:   move.l  items,a2                        ; (D0 the group)
        move.l  count,d6
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a2)
        beq.s   .not
        cmp.b   #T_DIM,IT_TYPE(a2)
        bhs.s   .not
        move.b  d0,IT_HATCH(a2)
        move.b  d7,IT_PATTERN(a2)
.not:   lea     IT_SIZE(a2),a2
.next:  subq.l  #1,d6
        bpl.s   .item
        bsr     changed
        bra     redraw
.open:  move.l  #txt_notround,msg
        bra.s   .beep
.none:  move.l  #txt_nohatch,msg
.beep:  bsr     beep
        bra     redraw

; A number no hatched part has → D0
new_group:
        movem.l d1/a0-a1,-(sp)
        lea     ha_done,a1
        move.w  #(256/4)-1,d0
.clear: clr.l   (a1)+
        dbf     d0,.clear
        lea     ha_done,a1
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  moveq   #0,d0
        move.b  IT_HATCH(a0),d0
        st      (a1,d0.l)
        lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        moveq   #1,d0
.look:  tst.b   (a1,d0.l)
        beq.s   .free
        addq.l  #1,d0
        cmp.l   #255,d0
        blo.s   .look
.free:  movem.l (sp)+,d1/a0-a1
        rts

; Do the lines and arcs chosen go all the way round: does an end of another meet each end? → Z set
all_round:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  items,a2
        move.l  count,d6
        bra.s   .next
.item:  bsr     .ends
        bne.s   .not
        lea     IT_X1(a2),a1
        moveq   #2-1,d5
.end:   move.l  (a1)+,d2                        ; as many ends there as make pairs
        move.l  (a1)+,d3
        moveq   #0,d4
        move.l  a2,-(sp)
        move.l  items,a2
        move.l  count,d7
        bra.s   .onext
.other: bsr     .ends
        bne.s   .onot
        cmp.l   IT_X1(a2),d2
        bne.s   .osecond
        cmp.l   IT_Y1(a2),d3
        bne.s   .osecond
        addq.l  #1,d4
.osecond:
        cmp.l   IT_X2(a2),d2
        bne.s   .onot
        cmp.l   IT_Y2(a2),d3
        bne.s   .onot
        addq.l  #1,d4
.onot:  lea     IT_SIZE(a2),a2
.onext: subq.l  #1,d7
        bpl.s   .other
        move.l  (sp)+,a2
        btst    #0,d4
        bne.s   .out                            ; (Z clear)
        dbf     d5,.end
.not:   lea     IT_SIZE(a2),a2
.next:  subq.l  #1,d6
        bpl.s   .item
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d7/a0-a2
        rts
; Is A2 a line or an arc that is chosen? → Z set
.ends:  tst.w   IT_CHOSEN(a2)
        beq.s   .no
        cmp.b   #T_LINE,IT_TYPE(a2)
        beq.s   .yes
        cmp.b   #T_ARC,IT_TYPE(a2)
.yes:   rts
.no:    moveq   #1,d0
        rts

; Every hatched part's lines, under all else
draw_hatches:
        movem.l d0-d7/a0-a6,-(sp)
        lea     ha_done,a1
        move.w  #(256/4)-1,d0
.clear: clr.l   (a1)+
        dbf     d0,.clear
        move.l  items,a4
        move.l  count,d6
        bra.s   .next
.item:  moveq   #0,d7
        move.b  IT_PATTERN(a4),d7
        beq.s   .not
        moveq   #0,d0
        move.b  IT_HATCH(a4),d0
        lea     ha_done,a1
        tst.b   (a1,d0.l)
        bne.s   .not
        move.l  a4,a0
        bsr     shown
        beq.s   .not
        st      (a1,d0.l)
        bsr     .part
.not:   lea     IT_SIZE(a4),a4
.next:  subq.l  #1,d6
        bpl.s   .item
        movem.l (sp)+,d0-d7/a0-a6
        rts
; The part D0, whose first line is A4, its pattern D7
.part:  movem.l d0-d7/a0-a4,-(sp)
        move.l  a4,a0
        bsr     style_of
        fmove.d c_hair,fp0                      ; (thinner than what it is in)
        fmul.d  v_ppm,fp0
        fcmp.d  c_half4,fp0
        fbge    .thin
        fmove.d c_half4,fp0
.thin:  fmove.d fp0,st_half
        clr.l   st_dash
        clr.w   em_draw
        clr.l   ha_n
        move.l  #ha_edge,em_to
        move.l  items,a0
        move.l  count,d5
        bra.s   .enext
.edges: tst.b   IT_PATTERN(a0)
        beq.s   .enot
        cmp.b   IT_HATCH(a0),d0
        bne.s   .enot
        bsr     walk
.enot:  lea     IT_SIZE(a0),a0
.enext: subq.l  #1,d5
        bpl.s   .edges
        fmove.d v_ppm,fp0                       ; three millimetres of paper apart, close ones half that
        fmul.d  three,fp0
        cmp.l   #4,d7
        bne.s   .apart
        fmul.d  half,fp0
.apart: fcmp.d  three,fp0                       ; (but so that they can be told apart)
        fbge    .seen
        fadd.x  fp0,fp0
        bra.s   .apart
.seen:  fmove.d fp0,ha_apart
        fmove.d c_root,fp0                      ; /: along (1, −1), across (1, 1)
        fmove.d fp0,ha_nx
        fmove.d fp0,ha_ny
        cmp.l   #2,d7
        beq.s   .other
        bsr     .lines
        cmp.l   #3,d7
        bne.s   .done
.other: fmove.d c_root,fp0                      ; \: along (1, 1), across (1, −1)
        fmove.d fp0,ha_nx
        fneg.x  fp0,fp0
        fmove.d fp0,ha_ny
        bsr     .lines
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
; Its lines across ha_nx, ha_ny: where each meets the edges, in order, and drawn from every other
.lines: movem.l d0-d7/a0-a4,-(sp)
        move.l  #$7FFFFFFF,d2                   ; D2, D3 the first and the last that can be seen
        move.l  #$80000001,d3
        move.l  clip_l,d0
        move.l  clip_t,d1
        bsr     .corner
        move.l  clip_r,d0
        bsr     .corner
        move.l  clip_b,d1
        bsr     .corner
        move.l  clip_l,d0
        bsr     .corner
        subq.l  #1,d2
        addq.l  #1,d3
        moveq   #0,d5                           ; D5 how many
        move.l  ha_cross,a1
        move.l  ha_edges,a0
        move.l  ha_n,d6
        bra     .edgen
.edge:  fmove.d (a0),fp0
        fmove.d 8(a0),fp1
        bsr     .across
        fmove.x fp0,fp4                         ; FP4, FP5 across and along at the one end, FP6, FP7
        fmove.x fp1,fp5                         ;   at the other
        fmove.d 16(a0),fp0
        fmove.d 24(a0),fp1
        bsr     .across
        fmove.x fp0,fp6
        fmove.x fp1,fp7
        fcmp.x  fp4,fp6
        fbeq    .edged
        fbgt    .up
        fmove.x fp4,fp0
        fmove.x fp6,fp4
        fmove.x fp0,fp6
        fmove.x fp5,fp0
        fmove.x fp7,fp5
        fmove.x fp0,fp7
.up:    fsub.x  fp5,fp7                         ; FP7 along for each across
        fmove.x fp6,fp0
        fsub.x  fp4,fp0
        fdiv.x  fp0,fp7
        fcmp.l  d3,fp4
        fbgt    .edged
        fcmp.l  d2,fp6
        fblt    .edged
        move.l  d2,d0                           ; the first at or after its one end
        fcmp.l  d2,fp4
        fble    .each
        fmove.l fp4,d0
        fcmp.l  d0,fp4
        fble    .each
        addq.l  #1,d0
.each:  cmp.l   d3,d0
        bgt.s   .edged
        fcmp.l  d0,fp6                          ; … and before the other
        fble    .edged
        cmp.l   #HA_CROSS,d5
        bhs.s   .edged
        fmove.l d0,fp0
        fsub.x  fp4,fp0
        fmul.x  fp7,fp0
        fadd.x  fp5,fp0
        fmul.d  c_sixteen,fp0
        move.l  d0,(a1)+
        fmove.l fp0,d1
        move.l  d1,(a1)+
        addq.l  #1,d5
        addq.l  #1,d0
        bra.s   .each
.edged: lea     32(a0),a0
.edgen: subq.l  #1,d6
        bpl     .edge
        bsr     .sort
        move.l  ha_cross,a1
.run:   tst.l   d5
        ble     .out
        move.l  (a1),d0                         ; the same line's: D4 how many
        move.l  a1,a2
        moveq   #0,d4
.same:  cmp.l   (a2),d0
        bne.s   .counted
        addq.l  #8,a2
        addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .same
.counted:
        sub.l   d4,d5
        btst    #0,d4                           ; (an odd number: it does not go all the way round there)
        bne.s   .skip
        fmove.l d0,fp6
        fmul.d  ha_apart,fp6
.pair:  move.l  4(a1),d1
        lea     ln,a3
        bsr     .place
        move.l  12(a1),d1
        bsr     .place
        bsr     seg
        lea     16(a1),a1
        subq.l  #2,d4
        bgt.s   .pair
.skip:  move.l  a2,a1
        bra.s   .run
.out:   movem.l (sp)+,d0-d7/a0-a4
        rts
; The place D1 along the line FP6 → (A3)+
.place: fmove.l d1,fp2
        fdiv.d  c_sixteen,fp2
        fmove.d ha_nx,fp0                       ; x = ox + across · nx + along · ny
        fmul.x  fp6,fp0
        fmove.d ha_ny,fp1
        fmul.x  fp2,fp1
        fadd.x  fp1,fp0
        fadd.d  v_ox,fp0
        fmove.d fp0,(a3)+
        fmove.d ha_ny,fp0                       ; y = oy + across · ny − along · nx
        fmul.x  fp6,fp0
        fmove.d ha_nx,fp1
        fmul.x  fp2,fp1
        fsub.x  fp1,fp0
        fadd.d  v_oy,fp0
        fmove.d fp0,(a3)+
        rts
; FP0, FP1 on the screen → FP0 which line it is on, FP1 how far along it
.across:
        fsub.d  v_ox,fp0
        fsub.d  v_oy,fp1
        fmove.x fp0,fp2
        fmul.d  ha_nx,fp2
        fmove.x fp1,fp3
        fmul.d  ha_ny,fp3
        fadd.x  fp3,fp2
        fdiv.d  ha_apart,fp2
        fmul.d  ha_ny,fp0
        fmul.d  ha_nx,fp1
        fsub.x  fp1,fp0
        fmove.x fp0,fp1
        fmove.x fp2,fp0
        rts
.corner:
        movem.l d1/d4,-(sp)
        fmove.l d0,fp0
        fmove.l d1,fp1
        bsr.s   .across
        fmove.l fp0,d4
        cmp.l   d2,d4
        bge.s   .least
        move.l  d4,d2
.least: cmp.l   d3,d4
        ble.s   .most
        move.l  d4,d3
.most:  movem.l (sp)+,d1/d4
        rts
; The D5 places at ha_cross in order: by their line, then along it (Shell's way)
.sort:  movem.l d0-d7/a0-a2,-(sp)
        move.l  ha_cross,a0
        move.l  d5,d7
.gap:   lsr.l   #1,d7                           ; D7 the gap
        beq.s   .sorted
        move.l  d7,d6                           ; D6 the one put in its place
.one:   cmp.l   d5,d6
        bhs.s   .gap
        movem.l (a0,d6.l*8),d0-d1
        move.l  d6,d4
.back:  move.l  d4,d3
        sub.l   d7,d3
        bmi.s   .here
        cmp.l   (a0,d3.l*8),d0
        bgt.s   .here
        blt.s   .move
        cmp.l   4(a0,d3.l*8),d1
        bge.s   .here
.move:  move.l  (a0,d3.l*8),(a0,d4.l*8)
        move.l  4(a0,d3.l*8),4(a0,d4.l*8)
        move.l  d3,d4
        bra.s   .back
.here:  movem.l d0-d1,(a0,d4.l*8)
        addq.l  #1,d6
        bra.s   .one
.sorted:
        movem.l (sp)+,d0-d7/a0-a2
        rts
; em_to: ln kept
ha_edge:
        movem.l d0/a0-a1,-(sp)
        move.l  ha_n,d0
        cmp.l   #HA_EDGES,d0
        bhs.s   .full
        addq.l  #1,ha_n
        lsl.l   #5,d0
        move.l  ha_edges,a1
        add.l   d0,a1
        lea     ln,a0
        moveq   #8-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
.full:  movem.l (sp)+,d0/a0-a1
        rts

; ── Layers ───────────────────────────────────────────────────────────────────


; Is item A0's layer shown? → Z clear; may it be chosen (shown, not locked)? → Z clear
shown:  move.l  d0,-(sp)
        bsr.s   layer_flags_of
        and.w   #LF_HIDDEN,d0
        eor.w   #LF_HIDDEN,d0
        movem.l (sp)+,d0                        ; (the flags kept)
        rts
choosable:
        move.l  d0,-(sp)
        bsr.s   layer_flags_of
        tst.w   d0
        seq     d0
        tst.b   d0
        movem.l (sp)+,d0
        rts
layer_flags_of:
        move.l  a1,-(sp)
        moveq   #0,d0
        move.b  IT_LAYER(a0),d0
        and.w   #LAYERS-1,d0
        lea     layer_flags,a1
        move.w  (a1,d0.l*2),d0
        move.l  (sp)+,a1
        rts

; Their names as they are at first, all shown
new_layers:
        movem.l d0-d1/a0-a2,-(sp)
        clr.w   cur_layer
        lea     layer_flags,a0
        moveq   #LAYERS-1,d0
.flag:  clr.w   (a0)+
        dbf     d0,.flag
        lea     txt_layer_names,a0
        lea     layer_names,a1
        moveq   #LAYERS-1,d1
.name:  move.l  a1,a2
.copy:  move.b  (a0)+,(a2)+
        bne.s   .copy
        lea     LAYER_NAME(a1),a1
        dbf     d1,.name
        movem.l (sp)+,d0-d1/a0-a2
        rts

; Layer D0's name → A0
layer_name:
        move.l  d0,-(sp)
        mulu.w  #LAYER_NAME,d0
        lea     layer_names,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; The menu of them as they are now
layer_menu:
        movem.l d0-d3/a0-a3,-(sp)
        lea     pop_layer,a2
        lea     layer_labels,a3
        moveq   #0,d3
.layer: move.w  #M_LAYER,d0
        add.w   d3,d0
        cmp.w   cur_layer,d3
        bne.s   .id
        or.w    #MENU_CHECKED,d0
.id:    move.w  d0,(a2)+
        move.l  a3,(a2)+
        move.l  a3,a1
        move.b  d3,d0
        add.b   #'1',d0
        move.b  d0,(a1)+
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.l  d3,d0
        bsr     layer_name
        bsr     append
        lea     layer_flags,a0
        move.w  (a0,d3.l*2),d1
        btst    #0,d1
        beq.s   .seen
        lea     txt_l_hidden,a0
        bsr     append
        bra.s   .free
.seen:  btst    #1,d1
        beq.s   .free
        lea     txt_l_locked,a0
        bsr     append
.free:  lea     48(a3),a3
        addq.l  #1,d3
        cmp.l   #LAYERS,d3
        blo.s   .layer
        move.w  cur_layer,d0                    ; the last ones are about the one drawn on
        lea     layer_flags,a0
        move.w  (a0,d0.w*2),d1
        move.w  #M_LOCK,d0
        btst    #1,d1
        beq.s   .loose
        or.w    #MENU_CHECKED,d0
.loose: move.w  d0,pop_lock
        movem.l (sp)+,d0-d3/a0-a3
        rts

; Layer D0 is drawn on, and shown; what is chosen goes there
take_layer:
        move.w  d0,cur_layer
        lea     layer_flags,a0
        move.w  (a0,d0.w*2),d1
        btst    #0,d1
        beq.s   .seen
        and.w   #LF_LOCKED,d1
        move.w  d1,(a0,d0.w*2)
        move.w  #1,stale
.seen:  bsr     how_many
        beq.s   .done
        moveq   #0,d2
        move.w  cur_layer,d0
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        cmp.b   IT_LAYER(a0),d0
        beq.s   .not
        move.b  d0,IT_LAYER(a0)
        moveq   #1,d2
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        tst.l   d2
        beq.s   .done
        bsr     changed
.done:  bsr     ticks
        bra     redraw

; The layer drawn on hidden, and the first one shown drawn on
hide_layer:
        moveq   #0,d0
        move.w  cur_layer,d0
        lea     layer_flags,a0
        moveq   #-1,d1
.look:  addq.l  #1,d1
        cmp.l   #LAYERS,d1
        bhs     nothing                         ; (the only one: it stays)
        cmp.l   d0,d1
        beq.s   .look
        btst    #0,1(a0,d1.l*2)
        bne.s   .look
        or.w    #LF_HIDDEN,(a0,d0.l*2)
        move.w  d1,cur_layer
layers_changed:
        moveq   #0,d0
        bsr     choose_all
        move.w  #1,modified
        move.w  #1,stale
        bsr     ticks
        bsr     make_title
        bra     redraw
; … no other one shown, or all
only_layer:
        lea     layer_flags,a0
        moveq   #0,d0
.each:  and.w   #LF_LOCKED,(a0,d0.l*2)
        cmp.w   cur_layer,d0
        beq.s   .this
        or.w    #LF_HIDDEN,(a0,d0.l*2)
.this:  addq.l  #1,d0
        cmp.l   #LAYERS,d0
        blo.s   .each
        bra.s   layers_changed
all_layers:
        lea     layer_flags,a0
        moveq   #LAYERS-1,d0
.each:  and.w   #LF_LOCKED,(a0)+
        dbf     d0,.each
        bra.s   layers_changed
lock_layer:
        lea     layer_flags,a0
        move.w  cur_layer,d0
        eor.w   #LF_LOCKED,(a0,d0.w*2)
        bra.s   layers_changed

; ── Asked for ────────────────────────────────────────────────────────────────

ASK_RADIUS      equ     1
ASK_ANGLE       equ     2
ASK_NAME        equ     3
ASK_PART        equ     4

; D0 = ASK_…, A0 = what there is to begin with: a line over the drawing asks for it
ask:    move.w  d0,asking
        lea     ask_buf,a1
        bsr     append
        move.w  #1,ask_fresh                    ; (the first letter typed is instead of it)
        bra     redraw

; A key while it asks (D1 the letter, D2 the key, D3 those held)
ask_key:
        cmp.l   #$E0,d2                         ; (Cmd, Shift … by themselves)
        bhs     none
        btst    #3,d3
        bne     .drop
        cmp.l   #KEY_ESC,d2
        beq     .drop
        cmp.l   #27,d1
        beq     .drop
        cmp.l   #KEY_RETURN,d2
        beq     .yes
        cmp.l   #KEY_ENTER,d2
        beq     .yes
        cmp.l   #13,d1
        beq     .yes
        lea     ask_buf,a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        cmp.l   #KEY_BACKSPACE,d2
        beq.s   .back
        cmp.l   #32,d1
        blo     none
        cmp.l   #126,d1
        bhi     none
        cmp.w   #ASK_PART,asking                ; (its file's name: some letters are not for that)
        bne.s   .may
        lea     not_in_names,a2
.not:   move.b  (a2)+,d0
        beq.s   .may
        cmp.b   d0,d1
        bne.s   .not
        bra     nothing
.may:   tst.w   ask_fresh
        beq.s   .on
        clr.w   ask_fresh
        move.l  a0,a1
.on:    move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #LAYER_NAME-2,d0
        bhs     nothing
        move.b  d1,(a1)+
        clr.b   (a1)
        bra     redraw
.back:  clr.w   ask_fresh
        cmp.l   a0,a1
        beq     nothing
        clr.b   -(a1)
        bra     redraw
.drop:  clr.w   asking
        bra     redraw
.yes:   move.w  asking,d7
        clr.w   asking
        cmp.w   #ASK_NAME,d7
        beq.s   .name
        cmp.w   #ASK_PART,d7
        beq     part_named
        lea     ask_buf,a0
        bsr     read_number
        bne     nothing
        tst.b   (a0)
        bne     nothing
        cmp.w   #ASK_ANGLE,d7
        beq.s   .angle
        tst.l   d0
        bmi     nothing
        move.l  d0,round_r
        bra     round_corner
.angle: move.l  d0,turn_a
        bra     turn_by
.name:  tst.b   ask_buf
        beq     nothing
        moveq   #0,d0
        move.w  cur_layer,d0
        bsr     layer_name
        move.l  a0,a1
        lea     ask_buf,a0
        bsr     append
        bra     layers_changed

ask_radius:
        bsr     how_many
        beq     nothing
        lea     line,a1
        move.l  round_r,d0
        bsr     put_mm
        clr.b   (a1)
        lea     line,a0
        moveq   #ASK_RADIUS,d0
        bra     ask
ask_angle:
        bsr     how_many
        beq     nothing
        lea     line,a1
        move.l  turn_a,d0
        bsr     put_hundredths
        clr.b   (a1)
        lea     line,a0
        moveq   #ASK_ANGLE,d0
        bra     ask
ask_name:
        moveq   #0,d0
        move.w  cur_layer,d0
        bsr     layer_name
        moveq   #ASK_NAME,d0
        bra     ask

; The line that asks, over the drawing's top
draw_ask:
        tst.w   asking
        beq     .not
        lea     line,a1
        lea     txt_ask_radius,a0
        cmp.w   #ASK_RADIUS,asking
        beq.s   .what
        lea     txt_ask_angle,a0
        cmp.w   #ASK_ANGLE,asking
        beq.s   .what
        lea     txt_ask_part,a0
        cmp.w   #ASK_PART,asking
        beq.s   .what
        lea     txt_ask_name,a0
.what:  bsr     append
        lea     ask_buf,a0
        bsr     append
        move.b  #'_',(a1)+
        clr.b   (a1)
        lea     line,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d6
        move.l  clip_l,d1
        add.l   #12,d1
        move.l  clip_t,d2
        addq.l  #8,d2
        move.l  d6,d3
        add.l   #20,d3
        moveq   #20,d4
        moveq   #0,d5
        move.b  ramp_accent+16,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #C_PAPER,d5
        rom     ROM_GFXFILL
        add.l   #9,d1
        addq.l  #5,d2
        lea     line,a0
        moveq   #0,d3
        move.b  ramp_ink+16,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.not:   rts

; ── A number typed with something chosen ─────────────────────────────────────

; "a,b": moved so far along and up; "a<b" so far at an angle; "<b" turned; "a" alone: how long the one
; line is, or the one circle's radius
typed_chosen:
        lea     typed,a0
        cmp.b   #'<',(a0)
        beq     .turn
        bsr     read_number
        bne     .bad
        move.l  d0,d4
        move.b  (a0)+,d1
        beq     .long
        move.b  d1,d6
        bsr     read_number
        bne     .bad
        tst.b   (a0)
        bne     .bad
        move.l  d0,d5
        cmp.b   #',',d6
        beq.s   .move
        cmp.b   #'<',d6
        bne     .bad
        fmove.l d5,fp2
        fdiv.d  c_radians,fp2
        fcos.x  fp2,fp0
        fsin.x  fp2,fp1
        fmul.l  d4,fp0
        fmul.l  d4,fp1
        fmove.l fp0,d4
        fmove.l fp1,d5
.move:  clr.b   typed
        jsr     move_all
        bsr     changed
        bra     redraw
.turn:  addq.l  #1,a0
        bsr     read_number
        bne     .bad
        tst.b   (a0)
        bne     .bad
        clr.b   typed
        bra     turn_by
.long:  clr.b   typed
        tst.l   d4
        ble     nothing
        bsr     chosen_one
        bne     nothing
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq.s   .may
        cmp.b   #T_LINE,IT_TYPE(a0)
        bne     nothing
.may:   jsr     join_note                       ; (what is on it goes along)
        move.l  a0,jo_lead
        lea     jo_new,a1
        jsr     one_item
        lea     jo_new,a0
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq.s   .radius
        fmove.l IT_X2(a0),fp0
        fsub.l  IT_X1(a0),fp0
        fmove.l IT_Y2(a0),fp1
        fsub.l  IT_Y1(a0),fp1
        bsr     unit
        fmul.l  d4,fp0
        fadd.l  IT_X1(a0),fp0
        fmove.l fp0,d0
        fmul.l  d4,fp1
        fadd.l  IT_Y1(a0),fp1
        fmove.l fp1,d1
        movem.l d0-d1,IT_X2(a0)
        bra.s   .done
.radius:
        move.l  d4,IT_X2(a0)
.done:  jsr     point_put
        bsr     changed
        bra     redraw
.bad:   clr.b   typed
        bra     nothing
