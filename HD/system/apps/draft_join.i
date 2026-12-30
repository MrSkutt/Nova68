; draft_join.i — Draft: what belongs together. An arrow goes from one thing to another, round its own
; corners or straight, and its ends go along when what they are on is moved, made larger, mirrored or
; turned. Items with the same number in IT_GROUP are chosen as one. A text in the middle of a box (a
; rectangle, a circle, a group) goes with the box.
;
; Nothing in a drawing says what an end is on: it is on what goes through its place. So whatever is
; copied, taken back or saved needs no telling, and an arrow drawn to a line's end is on that line.
;
;   route       A0 = an arrow: where it goes, in ar_pts
;   join_note   before what is chosen is changed: the arrows' ends that are to go along (jo_list)
;   box_of      A0 = an item: how far the box it is, or its group, goes
;
; An arrow (T_ARROW): IT_X1, IT_Y1 where it comes from, IT_X2, IT_Y2 where it goes, IT_X3 how far its
; middle part is moved aside from where it would be, and IT_Y3 its looks (AR_…).

AR_WAY1         equ     0                       ; bits 0–1 which way it leaves its first end (0 to the right,
AR_KNOWN1       equ     2                       ;   1 up, 2 left, 3 down), if bit 2 is set (else as it suits),
AR_WAY2         equ     3                       ;   3–5 the same of its other end,
AR_STRAIGHT     equ     6                       ;   6 no corners, 7 a head at both ends, 8 none at all
AR_BOTH         equ     7
AR_PLAIN        equ     8
AR_ALL          equ     $1FF
AR_STUB         equ     500                     ; five millimetres of paper out from a box before it turns
JOINS_MAX       equ     512
NEAR_ON         equ     4                       ; so near a line, in hundredths of a millimetre, is on it

; ── Boxes ────────────────────────────────────────────────────────────────────

; Item A0, a line, a rectangle, a circle or an arc → D0, D1, D2, D3 its left, bottom, right, top; Z
; clear if it is something else
item_box:
        cmp.b   #T_ARC,IT_TYPE(a0)
        beq.s   .arc
        bhi.s   .no
        movem.l IT_X1(a0),d0-d3
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq.s   .circle
        bsr.s   .order
.yes:   cmp.w   d0,d0
        rts
.no:    move.w  #0,ccr
        rts
.circle:
        move.l  d1,d3
        add.l   d2,d3
        sub.l   d2,d1
        move.l  d0,-(sp)
        sub.l   d2,d0
        add.l   (sp)+,d2
        bra.s   .yes
.order: cmp.l   d0,d2
        bge.s   .xs
        exg     d0,d2
.xs:    cmp.l   d1,d3
        bge.s   .ys
        exg     d1,d3
.ys:    rts
.arc:   movem.l IT_X1(a0),d0-d3                 ; its ends, and those of its circle's quarters it goes by
        bsr.s   .order
        movem.l d4-d6/a1,-(sp)
        lea     jo_cu,a1
        jsr     curve_of
        bne.s   .flat
        tst.l   CU_KIND(a1)
        beq.s   .flat
        moveq   #0,d4
.quarter:
        fmove.d CU_X(a1),fp0
        fmove.d CU_Y(a1),fp1
        fmove.d CU_R(a1),fp2
        btst    #1,d4
        beq.s   .plus
        fneg.x  fp2,fp2
.plus:  btst    #0,d4
        bne.s   .up
        fadd.x  fp2,fp0
        bra.s   .there
.up:    fadd.x  fp2,fp1
.there: fmove.l fp0,d5
        fmove.l fp1,d6
        jsr     curve_along
        fcmp.d  CU_LEN(a1),fp0
        fbgt    .next
        cmp.l   d0,d5
        bge.s   .left
        move.l  d5,d0
.left:  cmp.l   d2,d5
        ble.s   .right
        move.l  d5,d2
.right: cmp.l   d1,d6
        bge.s   .low
        move.l  d6,d1
.low:   cmp.l   d3,d6
        ble.s   .next
        move.l  d6,d3
.next:  addq.l  #1,d4
        cmp.l   #4,d4
        blo.s   .quarter
.flat:  movem.l (sp)+,d4-d6/a1
        cmp.w   d0,d0
        rts

; Each group's box in gb_box (its left greater than its right: no such group), if anything is changed
group_boxes:
        tst.w   gb_old
        bne.s   .old
        rts
.old:   movem.l d0-d7/a0-a1,-(sp)
        clr.w   gb_old
        lea     gb_box,a1
        move.w  #256-1,d7
.clear: move.l  #$7FFFFFFF,(a1)+
        move.l  #$7FFFFFFF,(a1)+
        move.l  #$80000001,(a1)+
        move.l  #$80000001,(a1)+
        dbf     d7,.clear
        move.l  items,a0
        move.l  count,d7
        bra.s   .next
.item:  moveq   #0,d4
        move.b  IT_GROUP(a0),d4
        beq.s   .not
        jsr     shown
        beq.s   .not
        bsr     item_box
        bne.s   .not
        lsl.l   #4,d4
        lea     gb_box,a1
        add.l   d4,a1
        cmp.l   (a1),d0
        bge.s   .left
        move.l  d0,(a1)
.left:  cmp.l   4(a1),d1
        bge.s   .low
        move.l  d1,4(a1)
.low:   cmp.l   8(a1),d2
        ble.s   .right
        move.l  d2,8(a1)
.right: cmp.l   12(a1),d3
        ble.s   .not
        move.l  d3,12(a1)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d7
        bpl.s   .item
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The box item A0 is, or is a part of: a rectangle, a circle, a group → D0, D1, D2, D3 its left, bottom,
; right, top; Z clear if it is none
box_of: tst.b   IT_GROUP(a0)
        bne.s   .group
        cmp.b   #T_RECT,IT_TYPE(a0)
        beq     item_box
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq     item_box
.no:    move.w  #0,ccr
        rts
.group: bsr     group_boxes
        move.l  a1,-(sp)
        moveq   #0,d0
        move.b  IT_GROUP(a0),d0
        lsl.l   #4,d0
        lea     gb_box,a1
        movem.l (a1,d0.l),d0-d3
        move.l  (sp)+,a1
        cmp.l   d0,d2
        blt.s   .no
        cmp.w   d0,d0
        rts

; Its middle → D0, D1; Z clear if it is no box
box_middle:
        movem.l d2-d3,-(sp)
        bsr.s   box_of
        bne.s   .no
        add.l   d2,d0
        asr.l   #1,d0
        add.l   d3,d1
        asr.l   #1,d1
        cmp.w   d0,d0
.no:    movem.l (sp)+,d2-d3                     ; (the flags kept)
        rts

; Is D0, D1 within a rounding of D2, D3? → Z set
same_place:
        movem.l d4-d5,-(sp)
        move.l  d0,d4
        sub.l   d2,d4
        addq.l  #2,d4
        cmp.l   #4,d4
        bhi.s   .no
        move.l  d1,d4
        sub.l   d3,d4
        addq.l  #2,d4
        cmp.l   #4,d4
        bhi.s   .no
        cmp.w   d0,d0
.no:    movem.l (sp)+,d4-d5
        rts

; The box with its middle at D0, D1 → A0 an item of it, Z clear if there is one
box_about:
        movem.l d0-d5,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        move.l  items,a0
        bra.s   .next
.item:  cmp.b   #T_ARC,IT_TYPE(a0)
        bhi.s   .not
        jsr     shown
        beq.s   .not
        bsr.s   box_middle
        bne.s   .not
        move.l  d4,d2
        move.l  d5,d3
        bsr.s   same_place
        beq.s   .found
.not:   lea     IT_SIZE(a0),a0
.next:  move.l  a0,d0
        sub.l   items,d0
        lsr.l   #5,d0
        cmp.l   count,d0
        blo.s   .item
        movem.l (sp)+,d0-d5
        cmp.w   d0,d0
        rts
.found: movem.l (sp)+,d0-d5
        move.w  #0,ccr
        rts

; The text in the middle of the box about D0, D1 → A0, Z clear if there is one
text_in:
        movem.l d2-d4,-(sp)
        move.l  items,a0
        move.l  count,d4
        bra.s   .next
.item:  bsr.s   middle_text
        bne.s   .not
        jsr     shown
        beq.s   .not
        movem.l IT_X1(a0),d2-d3
        bsr     same_place
        beq.s   .found
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d4
        bpl.s   .item
        movem.l (sp)+,d2-d4
        cmp.w   d0,d0
        rts
.found: movem.l (sp)+,d2-d4
        move.w  #0,ccr
        rts

; Is item A0 a text with its middle at its place? → Z set
middle_text:
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .no
        cmp.b   #S_MIDDLE,IT_STYLE(a0)
.no:    rts

; ── What a place is on ───────────────────────────────────────────────────────

; Is D0, D1 on item A0's line? → Z set
on_it:  movem.l d0-d6/a1,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        cmp.b   #T_ARC,IT_TYPE(a0)
        beq.s   .curve
        bhi     .no
        bsr     item_box
        sub.l   #NEAR_ON,d0                     ; (outside it all: soon seen)
        cmp.l   d0,d4
        blt     .no
        sub.l   #NEAR_ON,d1
        cmp.l   d1,d5
        blt     .no
        add.l   #NEAR_ON,d2
        cmp.l   d2,d4
        bgt     .no
        add.l   #NEAR_ON,d3
        cmp.l   d3,d5
        bgt     .no
        cmp.b   #T_RECT,IT_TYPE(a0)
        bne.s   .curve
        sub.l   d4,d2
        cmp.l   #2*NEAR_ON,d2
        ble.s   .yes
        sub.l   d5,d3
        cmp.l   #2*NEAR_ON,d3
        ble.s   .yes
        sub.l   d0,d4
        cmp.l   #2*NEAR_ON,d4
        ble.s   .yes
        sub.l   d1,d5
        cmp.l   #2*NEAR_ON,d5
        bgt.s   .no
.yes:   movem.l (sp)+,d0-d6/a1
        cmp.w   d0,d0
        rts
.curve: lea     jo_cu,a1
        moveq   #0,d0
        jsr     curve_of
        bne.s   .no
        fmove.l d4,fp0
        fmove.l d5,fp1
        jsr     curve_along
        jsr     curve_within
        jsr     curve_place
        fsub.l  d4,fp0
        fabs.x  fp0,fp0
        fcmp.d  c_on,fp0
        fbgt    .no
        fsub.l  d5,fp1
        fabs.x  fp1,fp1
        fcmp.d  c_on,fp1
        fble    .yes
.no:    movem.l (sp)+,d0-d6/a1
        move.w  #0,ccr
        rts

; The item the place D0, D1 is on: a box's rather than a line alone → A0, Z clear if there is one
find_on:
        movem.l d2/a1-a2,-(sp)
        sub.l   a1,a1
        sub.l   a2,a2
        move.l  items,a0
        move.l  count,d2
        bra.s   .next
.item:  cmp.b   #T_ARC,IT_TYPE(a0)
        bhi.s   .not
        jsr     shown
        beq.s   .not
        bsr     on_it
        bne.s   .not
        move.l  a0,a2
        tst.b   IT_GROUP(a0)
        bne.s   .box
        cmp.b   #T_RECT,IT_TYPE(a0)
        beq.s   .box
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        bne.s   .not
.box:   move.l  a0,a1
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d2
        bpl.s   .item
        move.l  a1,a0
        cmp.l   #0,a1
        bne.s   .done
        move.l  a2,a0
        cmp.l   #0,a2
.done:  movem.l (sp)+,d2/a1-a2                  ; (the flags kept)
        rts

; Which way out of A0's box its edge at D0, D1 is → D2 (AR_WAY1's), Z clear if it is no box
way_at: movem.l d0-d1/d3-d5,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        bsr     box_of
        bne     .no
        fmove.l d2,fp2
        fsub.l  d0,fp2
        fcmp.d  one,fp2
        fblt    .no
        fmove.l d3,fp3
        fsub.l  d1,fp3
        fcmp.d  one,fp3
        fblt    .no
        fmove.l d4,fp0                          ; how far from its middle, each as a part of its size
        fadd.x  fp0,fp0
        fsub.l  d0,fp0
        fsub.l  d2,fp0
        fmove.l d5,fp1
        fadd.x  fp1,fp1
        fsub.l  d1,fp1
        fsub.l  d3,fp1
        fabs.x  fp0,fp4
        fmul.x  fp3,fp4
        fabs.x  fp1,fp5
        fmul.x  fp2,fp5
        fcmp.x  fp5,fp4
        fblt    .upright
        moveq   #0,d2
        ftst.x  fp0
        fbge    .yes
        moveq   #2,d2
        bra.s   .yes
.upright:
        moveq   #1,d2
        ftst.x  fp1
        fbge    .yes
        moveq   #3,d2
.yes:   movem.l (sp)+,d0-d1/d3-d5
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d1/d3-d5
        move.w  #0,ccr
        rts

; Arrow A0's ways out of the boxes its ends are on (an end that is on none: as it was)
aim:    movem.l d0-d3/a0/a2,-(sp)
        move.l  a0,a2
        moveq   #0,d3
.end:   movem.l IT_X1(a2,d3.l*8),d0-d1
        bsr     find_on
        beq.s   .next
        bsr     way_at
        bne.s   .next
        bsr.s   set_way
.next:  addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .end
        movem.l (sp)+,d0-d3/a0/a2
        rts

; Arrow A2's end D3 leaves the way D2; … or as it suits
set_way:
        bsr.s   no_way
        movem.l d0-d1,-(sp)
        move.l  d3,d1
        mulu.w  #AR_WAY2,d1
        move.l  d2,d0
        or.l    #1<<AR_KNOWN1,d0
        lsl.l   d1,d0
        or.l    d0,IT_Y3(a2)
        movem.l (sp)+,d0-d1
        rts
no_way: movem.l d0-d1,-(sp)
        move.l  d3,d1
        mulu.w  #AR_WAY2,d1
        moveq   #7,d0
        lsl.l   d1,d0
        not.l   d0
        and.l   d0,IT_Y3(a2)
        movem.l (sp)+,d0-d1
        rts

; ── From box to box ──────────────────────────────────────────────────────────

; The box D0, D1 is in, for an arrow: the smallest, but not one with others in it (a frame round them) →
; A0 an item of it, Z clear if there is one
box_at: movem.l d0-d7/a1-a2,-(sp)
        move.l  d0,d6
        move.l  d1,d7
        sub.l   a2,a2
        bsr     none_seen
        move.l  items,a0
        move.l  count,d5
        bra.s   .next
.item:  bsr     .abox
        bne.s   .not
        cmp.l   d0,d6
        blt.s   .not
        cmp.l   d2,d6
        bgt.s   .not
        cmp.l   d1,d7
        blt.s   .not
        cmp.l   d3,d7
        bgt.s   .not
        cmp.l   #0,a2
        beq.s   .takes
        fcmp.d  jo_area,fp0
        fbge    .not
.takes: fmove.d fp0,jo_area
        movem.l d0-d3,jo_in
        move.l  a0,a2
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d5
        bpl.s   .item
        cmp.l   #0,a2
        beq.s   .none
        bsr     none_seen
        lea     jo_in,a1
        move.l  items,a0
        move.l  count,d5
        bra.s   .inext
.inner: bsr.s   .abox
        bne.s   .inot
        fcmp.d  jo_area,fp0
        fbge    .inot
        cmp.l   (a1),d0
        blt.s   .inot
        cmp.l   4(a1),d1
        blt.s   .inot
        cmp.l   8(a1),d2
        bgt.s   .inot
        cmp.l   12(a1),d3
        ble.s   .none
.inot:  lea     IT_SIZE(a0),a0
.inext: subq.l  #1,d5
        bpl.s   .inner
        move.l  a2,a0
        movem.l (sp)+,d0-d7/a1-a2
        move.w  #0,ccr
        rts
.none:  movem.l (sp)+,d0-d7/a1-a2
        cmp.w   d0,d0
        rts
; Is A0 a box not looked at yet? → Z set, D0 to D3 it, FP0 its area
.abox:  cmp.b   #T_ARC,IT_TYPE(a0)
        bhi.s   .no
        jsr     shown
        beq.s   .no
        moveq   #0,d0
        move.b  IT_GROUP(a0),d0
        beq.s   .alone
        move.l  a1,-(sp)
        lea     jo_seen,a1
        add.l   d0,a1
        tst.b   (a1)
        st      (a1)
        move.l  (sp)+,a1                        ; (the flags kept)
        bne.s   .no
.alone: bsr     box_of
        bne.s   .no
        fmove.l d2,fp0
        fsub.l  d0,fp0
        fmove.l d3,fp1
        fsub.l  d1,fp1
        fmul.x  fp1,fp0
        fcmp.d  one,fp0
        fblt    .no
        cmp.w   d0,d0
        rts
.no:    move.w  #0,ccr
        rts

none_seen:
        movem.l d0/a0,-(sp)
        lea     jo_seen,a0
        move.w  #(256/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        movem.l (sp)+,d0/a0
        rts

; Which side of A0's box looks at the box jo_to: where there is more between them, over it or beside it → D2
facing: movem.l d0-d1/d3-d7/a1-a3,-(sp)
        moveq   #0,d2
        bsr     box_of
        lea     jo_to,a1
        movem.l (a1),d4-d7
        move.l  d2,a2                           ; A2, A3 the widths and the heights of both
        sub.l   d0,a2
        add.l   d6,a2
        sub.l   d4,a2
        move.l  d3,a3
        sub.l   d1,a3
        add.l   d7,a3
        sub.l   d5,a3
        add.l   d4,d6                           ; D6, D7 twice as far as from middle to middle
        sub.l   d0,d6
        sub.l   d2,d6
        add.l   d5,d7
        sub.l   d1,d7
        sub.l   d3,d7
        move.l  d6,d0
        bpl.s   .xok
        neg.l   d0
.xok:   sub.l   a2,d0
        move.l  d7,d1
        bpl.s   .yok
        neg.l   d1
.yok:   sub.l   a3,d1
        cmp.l   d1,d0
        ble.s   .upright
        moveq   #0,d2
        tst.l   d6
        bpl.s   .done
        moveq   #2,d2
        bra.s   .done
.upright:
        moveq   #1,d2
        tst.l   d7
        bpl.s   .done
        moveq   #3,d2
.done:  movem.l (sp)+,d0-d1/d3-d7/a1-a3
        rts

; The middle of A0's box's side D2 → D0, D1; of a group where its own lines are, straight out from its
; middle
side_point:
        movem.l d2-d7/a0-a1,-(sp)
        move.l  d2,d7
        bsr     box_of
        move.l  d0,d4                           ; D4, D5 its middle
        add.l   d2,d4
        asr.l   #1,d4
        move.l  d1,d5
        add.l   d3,d5
        asr.l   #1,d5
        btst    #0,d7
        bne.s   .upright
        btst    #1,d7
        bne.s   .left
        move.l  d2,d0
.left:  move.l  d5,d1
        bra.s   .side
.upright:
        btst    #1,d7
        bne.s   .low
        move.l  d3,d1
.low:   move.l  d4,d0
.side:  tst.b   IT_GROUP(a0)
        beq     .done
        movem.l d0-d1,-(sp)
        bsr     keep_view3
        fmove.d one,fp0                         ; a pixel a hundredth of a millimetre
        fmove.d fp0,v_scale
        fmove.d fp0,v_ppm
        fmove.d zero,fp0
        fmove.d fp0,v_ox
        fmove.d fp0,v_oy
        move.w  d7,jo_way
        fmove.l d4,fp0
        btst    #0,d7
        bne.s   .across
        fmove.l d5,fp0
        fneg.x  fp0,fp0
.across:
        fmove.d fp0,jo_v
        fmove.d c_huge,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,jo_best
        move.l  em_to,-(sp)
        move.w  em_draw,-(sp)
        clr.w   em_draw
        move.l  #ray_line,em_to
        move.b  IT_GROUP(a0),d3
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  cmp.b   IT_GROUP(a0),d3
        bne.s   .not
        cmp.b   #T_ARC,IT_TYPE(a0)
        bhi.s   .not
        jsr     shown
        beq.s   .not
        jsr     walk
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        move.w  (sp)+,em_draw
        move.l  (sp)+,em_to
        bsr     back_view3
        movem.l (sp)+,d0-d1
        fmove.d jo_best,fp0
        fmove.d c_huge,fp1
        fneg.x  fp1,fp1
        fcmp.x  fp1,fp0
        fble    .done                           ; (nothing there: its box's side)
        btst    #1,d7
        beq.s   .plus
        fneg.x  fp0,fp0
.plus:  btst    #0,d7
        bne.s   .up
        fmove.l fp0,d0
        bra.s   .done
.up:    fmove.l fp0,d1
.done:  movem.l (sp)+,d2-d7/a0-a1
        rts

; em_to: where the line ln meets the ray, if that is further out than jo_best
ray_line:
        move.l  d0,-(sp)
        move.w  jo_way,d0
        btst    #0,d0
        bne.s   .up
        fmove.d ln,fp0                          ; FP0, FP2 its ends along the ray, FP1, FP3 beside it
        fmove.d ln+8,fp1
        fmove.d ln+16,fp2
        fmove.d ln+24,fp3
        bra.s   .way
.up:    fmove.d ln+8,fp0
        fneg.x  fp0,fp0
        fmove.d ln,fp1
        fmove.d ln+24,fp2
        fneg.x  fp2,fp2
        fmove.d ln+16,fp3
.way:   btst    #1,d0
        beq.s   .plus
        fneg.x  fp0,fp0
        fneg.x  fp2,fp2
.plus:  fsub.d  jo_v,fp1
        fsub.d  jo_v,fp3
        fabs.x  fp1,fp4                         ; (an end on it)
        fcmp.d  one,fp4
        fbgt    .second
        fmove.x fp0,fp5
        bsr.s   .best
.second:
        fabs.x  fp3,fp4
        fcmp.d  one,fp4
        fbgt    .cross
        fmove.x fp2,fp5
        bsr.s   .best
.cross: fmove.x fp1,fp4
        fmul.x  fp3,fp4
        ftst.x  fp4
        fbge    .done
        fmove.x fp1,fp4
        fsub.x  fp3,fp4
        fdiv.x  fp4,fp1
        fsub.x  fp0,fp2
        fmul.x  fp1,fp2
        fadd.x  fp0,fp2
        fmove.x fp2,fp5
        bsr.s   .best
.done:  move.l  (sp)+,d0
        rts
.best:  fcmp.d  jo_best,fp5
        fble    .not
        fmove.d fp5,jo_best
.not:   rts

keep_view3:
        movem.l d0/a0-a1,-(sp)
        lea     vk_view3,a1
        jmp     view_into
back_view3:
        movem.l d0/a0-a1,-(sp)
        lea     vk_view3,a1
        jmp     view_from

; Arrow A0 (its ends the places pressed) from the box jo_a and to the box jo_b, an item's number + 1
; each or 0: to the sides of them that look at each other; and its ways
arrow_ends:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        move.l  jo_a,d0
        beq.s   .last
        move.l  jo_b,d1
        lea     IT_X2(a2),a1
        bsr.s   .looks
        bsr.s   .side
        movem.l d0-d1,IT_X1(a2)
.last:  move.l  jo_b,d0
        beq.s   .aimed
        move.l  jo_a,d1
        lea     IT_X1(a2),a1
        bsr.s   .looks
        bsr.s   .side
        movem.l d0-d1,IT_X2(a2)
.aimed: move.l  a2,a0
        bsr     aim
        movem.l (sp)+,d0-d2/a0-a2
        rts
.side:  bsr.s   item_no
        bsr     facing
        bra     side_point
; jo_to: the box number D1, or if it is 0 the place at A1
.looks: tst.l   d1
        beq.s   look_at
        movem.l d0-d3/a0,-(sp)
        move.l  d1,d0
        bsr.s   item_no
        bsr     box_of
        movem.l d0-d3,jo_to
        movem.l (sp)+,d0-d3/a0
        rts
look_at:
        move.l  (a1),jo_to
        move.l  4(a1),jo_to+4
        move.l  (a1),jo_to+8
        move.l  4(a1),jo_to+12
        rts
; Item number D0 − 1 → A0
item_no:
        move.l  d0,-(sp)
        subq.l  #1,d0
        lsl.l   #5,d0
        move.l  items,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Is it an arrow's end the pointer is about: the tool's, or one that is dragged? → Z set
arrow_end:
        cmp.w   #T_ARROW,tool
        beq.s   .done
        cmp.w   #D_POINT,doing
        bne.s   .done
        cmp.w   #2,grabbed
        bhs.s   .no
        move.l  a0,-(sp)
        jsr     chosen_one
        bne.s   .none
        cmp.b   #T_ARROW,IT_TYPE(a0)
.none:  move.l  (sp)+,a0                        ; (the flags kept)
.done:  rts
.no:    move.w  #0,ccr
        rts

; The pointer is raw_x, raw_y: in a box, and not close to a place of its own (or only its middle)? Then the
; arrow is to go to the box as it is → sn_box. Close is half as near as else: a box is often a small one
box_here:
        movem.l d0-d1/a0,-(sp)
        bsr.s   arrow_end
        bne.s   .done
        tst.w   sn_kind
        beq.s   .in
        cmp.w   #3,sn_kind
        beq.s   .in
        fmove.l sn_tol,fp0
        fmul.d  half,fp0
        fmul.x  fp0,fp0
        fcmp.d  sn_best,fp0
        fbge    .done
.in:    move.l  raw_x,d0
        move.l  raw_y,d1
        bsr     box_at
        beq.s   .done
        clr.w   sn_kind
        move.l  a0,d0
        sub.l   items,d0
        lsr.l   #5,d0
        addq.l  #1,d0
        tst.w   n                               ; (the one it comes from: no)
        beq.s   .takes
        cmp.l   ar_from,d0
        beq.s   .done
.takes: move.l  d0,sn_box
.done:  movem.l (sp)+,d0-d1/a0
        rts

; A group's middle is a place to go to as well, but not while something is moved
near_groups:
        cmp.w   #D_MOVE,doing
        bhs.s   .not
        movem.l d0-d3/a0,-(sp)
        bsr     group_boxes
        lea     gb_box+16,a0
        move.w  #255-1,d3
.each:  move.l  (a0),d0
        cmp.l   8(a0),d0
        bgt.s   .next
        add.l   8(a0),d0
        asr.l   #1,d0
        move.l  4(a0),d1
        add.l   12(a0),d1
        asr.l   #1,d1
        moveq   #3,d2
        jsr     try
.next:  lea     16(a0),a0
        dbf     d3,.each
        movem.l (sp)+,d0-d3/a0
.not:   rts

; A frame round the box the arrow is to go to, and the one it comes from
box_signs:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  sn_box,d0
        bsr.s   .frame
        cmp.w   #T_ARROW,tool
        bne.s   .done
        tst.w   n
        beq.s   .done
        move.l  ar_from,d0
        bsr.s   .frame
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
.frame: tst.l   d0
        beq.s   .none
        bsr     item_no
        bsr     box_of
        bne.s   .none
        move.l  d2,d6
        move.l  d1,d7
        move.l  d3,d1
        jsr     to_pixel
        move.l  d0,d4
        move.l  d1,d5
        move.l  d6,d0
        move.l  d7,d1
        jsr     to_pixel
        move.l  d0,d3
        sub.l   d4,d3
        addq.l  #7,d3
        move.l  d1,d0
        sub.l   d5,d0
        addq.l  #7,d0
        move.l  d4,d1
        subq.l  #3,d1
        move.l  d5,d2
        subq.l  #3,d2
        move.l  d0,d4
        moveq   #0,d5
        move.b  ramp_mark+16,d5
        rom     ROM_GFXFRAME
.none:  rts

; The arrow's tool pressed at the pointer's place, or let go there
arrow_place:
        movem.l d0-d3/a0,-(sp)
        clr.b   typed
        tst.w   n
        bne.s   .last
        move.l  cur_x,pts
        move.l  cur_y,pts+4
        move.l  sn_box,ar_from
        move.w  #1,n
        bra.s   .done
.last:  move.l  ar_from,d0                      ; (in the box it comes from: no)
        beq.s   .makes
        tst.l   sn_box
        bne.s   .makes
        bsr     item_no
        bsr     box_of
        cmp.l   raw_x,d0
        bge.s   .makes
        cmp.l   raw_x,d2
        ble.s   .makes
        cmp.l   raw_y,d1
        bge.s   .makes
        cmp.l   raw_y,d3
        bgt.s   .no
.makes: jsr     make_ghost
        lea     ghost,a0
        movem.l IT_X1(a0),d0-d3
        cmp.l   d0,d2
        bne.s   .some
        cmp.l   d1,d3
        beq.s   .no
.some:  jsr     add_item
        clr.w   n
        bra.s   .done
.no:    jsr     beep
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Arrow A0's point D0 put at D1, D2: an end (in a box: the side of it that looks at the other end), or its
; middle part
arrow_point:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  a0,a2
        cmp.l   #2,d0
        bhs.s   .middle
        move.l  d0,d3
        movem.l d1-d2,IT_X1(a2,d3.l*8)
        bsr     no_way
        move.l  sn_box,d0
        beq.s   .aimed
        moveq   #1,d1
        sub.l   d3,d1
        lea     IT_X1(a2,d1.l*8),a1
        bsr     look_at
        bsr     item_no
        bsr     facing
        bsr     side_point
        movem.l d0-d1,IT_X1(a2,d3.l*8)
.aimed: move.l  a2,a0
        bsr     aim
        bra.s   .done
.middle:
        bsr.s   route
        tst.l   ar_mid
        bmi.s   .done
        tst.l   ar_axis
        beq.s   .along
        move.l  d2,d1
.along: sub.l   ar_auto,d1
        move.l  d1,IT_X3(a2)
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; Arrow A0's point D0 (0, 1 its ends, 2 the middle of its middle part) → D1, D2, Z set if there is one
arrow_get:
        cmp.l   #2,d0
        bhi.s   .no
        beq.s   .middle
        movem.l IT_X1(a0,d0.l*8),d1-d2
.yes:   cmp.w   d0,d0
        rts
.middle:
        bsr.s   route
        move.l  ar_mid,d1
        bmi.s   .no
        move.l  a1,-(sp)
        lea     ar_pts,a1
        lea     (a1,d1.l*8),a1
        move.l  (a1),d1
        add.l   8(a1),d1
        asr.l   #1,d1
        move.l  4(a1),d2
        add.l   12(a1),d2
        asr.l   #1,d2
        move.l  (sp)+,a1
        bra.s   .yes
.no:    move.w  #0,ccr
        rts

; ── Where it goes ────────────────────────────────────────────────────────────

; Arrow A0 → ar_pts its ar_n points; ar_mid the first point of its middle part, the one that can be moved
; aside (−1 none), ar_axis which way that is (0 along x, 1 along y) and ar_auto where it would be of
; itself. It is reckoned as if it left its first end to the right, and turned back after that
route:  movem.l d0-d7/a0-a2,-(sp)
        moveq   #-1,d0
        move.l  d0,ar_mid
        clr.l   ar_axis
        movem.l IT_X1(a0),d0-d3
        lea     ar_pts,a1
        move.l  IT_Y3(a0),d7
        btst    #AR_STRAIGHT,d7
        beq.s   .bent
        movem.l d0-d3,(a1)
        move.l  #2,ar_n
        bra     .done
.bent:  move.l  d2,d4                           ; D4, D5 from its beginning to its end
        sub.l   d0,d4
        move.l  d3,d5
        sub.l   d1,d5
        move.l  d7,d6                           ; D7 the way it leaves its first end, D6 the other
        lsr.l   #AR_WAY2,d6
        btst    #AR_KNOWN1,d7
        beq.s   .first
        btst    #AR_KNOWN1,d6
        bne.s   .ways
        and.l   #3,d7
        bsr     .other
        bra.s   .ways
.first: btst    #AR_KNOWN1,d6
        beq.s   .neither
        neg.l   d4
        neg.l   d5
        and.l   #3,d6
        exg     d6,d7
        bsr     .other
        exg     d6,d7
        bra.s   .ways
.neither:
        move.l  d4,d6                           ; along the longer way, and out of it the same
        bpl.s   .xok
        neg.l   d6
.xok:   move.l  d5,d7
        bpl.s   .yok
        neg.l   d7
.yok:   cmp.l   d7,d6
        blt.s   .steep
        moveq   #0,d7
        tst.l   d4
        bpl.s   .opposite
        moveq   #2,d7
        bra.s   .opposite
.steep: moveq   #1,d7
        tst.l   d5
        bpl.s   .opposite
        moveq   #3,d7
.opposite:
        move.l  d7,d6
        eor.l   #2,d6
.ways:  and.l   #3,d7
        move.w  d7,ar_turn
        sub.l   d7,d6
        and.l   #3,d6
        bsr     .into
        exg     d0,d2
        exg     d1,d3
        bsr     .into
        exg     d0,d2
        exg     d1,d3
        move.l  IT_X3(a0),d5                    ; D5 so far aside
        moveq   #0,d4                           ; D4 five millimetres of paper
        move.w  den,d4
        mulu.w  #AR_STUB,d4
        clr.w   ar_flip                         ; (into something from below: as from above)
        cmp.l   #3,d6
        bne.s   .upright
        neg.l   d1
        neg.l   d3
        move.w  #1,ar_flip
        moveq   #1,d6
.upright:
        move.l  d0,(a1)+
        move.l  d1,(a1)+
        cmp.l   #1,d6
        beq     .down
        cmp.l   #2,d6
        beq.s   .against
        move.l  d0,d6                           ; both leave the same way: past the further of them
        cmp.l   d2,d6
        bge.s   .past
        move.l  d2,d6
.past:  move.l  d6,a2
        add.l   d4,d6
        bsr     .aside_x
        cmp.l   a2,d6
        bge.s   .across
        move.l  a2,d6
        bra.s   .across
.against:
        cmp.l   d0,d2                           ; towards each other
        ble.s   .behind
        cmp.l   d1,d3
        beq     .last
        move.l  d0,d6
        add.l   d2,d6
        asr.l   #1,d6
        bsr     .aside_x
        cmp.l   d0,d6
        bge.s   .low
        move.l  d0,d6
.low:   cmp.l   d2,d6
        ble.s   .across
        move.l  d2,d6
.across:
        move.l  #1,ar_mid
        move.l  d6,(a1)+
        move.l  d1,(a1)+
        move.l  d6,(a1)+
        move.l  d3,(a1)+
        bra     .last
.behind:                                        ; … but the end is behind: out, back between them, and in
        move.l  d3,d6
        sub.l   d1,d6
        bpl.s   .high
        neg.l   d6
.high:  move.l  d4,d7
        add.l   d7,d7
        cmp.l   d7,d6
        blt.s   .over
        move.l  d1,d6
        add.l   d3,d6
        asr.l   #1,d6
        bra.s   .between
.over:  move.l  d1,d6                           ; (no room between them: over both)
        cmp.l   d3,d6
        bge.s   .higher
        move.l  d3,d6
.higher:
        add.l   d7,d6
        add.l   d4,d6
.between:
        bsr     .aside_y
        move.l  #2,ar_mid
        add.l   d4,d0
        move.l  d0,(a1)+
        move.l  d1,(a1)+
        move.l  d0,(a1)+
        move.l  d6,(a1)+
        move.l  d2,d7
        sub.l   d4,d7
        move.l  d7,(a1)+
        move.l  d6,(a1)+
        move.l  d7,(a1)+
        move.l  d3,(a1)+
        bra.s   .last
.down:  cmp.l   d0,d2                           ; from above into it: one corner, if it is ahead and lower
        ble.s   .round
        cmp.l   d3,d1
        ble.s   .round
        move.l  d2,(a1)+
        move.l  d1,(a1)+
        bra.s   .last
.round: move.l  d0,d6                           ; else out, up over it, and down
        add.l   d4,d6
        bsr     .aside_x
        cmp.l   d0,d6
        bge.s   .out
        move.l  d0,d6
.out:   move.l  #1,ar_mid
        move.l  d6,(a1)+
        move.l  d1,(a1)+
        move.l  d3,d7
        add.l   d4,d7
        move.l  d6,(a1)+
        move.l  d7,(a1)+
        move.l  d2,(a1)+
        move.l  d7,(a1)+
.last:  move.l  d2,(a1)+
        move.l  d3,(a1)+
        move.l  a1,d6                           ; D6 how many; each turned back
        sub.l   #ar_pts,d6
        lsr.l   #3,d6
        move.w  ar_turn,d7
        lea     ar_pts,a1
        move.l  d6,d5
.back:  movem.l (a1),d0-d1
        tst.w   ar_flip
        beq.s   .noflip
        neg.l   d1
.noflip:
        btst    #0,d7
        beq.s   .even
        exg     d0,d1
        btst    #1,d7
        bne.s   .three
        neg.l   d0
        bra.s   .backed
.three: neg.l   d1
        bra.s   .backed
.even:  btst    #1,d7
        beq.s   .backed
        neg.l   d0
        neg.l   d1
.backed:
        move.l  d0,(a1)+
        move.l  d1,(a1)+
        subq.l  #1,d5
        bne.s   .back
        lea     ar_pts+8,a1                     ; a part of no length is none
        move.l  a1,a2                           ; (A2 where the next is put)
        move.l  ar_mid,d7
        moveq   #1,d5
        moveq   #1,d4
.each:  movem.l (a1)+,d0-d1
        cmp.l   -8(a2),d0
        bne.s   .stays
        cmp.l   -4(a2),d1
        bne.s   .stays
        cmp.l   d7,d5
        bgt.s   .gone
        subq.l  #1,ar_mid
        bra.s   .gone
.stays: move.l  d0,(a2)+
        move.l  d1,(a2)+
        addq.l  #1,d4
.gone:  addq.l  #1,d5
        cmp.l   d6,d5
        blo.s   .each
        move.l  d4,ar_n
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
; The other end's way, D7 the one's and D4, D5 from there to it: beside, so that there is one corner
; only → D6
.other: move.l  d7,d6
        eor.l   #2,d6
        btst    #0,d7
        bne.s   .oup
        tst.l   d5
        beq.s   .oset
        moveq   #3,d6
        tst.l   d5
        bpl.s   .oset
        moveq   #1,d6
        rts
.oup:   tst.l   d4
        beq.s   .oset
        moveq   #2,d6
        tst.l   d4
        bpl.s   .oset
        moveq   #0,d6
.oset:  rts
; D0, D1 turned as if the way D7 were to the right
.into:  btst    #0,d7
        beq.s   .ieven
        exg     d0,d1
        btst    #1,d7
        bne.s   .ithree
        neg.l   d1
        rts
.ithree:
        neg.l   d0
        rts
.ieven: btst    #1,d7
        beq.s   .iset
        neg.l   d0
        neg.l   d1
.iset:  rts
; The middle part's place D6 along (or up) as it is turned here: ar_auto and ar_axis, and D5 aside → D6
.aside_x:
        move.w  ar_turn,d7
        btst    #1,d7
        bra.s   .aside
.aside_y:
        move.w  ar_turn,d7
        addq.w  #1,d7
        btst    #1,d7
.aside: beq.s   .aplus
        neg.l   d5
        neg.l   d6
        move.l  d6,ar_auto
        neg.l   d6
        bra.s   .axis
.aplus: move.l  d6,ar_auto
.axis:  and.l   #1,d7
        move.l  d7,ar_axis
        add.l   d5,d6
        rts

; ── Drawn ────────────────────────────────────────────────────────────────────

; Arrow A5: its lines, and (drawn: em_draw) its heads, as a measure's arrows
walk_arrow:
        move.l  a5,a0
        bsr     route
        lea     ar_pts,a2
        move.l  ar_n,d7
        subq.l  #1,d7
        beq.s   .out
        tst.w   em_draw
        beq.s   .line
        jsr     arrow_size
        move.l  IT_Y3(a5),d6
        btst    #AR_PLAIN,d6
        bne.s   .line
        lea     (a2,d7.l*8),a3
        lea     -8(a3),a4
        bsr.s   .head
        btst    #AR_BOTH,d6
        beq.s   .line
        move.l  a2,a3
        lea     8(a2),a4
        bsr.s   .head
.line:  movem.l (a2),d0-d3
        jsr     world_line
        addq.l  #8,a2
        subq.l  #1,d7
        bne.s   .line
.out:   rts
; A head at the place A3, its body towards the one at A4; the line ends in it, so that a thick one does
; not go past its point
.head:  movem.l d6-d7/a2,-(sp)
        move.l  (a3),d0
        jsr     to_sx
        fmove.d fp0,dm
        move.l  4(a3),d0
        jsr     to_sy
        fmove.d fp0,dm+8
        move.l  (a4),d0
        jsr     to_sx
        fsub.d  dm,fp0
        fmove.d fp0,dm_dx
        move.l  4(a4),d0
        jsr     to_sy
        fsub.d  dm+8,fp0
        fmove.x fp0,fp1
        fmove.d dm_dx,fp0
        jsr     unit
        fmove.d fp0,dm_dx
        fmove.d fp1,dm_dy
        clr.w   dm_outside
        move.l  st_half,-(sp)
        move.l  st_half+4,-(sp)
        move.l  c_wide,dm_slim                  ; (wider than a measure's)
        move.l  c_wide+4,dm_slim+4
        lea     dm,a2
        moveq   #1,d0
        jsr     dim_arrow
        move.l  c_sixth,dm_slim
        move.l  c_sixth+4,dm_slim+4
        move.l  (sp)+,st_half+4
        move.l  (sp)+,st_half
        fmove.d dm_arrow,fp4                    ; FP4 so far into it, on the drawing
        fmul.d  c_into,fp4
        fdiv.d  v_scale,fp4
        fmove.l (a4),fp0
        fsub.l  (a3),fp0
        fmove.l 4(a4),fp1
        fsub.l  4(a3),fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.x  fp4,fp2
        fbgt    .longer
        move.l  (a4),(a3)
        move.l  4(a4),4(a3)
        bra.s   .headed
.longer:
        fdiv.x  fp2,fp4
        fmul.x  fp4,fp0
        fadd.l  (a3),fp0
        fmove.l fp0,d0
        move.l  d0,(a3)
        fmul.x  fp4,fp1
        fadd.l  4(a3),fp1
        fmove.l fp1,d0
        move.l  d0,4(a3)
.headed:
        movem.l (sp)+,d6-d7/a2
        rts

; ── Going along ──────────────────────────────────────────────────────────────

; What is chosen is to be changed: which arrows' ends are on it → jo_list, jo_n of them, each the arrow's
; number.w and its ends.w (bit 0, 1; 2: it was chosen itself, but its other end stays where it is, on
; something that is not chosen. It is not chosen meanwhile)
join_note:
        movem.l d0-d7/a0-a3,-(sp)
        clr.l   jo_n
        lea     jo_list,a3
        move.l  items,a2
        moveq   #0,d7
        bra     .next
.item:  cmp.b   #T_ARROW,IT_TYPE(a2)
        bne     .not
        move.l  a2,a0
        jsr     choosable
        beq.s   .not
        moveq   #0,d5                           ; D5 those on something chosen, D6 on something else
        moveq   #0,d6
        moveq   #0,d3
.end:   movem.l IT_X1(a2,d3.l*8),d0-d1
        bsr     find_on
        beq.s   .free
        tst.w   IT_CHOSEN(a0)
        beq.s   .stays
        bset    d3,d5
        bra.s   .free
.stays: bset    d3,d6
.free:  addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .end
        tst.l   d5
        beq.s   .not
        tst.w   IT_CHOSEN(a2)
        beq.s   .put
        moveq   #3,d5                           ; (all of it goes, unless an end is held elsewhere)
        eor.l   d6,d5
        cmp.l   #3,d5
        beq.s   .not
        clr.w   IT_CHOSEN(a2)
        bset    #2,d5
.put:   cmp.l   #JOINS_MAX,jo_n
        bhs.s   .not
        move.w  d7,(a3)+
        move.w  d5,(a3)+
        addq.l  #1,jo_n
.not:   lea     IT_SIZE(a2),a2
        addq.l  #1,d7
.next:  cmp.l   count,d7
        blo     .item
        movem.l (sp)+,d0-d7/a0-a3
        rts

; It is changed: what was chosen is again
join_end:
        movem.l d0-d1/a0-a3,-(sp)
        bsr.s   joins
        bra.s   .next
.each:  bsr.s   joined
        btst    #2,d1
        beq.s   .next
        move.w  #1,IT_CHOSEN(a2)
.next:  subq.l  #1,d0
        bpl.s   .each
        clr.l   jo_n
        movem.l (sp)+,d0-d1/a0-a3
        rts
; The list: A3 it, D0 how many; the next: A2 the arrow, D1 its ends
joins:  lea     jo_list,a3
        move.l  jo_n,d0
        rts
joined: moveq   #0,d1
        move.w  (a3)+,d1
        lsl.l   #5,d1
        move.l  items,a2
        add.l   d1,a2
        move.w  (a3)+,d1
        rts

; What is chosen moved D4 along and D5 up, and what is joined to it → D7 0 if nothing is chosen
move_all:
        bsr     join_note
move_noted:
        movem.l d0-d3/d6/a0-a3,-(sp)
        moveq   #0,d7
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        jsr     move_item
        moveq   #1,d7
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        bsr.s   joins
        bra.s   .jnext
.each:  bsr.s   joined
        move.l  a2,a0
        bsr.s   move_ends
.jnext: subq.l  #1,d0
        bpl.s   .each
        bsr     join_end
        movem.l (sp)+,d0-d3/d6/a0-a3
        rts
; Arrow A0's ends D1 moved D4 along and D5 up
move_ends:
        btst    #0,d1
        beq.s   .last
        add.l   d4,IT_X1(a0)
        add.l   d5,IT_Y1(a0)
.last:  btst    #1,d1
        beq.s   .done
        add.l   d4,IT_X2(a0)
        add.l   d5,IT_Y2(a0)
.done:  rts

; What is chosen is to be mirrored or turned: the ends that go along are put after the items as lines of no
; length, chosen, so that whatever is done is done to them …
join_marks:
        movem.l d0-d5/a0-a3,-(sp)
        bsr     join_note
        move.l  count,jo_marks
        bsr     joins
        bra.s   .next
.each:  bsr     joined
        moveq   #0,d3
.end:   btst    d3,d1
        beq.s   .not
        move.l  count,d4
        cmp.l   #ITEMS_MAX,d4
        bhs.s   .not
        lsl.l   #5,d4
        move.l  items,a0
        add.l   d4,a0
        move.l  a0,a1
        moveq   #(IT_SIZE/4)-1,d5
.clear: clr.l   (a1)+
        dbf     d5,.clear
        move.b  #T_LINE,IT_TYPE(a0)
        move.w  #1,IT_CHOSEN(a0)
        movem.l IT_X1(a2,d3.l*8),d4-d5
        movem.l d4-d5,IT_X1(a0)
        movem.l d4-d5,IT_X2(a0)
        addq.l  #1,count
.not:   addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .end
.next:  subq.l  #1,d0
        bpl.s   .each
        move.l  count,d4
        sub.l   jo_marks,d4
        move.l  d4,jo_marked
        movem.l (sp)+,d0-d5/a0-a3
        rts

; … and are the arrows' again (D7 = 0: nothing was done after all)
join_take:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  jo_marks,d5
        lsl.l   #5,d5
        move.l  items,a1
        add.l   d5,a1                           ; A1 the next of them, D6 how many are left
        move.l  a1,a0
        move.l  jo_marked,d6
        bsr     joins
        bra.s   .next
.each:  bsr     joined
        moveq   #0,d3
.end:   btst    d3,d1
        beq.s   .not
        subq.l  #1,d6
        bmi.s   .not
        movem.l IT_X1(a1),d4-d5
        lea     IT_SIZE(a1),a1
        movem.l d4-d5,IT_X1(a2,d3.l*8)
.not:   addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .end
.next:  subq.l  #1,d0
        bpl.s   .each
        move.l  jo_marked,d0                    ; those after them (a rectangle's sides) in their place
        move.l  d0,d1
        lsl.l   #5,d1
        lea     (a0,d1.l),a1
        move.l  count,d1
        sub.l   d0,d1
        move.l  d1,count
        sub.l   jo_marks,d1
        lsl.l   #3,d1
        bra.s   .cnext
.copy:  move.l  (a1)+,(a0)+
.cnext: subq.l  #1,d1
        bpl.s   .copy
        move.w  #1,gb_old
        bsr     joins                           ; the ways out of what they are on now
        bra.s   .anext
.aim:   bsr     joined
        moveq   #0,d3
.way:   btst    d3,d1
        beq.s   .stays
        bsr     no_way
.stays: addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .way
        move.l  a2,a0
        bsr     aim
.anext: subq.l  #1,d0
        bpl.s   .aim
        bsr     join_end
        move.l  items,a0
        move.l  count,d0
        bra.s   .inext
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .inot
        cmp.b   #T_ARROW,IT_TYPE(a0)
        bne.s   .inot
        bsr     aim
.inot:  lea     IT_SIZE(a0),a0
.inext: subq.l  #1,d0
        bpl.s   .item
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The one chosen, with its point grabbed where the pointer is → jo_lead it, jo_new as it would be; Z clear
; if there is not one alone
point_new:
        movem.l d0-d2/a0-a1,-(sp)
        jsr     chosen_one
        bne.s   .done
        move.l  a0,jo_lead
        lea     jo_new,a1
        bsr.s   one_item
        lea     jo_new,a0
        moveq   #0,d0
        move.w  grabbed,d0
        move.l  cur_x,d1
        move.l  cur_y,d2
        jsr     set_point
        cmp.w   d0,d0
.done:  movem.l (sp)+,d0-d2/a0-a1               ; (the flags kept)
        rts
; Item A0 → A1
one_item:
        movem.l d0/a0-a1,-(sp)
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        movem.l (sp)+,d0/a0-a1
        rts

; Item A3, chosen, as it would be then → moved
point_item:
        movem.l d0-d1/a0-a1,-(sp)
        lea     jo_new,a0
        lea     moved,a1
        cmp.l   jo_lead,a3
        beq.s   .copy
        move.l  a3,a0
        bsr.s   lead_text
        bne.s   .done
        movem.l d0-d1,IT_X1(a1)
        bra.s   .done
.copy:  bsr.s   one_item
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts
; Is A0 the text in jo_lead's middle? → Z set, D0, D1 where its middle would be
lead_text:
        movem.l d2-d3/a0,-(sp)
        bsr     middle_text
        bne.s   .no
        movem.l IT_X1(a0),d2-d3
        move.l  jo_lead,a0
        tst.b   IT_GROUP(a0)
        bne.s   .no
        bsr     box_middle
        bne.s   .no
        bsr     same_place
        bne.s   .no
        lea     jo_new,a0
        bsr     box_middle
.no:    movem.l (sp)+,d2-d3/a0                  ; (the flags kept)
        rts

; It is so now: its text in its middle, the ends that are on it where they were on it, and itself
point_put:
        movem.l d0-d2/d6/a0-a3,-(sp)
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.text:  bsr.s   lead_text
        bne.s   .not
        movem.l d0-d1,IT_X1(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .text
        bsr     joins
        move.l  d0,d6
        bra.s   .jnext
.each:  bsr     joined
        move.l  a2,a0
        bsr.s   grow_ends
.jnext: subq.l  #1,d6
        bpl.s   .each
        lea     jo_new,a0
        move.l  jo_lead,a1
        bsr     one_item
        bsr     join_end
        movem.l (sp)+,d0-d2/d6/a0-a3
        rts

; Arrow A0's ends D1, on jo_lead: as far along jo_new
grow_ends:
        movem.l d0-d3,-(sp)
        move.l  d1,d2
        moveq   #0,d3
.end:   btst    d3,d2
        beq.s   .not
        movem.l IT_X1(a0,d3.l*8),d0-d1
        bsr.s   grown
        movem.l d0-d1,IT_X1(a0,d3.l*8)
.not:   addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .end
        movem.l (sp)+,d0-d3
        rts
; D0, D1 on jo_lead → the same place on jo_new
grown:  movem.l d2-d5/a0-a2,-(sp)
        move.l  jo_lead,a0
        lea     jo_new,a2
        cmp.b   #T_RECT,IT_TYPE(a0)
        bne.s   .curve
        move.l  IT_X1(a0),d2
        move.l  IT_X2(a0),d3
        move.l  IT_X1(a2),d4
        move.l  IT_X2(a2),d5
        bsr     .part
        exg     d0,d1
        move.l  IT_Y1(a0),d2
        move.l  IT_Y2(a0),d3
        move.l  IT_Y1(a2),d4
        move.l  IT_Y2(a2),d5
        bsr.s   .part
        exg     d0,d1
        bra.s   .done
.curve: move.l  d0,d4
        move.l  d1,d5
        lea     jo_cu,a1
        moveq   #0,d0
        jsr     curve_of
        bne.s   .same
        fmove.l d4,fp0
        fmove.l d5,fp1
        jsr     curve_along
        jsr     curve_within
        fdiv.d  CU_LEN(a1),fp0
        fmove.d fp0,jo_part
        move.l  a2,a0
        jsr     curve_of
        bne.s   .same
        fmove.d jo_part,fp0
        fmul.d  CU_LEN(a1),fp0
        jsr     curve_place
        fmove.l fp0,d0
        fmove.l fp1,d1
        bra.s   .done
.same:  move.l  d4,d0
        move.l  d5,d1
.done:  movem.l (sp)+,d2-d5/a0-a2
        rts
; D0 from D2 to D3 → as far from D4 to D5
.part:  cmp.l   d2,d3                           ; (a corner dragged past the other one: left is still left)
        bge.s   .was
        exg     d2,d3
.was:   cmp.l   d4,d5
        bge.s   .is
        exg     d4,d5
.is:    sub.l   d2,d3
        beq.s   .none
        fmove.l d0,fp0
        fsub.l  d2,fp0
        fmove.l d5,fp1
        fsub.l  d4,fp1
        fmul.x  fp1,fp0
        fdiv.l  d3,fp0
        fadd.l  d4,fp0
        fmove.l fp0,d0
        rts
.none:  move.l  d4,d0
        rts

; The arrows whose ends go along, as they would be, over the drawing (D4, D5 how far what is chosen is
; dragged)
draw_joins:
        movem.l d0-d1/d6/a0-a3,-(sp)
        bsr     joins
        move.l  d0,d6
        bra.s   .next
.each:  bsr     joined
        move.l  a2,a0
        lea     jo_item,a1
        bsr     one_item
        lea     jo_item,a0
        cmp.w   #D_MOVE,doing
        bne.s   .point
        bsr     move_ends
        bra.s   .draw
.point: cmp.w   #D_POINT,doing
        bne.s   .next
        bsr     grow_ends
.draw:  lea     ramp_accent,a1
        jsr     draw_as
.next:  subq.l  #1,d6
        bpl.s   .each
        movem.l (sp)+,d0-d1/d6/a0-a3
        rts

; ── Chosen together ──────────────────────────────────────────────────────────

; Item A0 chosen (D1 = 1) or no longer (0), with its group, and with the text in its middle; a text in
; the middle of a box: the box
choose_with:
        movem.l d0-d6/a0-a2,-(sp)
        move.l  d1,d6
        bsr     middle_text
        bne.s   .box
        tst.b   IT_GROUP(a0)
        bne.s   .box
        move.l  a0,a2
        movem.l IT_X1(a0),d0-d1
        bsr     box_about
        beq.s   .alone
        jsr     choosable
        bne.s   .box
.alone: move.l  a2,a0
.box:   move.w  d6,IT_CHOSEN(a0)
        moveq   #0,d3
        move.b  IT_GROUP(a0),d3
        beq.s   .middle
        move.l  a0,a2
        move.l  items,a0
        move.l  count,d5
        bra.s   .next
.item:  cmp.b   IT_GROUP(a0),d3
        bne.s   .not
        jsr     choosable
        beq.s   .not
        move.w  d6,IT_CHOSEN(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d5
        bpl.s   .item
        move.l  a2,a0
.middle:
        cmp.b   #T_TEXT,IT_TYPE(a0)             ; (a text alone)
        bne.s   .has
        tst.b   IT_GROUP(a0)
        beq.s   .done
.has:   bsr     box_middle
        bne.s   .done
        move.l  items,a0
        move.l  count,d5
        bra.s   .tnext
.text:  bsr     middle_text
        bne.s   .tnot
        tst.b   IT_GROUP(a0)
        bne.s   .tnot
        jsr     choosable
        beq.s   .tnot
        movem.l IT_X1(a0),d2-d3
        bsr     same_place
        bne.s   .tnot
        move.w  d6,IT_CHOSEN(a0)
.tnot:  lea     IT_SIZE(a0),a0
.tnext: subq.l  #1,d5
        bpl.s   .text
.done:  movem.l (sp)+,d0-d6/a0-a2
        rts

; After a box was drawn round some: of a group all of it or nothing
whole_groups:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     none_seen
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        bne.s   .not
        jsr     choosable
        beq.s   .not
        moveq   #0,d0
        move.b  IT_GROUP(a0),d0
        lea     jo_seen,a1
        st      (a1,d0.l)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        move.l  items,a0
        move.l  count,d1
        bra.s   .cnext
.check: moveq   #0,d0
        move.b  IT_GROUP(a0),d0
        beq.s   .cnot
        lea     jo_seen,a1
        tst.b   (a1,d0.l)
        beq.s   .cnot
        clr.w   IT_CHOSEN(a0)
.cnot:  lea     IT_SIZE(a0),a0
.cnext: subq.l  #1,d1
        bpl.s   .check
        move.l  items,a1                        ; the text in the middle of one that is chosen
        move.l  count,-(sp)
        bra.s   .tnext
.text:  move.l  a1,a0
        bsr     middle_text
        bne.s   .tnot
        jsr     choosable
        beq.s   .tnot
        movem.l IT_X1(a1),d0-d1
        bsr     box_about
        beq.s   .tnot
        tst.w   IT_CHOSEN(a0)
        beq.s   .tnot
        move.w  #1,IT_CHOSEN(a1)
.tnot:  lea     IT_SIZE(a1),a1
.tnext: subq.l  #1,(sp)
        bpl.s   .text
        addq.l  #4,sp
        movem.l (sp)+,d0-d1/a0-a1
        rts

; What is chosen a group; … each for itself again
group:  jsr     how_many
        cmp.l   #2,d0
        blo     .few
        bsr     free_group
        tst.l   d0
        beq.s   .many
        bsr.s   .set
        jsr     changed
        jmp     redraw
.many:  move.l  #txt_manygroups,msg
        bra.s   .beep
.few:   move.l  #txt_fewgroup,msg
.beep:  jsr     beep
        jmp     redraw
; D0 the group of each chosen → D2 what they had before, together
.set:   moveq   #0,d2
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        or.b    IT_GROUP(a0),d2
        move.b  d0,IT_GROUP(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        rts
ungroup:
        moveq   #0,d0
        bsr.s   .each
        tst.b   d2
        bne.s   .some
        jmp     nothing
.some:  jsr     changed
        jmp     redraw
.each:  moveq   #0,d2
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        or.b    IT_GROUP(a0),d2
        move.b  d0,IT_GROUP(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        rts

; A number no group has → D0, 0 if there is none left
free_group:
        movem.l d1/a0-a1,-(sp)
        bsr     none_seen
        lea     jo_seen,a1
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  moveq   #0,d0
        move.b  IT_GROUP(a0),d0
        st      (a1,d0.l)
        lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        moveq   #1,d0
.look:  tst.b   (a1,d0.l)
        beq.s   .free
        addq.l  #1,d0
        cmp.l   #256,d0
        blo.s   .look
        moveq   #0,d0
.free:  movem.l (sp)+,d1/a0-a1
        rts

; Item A0 is put once more after the others (one_more): its group's number a new one, the same for all of it
more_group:
        movem.l d0/a1,-(sp)
        moveq   #0,d0
        move.b  IT_GROUP(a0),d0
        beq.s   .done
        lea     gr_map,a1
        add.l   d0,a1
        tst.b   (a1)
        bne.s   .mapped
        bsr.s   free_group
        move.b  d0,(a1)
.mapped:
        move.b  (a1),IT_GROUP(a0)
.done:  movem.l (sp)+,d0/a1
        rts

; ── Written in a box ─────────────────────────────────────────────────────────

; What is chosen is a text, or one box: written on, or in its middle → Z clear if it is something else
write_in:
        movem.l d0-d3/a0-a2,-(sp)
        jsr     edit_text
        beq     .yes
        sub.l   a2,a2                           ; A2 the box
        move.l  items,a0
        move.l  count,d3
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        bsr     middle_text
        beq.s   .not
        cmp.l   #0,a2
        bne.s   .another
        move.l  a0,a2
        bra.s   .not
.another:
        move.b  IT_GROUP(a2),d0
        beq.s   .no
        cmp.b   IT_GROUP(a0),d0
        bne.s   .no
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d3
        bpl.s   .item
        cmp.l   #0,a2
        beq.s   .no
        move.l  a2,a0
        bsr     box_middle
        bne.s   .no
        move.l  d0,d2
        jsr     choose_none
        move.l  d2,d0
        bsr     text_in
        beq.s   .new
        move.w  #1,IT_CHOSEN(a0)
        jsr     edit_text
        bra.s   .yes
.new:   movem.l d0-d1,ed_x
        move.w  #1,ed_middle
        clr.l   ed_angle
        clr.b   ed_buf
        clr.l   ed_n
        move.w  #1,writing
.yes:   movem.l (sp)+,d0-d3/a0-a2
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d3/a0-a2
        move.w  #0,ccr
        rts

; ── The arrows' looks ────────────────────────────────────────────────────────

; M_BENT … M_HEADNONE (D1): the arrows to come, and those chosen
set_arrow:
        sub.w   #M_BENT,d1
        ext.l   d1
        lea     arrow_sets,a0
        movem.w (a0,d1.l*4),d4-d5               ; D4 the bits it is about, D5 as they are to be
        ext.l   d4
        ext.l   d5
        not.l   d4
        and.l   d4,ar_look
        or.l    d5,ar_look
        moveq   #0,d7
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        cmp.b   #T_ARROW,IT_TYPE(a0)
        bne.s   .not
        and.l   d4,IT_Y3(a0)
        or.l    d5,IT_Y3(a0)
        moveq   #1,d7
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        tst.l   d7
        beq.s   .ticked
        jsr     changed
.ticked:
        jsr     ticks
        jmp     redraw

; The ticks before them
arrow_ticks:
        movem.l d0-d3/a0-a1,-(sp)
        lea     menu_arrows+4,a0
        lea     arrow_sets,a1
        moveq   #0,d3
.each:  move.w  #M_BENT,d0
        add.w   d3,d0
        movem.w (a1)+,d1-d2
        and.w   ar_look+2,d1
        cmp.w   d2,d1
        bne.s   .not
        or.w    #MENU_CHECKED,d0
.not:   cmp.w   #2,d3                           ; (a line between corners and heads)
        bne.s   .put
        addq.l  #6,a0
.put:   move.w  d0,(a0)
        addq.l  #6,a0
        addq.w  #1,d3
        cmp.w   #5,d3
        blo.s   .each
        movem.l (sp)+,d0-d3/a0-a1
        rts

; Arrow A2 mirrored (D7 = 0 left to right, 1 top to bottom; D4 less its places)
arrow_mirror:
        movem.l d0-d3/a0,-(sp)
        move.l  a2,a0
        bsr     route
        cmp.l   ar_axis,d7
        bne.s   .places
        neg.l   IT_X3(a2)
.places:
        tst.l   d7
        bne.s   .under
        move.l  d4,d0
        sub.l   IT_X1(a2),d0
        move.l  d0,IT_X1(a2)
        move.l  d4,d0
        sub.l   IT_X2(a2),d0
        move.l  d0,IT_X2(a2)
        bra.s   .ways
.under: move.l  d4,d0
        sub.l   IT_Y1(a2),d0
        move.l  d0,IT_Y1(a2)
        move.l  d4,d0
        sub.l   IT_Y2(a2),d0
        move.l  d0,IT_Y2(a2)
.ways:  moveq   #0,d3
.each:  bsr.s   get_way
        beq.s   .next
        move.l  d2,d0
        and.l   #1,d0
        cmp.l   d7,d0
        bne.s   .next
        eor.l   #2,d2
        bsr     set_way
.next:  addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .each
        movem.l (sp)+,d0-d3/a0
        rts
; … a quarter against the clock: (x, y) to (D4 − y, D5 + x)
arrow_quarter:
        movem.l d0-d3/a0,-(sp)
        move.l  a2,a0
        bsr     route
        tst.l   ar_axis
        beq.s   .along
        neg.l   IT_X3(a2)
.along: moveq   #0,d3
.each:  movem.l IT_X1(a2,d3.l*8),d0-d1
        neg.l   d1
        add.l   d4,d1
        add.l   d5,d0
        exg     d0,d1
        movem.l d0-d1,IT_X1(a2,d3.l*8)
        bsr.s   get_way
        beq.s   .next
        addq.l  #1,d2
        and.l   #3,d2
        bsr     set_way
.next:  addq.l  #1,d3
        cmp.l   #2,d3
        blo.s   .each
        movem.l (sp)+,d0-d3/a0
        rts
; Arrow A2's way at its end D3 → D2, Z set if it is as it suits
get_way:
        move.l  d1,-(sp)
        move.l  d3,d1
        mulu.w  #AR_WAY2,d1
        move.l  IT_Y3(a2),d2
        lsr.l   d1,d2
        move.l  (sp)+,d1
        btst    #AR_KNOWN1,d2
        beq.s   .none
        and.l   #3,d2
        move.w  #0,ccr
.none:  rts

; Is there anything in the drawing that only a file of version 3 has? → Z clear
newer:  movem.l d0/a0,-(sp)
        move.l  items,a0
        move.l  count,d0
        bra.s   .next
.item:  cmp.b   #T_ARROW,IT_TYPE(a0)
        beq.s   .yes
        bsr     middle_text
        beq.s   .yes
        lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d0
        bpl.s   .item
        movem.l (sp)+,d0/a0
        cmp.w   d0,d0
        rts
.yes:   movem.l (sp)+,d0/a0
        move.w  #0,ccr
        rts

        data
        even
c_on:           dc.d    4.0                     ; (NEAR_ON)
c_wide:         dc.d    0.3
dm_slim:        dc.d    0.17                    ; (how wide a head is to each side, of its length)
c_into:         dc.d    0.75                    ; (a line ends so far into its arrow's head)
arrow_sets:     dc.w    1<<AR_STRAIGHT,0, 1<<AR_STRAIGHT,1<<AR_STRAIGHT ; M_BENT … (the bits, and as they are)
                dc.w    (1<<AR_BOTH)|(1<<AR_PLAIN),0
                dc.w    (1<<AR_BOTH)|(1<<AR_PLAIN),1<<AR_BOTH
                dc.w    (1<<AR_BOTH)|(1<<AR_PLAIN),1<<AR_PLAIN

        bss
        even
jo_cu:          ds.b    CU_SIZE                 ; a curve for a moment
jo_area:        ds.l    2                       ; box_at: the smallest box so far, its area …
jo_in:          ds.l    4                       ; … and how far it goes
jo_to:          ds.l    4                       ; the box facing looks at
jo_v:           ds.l    2                       ; side_point's ray: where it is, …
jo_best:        ds.l    2                       ; … and how far out it has met something
jo_part:        ds.l    2
vk_view3:       ds.l    12
jo_a:           ds.l    1                       ; the boxes arrow_ends goes from and to, their numbers + 1
jo_b:           ds.l    1
ar_from:        ds.l    1                       ; … the one the tool has begun at
sn_box:         ds.l    1                       ; … the one the pointer is in
ar_look:        ds.l    1                       ; the looks of the arrows to come
ar_pts:         ds.l    2*7                     ; route's
ar_n:           ds.l    1
ar_mid:         ds.l    1
ar_axis:        ds.l    1
ar_auto:        ds.l    1
jo_n:           ds.l    1                       ; join_note's
jo_list:        ds.l    JOINS_MAX
jo_marks:       ds.l    1                       ; join_marks': the number of the first, how many
jo_marked:      ds.l    1
jo_lead:        ds.l    1                       ; point_new's
jo_new:         ds.b    IT_SIZE
jo_item:        ds.b    IT_SIZE
gb_box:         ds.l    4*256                   ; group_boxes'
jo_seen:        ds.l    64
gr_map:         ds.l    64                      ; more_group's: each group's number, and its new one
jo_way:         ds.w    1
ar_turn:         ds.w    1
ar_flip:        ds.w    1
gb_old:         ds.w    1                       ; anything is changed: they are to be reckoned again
ed_middle:      ds.w    1                       ; the text being written has its middle at its place
tx_middle:      ds.w    1                       ; … and the one being drawn

        text
