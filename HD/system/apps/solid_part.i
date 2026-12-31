; solid_part.i — parts of Solid's objects taken hold of instead of whole ones: their flat faces (F) or their corners
; (C), until O. They are chosen, moved, sized and turned as objects are, with the same handles and numbers
; (solid_edit.i asks here for the box, the points and what is chosen), and there is more to do with them: faces
; get a colour of their own, are pulled out, get a point in the middle or are taken away; corners are put
; together, and the edges between them halved.
;
; What is chosen is a byte for each of mesh.s's faces (sel_f) and points (sel_v), 1 if it is; with faces, the points
; are theirs. A flat face is every three-cornered one that has no line between it and the next and looks the same way.
;
; Whatever gives an object other faces is done object by object, in a room of its own (wk_…), by part_remake.

PART_FACES      equ     1                       ; part
PART_CORNERS    equ     2
NEAR_CORNER     equ     6                       ; so many pixels from one is on it
NEAR_THIN       equ     4                       ; … and from faces seen from their edge
THIN            equ     16                      ; a box narrower than this has no handles to size it by
SAME_WAY        equ     268301238               ; 16384² × 0.9995
DEAD            equ     $FF                     ; (a face's lines: it goes away)
MANY_CORNERS    equ     2500                    ; more than these are dots of one pixel

        text

; ── How much is taken hold of ────────────────────────────────────────────────

; D0 = 0 whole objects, or PART_…: from now on
part_on:
        jsr     stop_making
        clr.w   asking
        cmp.w   part,d0
        beq     .shown
        tst.w   d0
        beq.s   .whole
        tst.l   ms_mem
        beq     .nothing
        tst.w   part
        bne.s   .other
        move.w  d0,part
        jsr     how_many                        ; corners: those of what is chosen, or everybody's
        seq     d0
        and.w   #1,d0
        move.w  d0,work_all
        bsr     sel_new
        bra.s   .views
.other: move.w  d0,part                         ; from faces to their corners, or to the faces those are all of
        cmp.w   #PART_FACES,d0
        beq.s   .faces
        move.w  #1,work_all
        bra.s   .views
.faces: bsr     part_faces_of
.views:
        tst.w   four
        bne.s   .four
        move.w  #1,four
        clr.w   big
        move.w  #P_FRONT,active
.four:  jsr     mark_chosen
        jsr     ticks
        bra.s   .shown
.whole: bsr     part_off
.shown: jmp     redraw
.nothing:
        jmp     nothing

; The faces with all three corners chosen are, and no others
part_faces_of:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  ms_faces,a0
        move.l  sel_f,a1
        move.l  sel_v,a2
        move.l  ms_nf,d1
        moveq   #0,d0
.face:  move.w  (a0),d0
        move.b  (a2,d0.l),d2
        move.w  2(a0),d0
        and.b   (a2,d0.l),d2
        move.w  4(a0),d0
        and.b   (a2,d0.l),d2
        move.b  d2,(a1)+
        addq.l  #8,a0
        subq.l  #1,d1
        bne.s   .face
        movem.l (sp)+,d0-d2/a0-a2
        rts

; Whole objects again, those that were chosen before
part_off:
        tst.w   part
        beq.s   .not
        bsr.s   part_drop
        jsr     mark_chosen
.not:   rts
; … nothing marked: the objects are others
part_drop:
        tst.w   part
        beq.s   .not
        clr.w   part
        bsr     sel_free
        jsr     ticks
.not:   rts

part_ticks:
        movem.l d0-d3/a0,-(sp)
        lea     menu_parts,a0
        move.w  #M_PART,d0
        moveq   #3,d1
        moveq   #0,d2
        move.w  part,d2
        jsr     ticks_one_of
        movem.l (sp)+,d0-d3/a0
        rts

sel_free:
        movem.l d0/a0,-(sp)
        move.l  sel_mem,d0
        beq.s   .none
        move.l  d0,a0
        rom     ROM_MEMFREE
        clr.l   sel_mem
.none:  movem.l (sp)+,d0/a0
        rts

; Nothing chosen, of as many faces and points as there are now
sel_new:
        movem.l d0-d2/a0,-(sp)
        bsr.s   sel_free
        move.l  ms_nf,d1
        move.l  d1,sel_nf
        add.l   ms_nv,d1
        move.l  ms_nv,sel_nv
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,sel_mem
        beq.s   .full
        move.l  d0,sel_f
        move.l  d0,a0
        add.l   sel_nf,d0
        move.l  d0,sel_v
        move.l  sel_nf,d0
        add.l   sel_nv,d0
.clear: clr.b   (a0)+
        subq.l  #1,d0
        bpl.s   .clear
.done:  movem.l (sp)+,d0-d2/a0
        rts
.full:  clr.w   part
        moveq   #MSE_MEMORY,d0
        jsr     say_error
        bra.s   .done

; The objects may be others now: what was chosen of them still is, if there is as much of everything
sel_fit:
        tst.w   part
        beq.s   .done
        tst.l   ms_mem
        beq     part_drop
        move.l  d0,-(sp)
        move.l  ms_nf,d0
        cmp.l   sel_nf,d0
        bne.s   .new
        move.l  ms_nv,d0
        cmp.l   sel_nv,d0
        beq.s   .same
.new:   bsr     sel_new
.same:  move.l  (sp)+,d0
.done:  rts

; ── What is chosen ───────────────────────────────────────────────────────────

; Is anything chosen, objects or parts? → D0 how many (parts: points), Z set if none
any_chosen:
        tst.w   part
        bne.s   .parts
        jmp     how_many
.parts: movem.l d1/a0,-(sp)
        moveq   #0,d0
        move.l  sel_v,a0
        move.l  sel_nv,d1
.each:  tst.b   (a0)+
        beq.s   .not
        addq.l  #1,d0
.not:   subq.l  #1,d1
        bne.s   .each
        movem.l (sp)+,d1/a0
        tst.l   d0
        rts

; mark_chosen, for parts: the faces' marks for mesh.s, and with faces their points
part_mark:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  ms_faces,a0
        move.l  sel_f,a1
        move.l  sel_v,a2
        move.l  ms_nf,d0
        cmp.w   #PART_FACES,part
        beq.s   .faces
.plain: and.w   #$7FFF,6(a0)
        addq.l  #8,a0
        subq.l  #1,d0
        bne.s   .plain
        bra.s   .done
.faces: move.l  a2,a3
        move.l  ms_nv,d1
.clear: clr.b   (a3)+
        subq.l  #1,d1
        bne.s   .clear
        moveq   #0,d1
.face:  and.w   #$7FFF,6(a0)
        tst.b   (a1)+
        beq.s   .next
        or.w    #MS_CHOSEN,6(a0)
        move.w  (a0),d1
        move.b  #1,(a2,d1.l)
        move.w  2(a0),d1
        move.b  #1,(a2,d1.l)
        move.w  4(a0),d1
        move.b  #1,(a2,d1.l)
.next:  addq.l  #8,a0
        subq.l  #1,d0
        bne.s   .face
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Nothing chosen
part_none:
        movem.l d0/a0,-(sp)
        move.l  sel_f,a0
        move.l  sel_nf,d0
        add.l   sel_nv,d0
.clear: clr.b   (a0)+
        subq.l  #1,d0
        bne.s   .clear
        movem.l (sp)+,d0/a0
        rts

; Every face, or every corner of the objects worked with; D0 = 0: none
part_all:
        movem.l d0-d3/d7/a0-a3,-(sp)
        bsr.s   part_none
        tst.l   d0
        beq.s   .done
        cmp.w   #PART_FACES,part
        bne.s   .corners
        move.l  sel_f,a0
        move.l  sel_nf,d1
.face:  move.b  #1,(a0)+
        subq.l  #1,d1
        bne.s   .face
        bra.s   .done
.corners:
        jsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        bsr.s   in_work
        beq.s   .on
        move.l  sel_v,a0
        add.l   MO_V(a3),a0
        move.l  MO_NV(a3),d1
        bra.s   .pnext
.point: move.b  #1,(a0)+
.pnext: subq.l  #1,d1
        bpl.s   .point
.on:    lea     MO_SIZE(a3),a3
        jsr     im_skip
.next:  dbf     d7,.object
.done:  jsr     mark_chosen
        movem.l (sp)+,d0-d3/d7/a0-a3
        rts

; Is the object A2 one of those worked with? → Z clear if it is
in_work:
        tst.w   work_all
        bne.s   .yes
        tst.l   OB_CHOSEN(a2)
.yes:   rts

; chosen_box, for parts: how far the points chosen reach, as they are shown → bx_lo, bx_hi; D0 how many
part_box:
        movem.l d1-d7/a0-a4,-(sp)
        moveq   #0,d4
        lea     bx_lo,a4
        move.l  #$7FFFFFFF,d0
        move.l  d0,(a4)
        move.l  d0,4(a4)
        move.l  d0,8(a4)
        not.l   d0
        move.l  d0,12(a4)
        move.l  d0,16(a4)
        move.l  d0,20(a4)
        tst.l   ms_mem
        beq.s   .done
        move.l  ms_verts,a0
        move.l  sel_v,a1
        move.l  ms_nv,d5
.point: tst.b   (a1)+
        beq.s   .skip
        addq.l  #1,d4
        moveq   #0,d6
.axis:  move.w  (a0)+,d0
        ext.l   d0
        cmp.l   (a4,d6.l),d0
        bge.s   .low
        move.l  d0,(a4,d6.l)
.low:   cmp.l   12(a4,d6.l),d0
        ble.s   .high
        move.l  d0,12(a4,d6.l)
.high:  addq.l  #4,d6
        cmp.w   #12,d6
        bne.s   .axis
        bra.s   .next
.skip:  addq.l  #6,a0
.next:  subq.l  #1,d5
        bne.s   .point
.done:  move.l  d4,d0
        movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; Are the box's handles there? D0 = 1–8 or 9 (the round one) → Z set if it is not: a corner has none, a face seen from
; its edge only the round one
part_handle:
        movem.l d1-d2,-(sp)
        move.l  hb_r,d1
        sub.l   hb_l,d1
        move.l  hb_b,d2
        sub.l   hb_t,d2
        cmp.w   #9,d0
        beq.s   .round
        cmp.l   #THIN,d1
        blt.s   .no
        cmp.l   #THIN,d2
        blt.s   .no
        bra.s   .yes
.round: cmp.l   #THIN,d1
        bge.s   .yes
        cmp.l   #THIN,d2
        bge.s   .yes
.no:    movem.l (sp)+,d1-d2
        cmp.w   d0,d0
        rts
.yes:   movem.l (sp)+,d1-d2
        move.w  #0,ccr
        rts

; live_show, for parts: the points chosen shown as lt_… says (lt_ready has been called)
part_live:
        movem.l d0-d1/d5-d7/a0-a4,-(sp)
        jsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        move.l  MO_V(a3),d0
        move.l  sel_v,a4
        add.l   d0,a4
        mulu.l  #6,d0
        move.l  ms_verts,a1
        add.l   d0,a1
        lea     OB_HEAD(a2),a0
        move.l  MO_NV(a3),d5
        bra.s   .pnext
.point: tst.b   (a4)+
        beq.s   .still
        moveq   #1,d0
        jsr     lt_points
.still: addq.l  #6,a0
        addq.l  #6,a1
.pnext: subq.l  #1,d5
        bpl.s   .point
        lea     MO_SIZE(a3),a3
        jsr     im_skip
.next:  dbf     d7,.object
        movem.l (sp)+,d0-d1/d5-d7/a0-a4
        rts

; lt_object, for parts: the points chosen of the copy A3, the last object there is in it, as lt_… says
part_object:
        movem.l d0/d5/a0-a1/a4,-(sp)
        move.l  im_objs,d0
        subq.l  #1,d0
        lsl.l   #5,d0
        lea     ms_objs,a0
        move.l  sel_v,a4
        add.l   MO_V(a0,d0.l),a4
        lea     OB_HEAD(a3),a0
        moveq   #0,d5
        move.w  OB_NV(a3),d5
        bra.s   .next
.point: tst.b   (a4)+
        beq.s   .still
        moveq   #1,d0
        move.l  a0,a1
        jsr     lt_points
.still: addq.l  #6,a0
.next:  subq.l  #1,d5
        bpl.s   .point
        movem.l (sp)+,d0/d5/a0-a1/a4
        rts

; What the status line says of it, at A1
part_words:
        movem.l d0-d2/a0/a2,-(sp)
        bsr     any_chosen
        bne.s   .some
        lea     txt_h_faces,a0
        cmp.w   #PART_FACES,part
        beq.s   .none
        lea     txt_h_corners,a0
.none:  jsr     append
        bra     .done
.some:  bsr     part_box
        cmp.w   #PART_FACES,part
        beq.s   .faces
        lea     bx_lo,a2
        move.l  12(a2),d1
        sub.l   (a2),d1
        move.l  16(a2),d2
        sub.l   4(a2),d2
        or.l    d2,d1
        move.l  20(a2),d2
        sub.l   8(a2),d2
        or.l    d2,d1
        beq.s   .place
        jsr     put_num
        lea     txt_corners,a0
        jsr     append
        bra.s   .size
.place: lea     txt_corner_at,a0                ; one, or several in one place: where
        jsr     append
        moveq   #2,d2
.by:    move.l  (a2)+,d0
        jsr     put_hundredths
        lea     txt_comma,a0
        dbf     d2,.bnext
        bra.s   .done
.bnext: jsr     append
        bra.s   .by
.faces: lea     txt_faces_are,a0
        jsr     append
.size:  lea     bx_lo,a2
        moveq   #2,d2
.each:  move.l  12(a2),d0
        sub.l   (a2)+,d0
        jsr     put_hundredths
        lea     txt_by,a0
        dbf     d2,.enext
        bra.s   .done
.enext: jsr     append
        bra.s   .each
.done:  movem.l (sp)+,d0-d2/a0/a2
        rts

; ── Pressed ──────────────────────────────────────────────────────────────────

; mesh.s's points as view D7 has them
part_place:
        movem.l d0-d7/a0-a6,-(sp)
        jsr     pane_set
        jsr     ms_turn
        jsr     ms_place
        jsr     pane_unset
        movem.l (sp)+,d0-d7/a0-a6
        rts

; What is at D1, D2 of view D7: a face, or a corner of the objects worked with → D0 its number, −1 nothing
part_at:
        cmp.w   #PART_CORNERS,part
        beq.s   .corners
        jsr     pane_set
        jsr     ms_pick_at
        jsr     pane_unset
        tst.l   d0
        rts
.corners:
        movem.l d1-d7/a0-a4,-(sp)
        bsr.s   part_place
        lsl.l   #4,d1
        addq.l  #8,d1
        lsl.l   #4,d2
        addq.l  #8,d2
        moveq   #-1,d6                          ; D6 the best, A4 how good: near the place, or the camera's nearest
        move.l  #$80000000,a4
        jsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        bsr     in_work
        beq.s   .on
        move.l  MO_V(a3),d4                     ; D4 its point's number
        move.l  d4,d0
        lsl.l   #4,d0
        move.l  ms_points,a0
        add.l   d0,a0
        move.l  MO_NV(a3),d5
        bra.s   .pnext
.point: move.l  (a0),d0
        sub.l   d1,d0
        cmp.l   #NEAR_CORNER*16,d0
        bgt.s   .not
        cmp.l   #-NEAR_CORNER*16,d0
        blt.s   .not
        move.l  4(a0),d3
        sub.l   d2,d3
        cmp.l   #NEAR_CORNER*16,d3
        bgt.s   .not
        cmp.l   #-NEAR_CORNER*16,d3
        blt.s   .not
        muls.w  d0,d0
        muls.w  d3,d3
        add.l   d3,d0
        neg.l   d0
        cmp.w   #P_CAMERA,cur_pane
        bne.s   .flat
        move.l  8(a0),d0
.flat:  cmp.l   a4,d0
        ble.s   .not
        move.l  d0,a4
        move.l  d4,d6
.not:   lea     MS_PT(a0),a0
        addq.l  #1,d4
.pnext: subq.l  #1,d5
        bpl.s   .point
.on:    lea     MO_SIZE(a3),a3
        jsr     im_skip
.next:  dbf     d7,.object
        move.l  d6,d0
        movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; Is number D0 chosen? → Z clear if it is
part_is:
        move.l  a0,-(sp)
        move.l  sel_f,a0
        cmp.w   #PART_FACES,part
        beq.s   .is
        move.l  sel_v,a0
.is:    tst.b   (a0,d0.l)
        move.l  (sp)+,a0                        ; (move.l to A0: the flags kept)
        rts

; Number D0 (−1 nothing) of view D7 pressed, D3 those held: it alone chosen, or with Shift it too, or it no longer
part_click:
        movem.l d0-d4,-(sp)
        btst    #0,d3
        bne.s   .too
        bsr     part_none
        moveq   #1,d4
        bra.s   .set
.too:   tst.l   d0
        bmi.s   .done
        moveq   #0,d4
        bsr.s   part_is
        bne.s   .set
        moveq   #1,d4
.set:   tst.l   d0
        bmi.s   .done
        cmp.w   #PART_FACES,part
        bne.s   .corner
        bsr     part_flat
        bra.s   .done
.corner:
        bsr.s   part_line
.done:  jsr     mark_chosen
        movem.l (sp)+,d0-d4
        rts

; Corner D0, and in a flat view D7 all of the objects worked with that are in line with it there: chosen or not (D4)
part_line:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  sel_v,a4
        move.b  d4,(a4,d0.l)
        cmp.w   #P_CAMERA,d7
        beq.s   .done
        bsr     part_place
        lsl.l   #4,d0
        move.l  ms_points,a0
        move.l  (a0,d0.l),d1
        move.l  4(a0,d0.l),d2
        jsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        bsr     in_work
        beq.s   .on
        move.l  MO_V(a3),d0
        lea     (a4,d0.l),a1
        lsl.l   #4,d0
        move.l  ms_points,a0
        add.l   d0,a0
        move.l  MO_NV(a3),d5
        bra.s   .pnext
.point: move.l  (a0),d0
        sub.l   d1,d0
        addq.l  #8,d0
        cmp.l   #16,d0
        bhi.s   .not
        move.l  4(a0),d0
        sub.l   d2,d0
        addq.l  #8,d0
        cmp.l   #16,d0
        bhi.s   .not
        move.b  d4,(a1)
.not:   addq.l  #1,a1
        lea     MS_PT(a0),a0
.pnext: subq.l  #1,d5
        bpl.s   .point
.on:    lea     MO_SIZE(a3),a3
        jsr     im_skip
.next:  dbf     d7,.object
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The flat face that face D0 is part of: chosen or not (D4)
part_flat:
        movem.l d0-d7/a0-a5,-(sp)
        move.l  d0,d6
        jsr     object_of
        lsl.l   #5,d0
        lea     ms_objs,a3
        add.l   d0,a3
        move.l  MO_F(a3),d5
        sub.l   d5,d6                           ; D6 its number in the object
        move.l  sel_f,a4                        ; A4 the object's faces' marks
        add.l   d5,a4
        move.l  ms_faces,a0
        lea     (a0,d5.l*8),a0
        move.l  MO_NF(a3),d0
        move.l  MO_V(a3),d1
        move.l  MO_NV(a3),d2
        move.l  ms_norms,a3
        lea     (a3,d5.l*8),a3
        bsr     adj_make
        bne.s   .out
        move.l  d6,d0
        bsr.s   flat_list                       ; → D0 how many, in ad_stack
        move.l  ad_stack,a0
.each:  move.l  (a0)+,d1
        move.b  d4,(a4,d1.l)
        subq.l  #1,d0
        bne.s   .each
        bsr     adj_free
.out:   movem.l (sp)+,d0-d7/a0-a5
        rts

; The faces that are one flat one with face D0 (adj_make's), those already seen not among them: no line between, and
; A3's normals the same → ad_stack, D0 how many
flat_list:
        movem.l d1-d7/a0-a2/a4-a5,-(sp)
        move.l  ad_stack,a4                     ; A4 the one looked at, A5 where the next goes
        move.l  a4,a5
        move.l  d0,(a5)+
        move.l  ad_seen,a2
        st      (a2,d0.l)
        movem.w (a3,d0.l*8),d5-d7               ; the way it looks
.face:  move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        moveq   #2,d3                           ; (side 0's line is bit 2)
.side:  btst    d3,6(a0)
        bne.s   .next
        bsr     adj_side                        ; → D0, D1 its two points
        exg     d0,d1
        bsr     adj_find                        ; → D2 the side the other way
        bmi.s   .next
        move.l  d2,d0
        lsr.l   #2,d2                           ; D2 the face it is of
        tst.b   (a2,d2.l)
        bne.s   .next
        and.w   #3,d0                           ; (its line, there)
        neg.w   d0
        addq.w  #2,d0
        move.l  ad_f,a1
        btst    d0,6(a1,d2.l*8)
        bne.s   .next
        lea     (a3,d2.l*8),a1
        move.l  (a1),d0
        or.l    4(a1),d0
        beq.s   .same                           ; (no face at all: with any)
        move.w  (a1)+,d0
        muls.w  d5,d0
        move.w  (a1)+,d1
        muls.w  d6,d1
        add.l   d1,d0
        move.w  (a1),d1
        muls.w  d7,d1
        add.l   d1,d0
        cmp.l   #SAME_WAY,d0
        blt.s   .next
.same:  st      (a2,d2.l)
        move.l  d2,(a5)+
.next:  dbf     d3,.side
        cmp.l   a5,a4
        bne.s   .face
        move.l  a5,d0
        sub.l   ad_stack,d0
        lsr.l   #2,d0
        movem.l (sp)+,d1-d7/a0-a2/a4-a5
        rts

; Pressed at D1, D2 of the flat view D7, D3 those held → D0 what goes on: D_MOVE or D_BOX
part_press:
        movem.l d1-d6/a0-a1,-(sp)
        bsr.s   part_near
        bne.s   .chosen
        bsr     part_at
        move.l  d0,part_hit
        bmi.s   .ground
        move.w  #1,was_chosen
        bsr     part_is
        bne.s   .move
        clr.w   was_chosen
        bsr     part_click
        bra.s   .move
.chosen:
        move.l  #-1,part_hit
        move.w  #1,was_chosen
.move:  jsr     lt_begin
        moveq   #D_MOVE,d0
        bra.s   .done
.ground:
        btst    #0,d3
        bne.s   .box
        bsr     part_none
        jsr     mark_chosen
.box:   moveq   #D_BOX,d0
.done:  movem.l (sp)+,d1-d6/a0-a1
        rts

; Is D1, D2 of view D7 on what is chosen, seen from its edge or a corner only? → Z clear if it is
part_near:
        movem.l d0-d4,-(sp)
        jsr     pane_set
        jsr     pane_unset
        jsr     handle_box
        beq.s   .no
        move.l  hb_r,d3
        sub.l   hb_l,d3
        cmp.l   #THIN,d3
        blt.s   .thin
        move.l  hb_b,d3
        sub.l   hb_t,d3
        cmp.l   #THIN,d3
        bge.s   .no
.thin:  move.l  hb_l,d3
        subq.l  #NEAR_THIN,d3
        cmp.l   d3,d1
        blt.s   .no
        move.l  hb_r,d3
        addq.l  #NEAR_THIN,d3
        cmp.l   d3,d1
        bgt.s   .no
        move.l  hb_t,d3
        subq.l  #NEAR_THIN,d3
        cmp.l   d3,d2
        blt.s   .no
        move.l  hb_b,d3
        addq.l  #NEAR_THIN,d3
        cmp.l   d3,d2
        bgt.s   .no
        movem.l (sp)+,d0-d4
        move.w  #0,ccr
        rts
.no:    movem.l (sp)+,d0-d4
        cmp.w   d0,d0
        rts

; Let go without having moved, D7 the view: part_hit it alone, or with Shift no longer
part_clicked:
        move.l  d0,-(sp)
        move.l  part_hit,d0
        bmi.s   .done
        bsr     part_click
.done:  move.l  (sp)+,d0
        rts

; choose_in_box, for parts: D1–D4 the box's left, top, right and bottom in sixteenths, mesh.s's points as the view has
; them. Corners in it; flat faces that are wholly in it and seen from in front, or if there are none those that are not
part_in_box:
        movem.l d0-d7/a0-a5,-(sp)
        cmp.w   #PART_CORNERS,part
        bne     .faces
        jsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        bsr     in_work
        beq.s   .on
        move.l  MO_V(a3),d0
        move.l  sel_v,a1
        add.l   d0,a1
        lsl.l   #4,d0
        move.l  ms_points,a0
        add.l   d0,a0
        move.l  MO_NV(a3),d5
        bra.s   .pnext
.point: bsr     .inside
        bne.s   .not
        move.b  #1,(a1)
.not:   addq.l  #1,a1
        lea     MS_PT(a0),a0
.pnext: subq.l  #1,d5
        bpl.s   .point
.on:    lea     MO_SIZE(a3),a3
        jsr     im_skip
.next:  dbf     d7,.object
        bra     .done
.faces: moveq   #1,d0
        bsr.s   .those
        bne     .done
        moveq   #0,d0
        bsr.s   .those
        bra     .done
; Those there, D0 = 1: only those seen from in front → Z clear if there were any
.those: movem.l d1-d7/a0-a5,-(sp)
        move.w  d0,box_seen
        clr.w   box_any
        moveq   #0,d6                           ; object by object: each flat face of it, once
.fobject:
        lea     ms_objs,a4
        move.l  d6,d0
        lsl.l   #5,d0
        add.l   d0,a4
        move.l  MO_NF(a4),d0
        beq     .fon
        move.l  MO_F(a4),d5
        move.l  ms_faces,a0
        lea     (a0,d5.l*8),a0
        move.l  ms_norms,a3
        lea     (a3,d5.l*8),a3
        movem.l d1-d2,-(sp)
        move.l  MO_V(a4),d1
        move.l  MO_NV(a4),d2
        bsr     adj_make
        movem.l (sp)+,d1-d2                     ; (the flags kept)
        bne     .full
        moveq   #0,d7
.each:  move.l  ad_seen,a1
        tst.b   (a1,d7.l)
        bne.s   .enext
        move.l  d7,d0
        bsr     flat_list
        move.l  d0,d5
        tst.w   box_seen
        beq.s   .any
        bsr     flat_seen
        beq.s   .enext
.any:   move.l  ad_stack,a5
.within:
        move.l  (a5)+,d0                        ; its three points
        move.l  ad_f,a2
        lea     (a2,d0.l*8),a2
        moveq   #2,d0
.corner:
        moveq   #0,d3
        move.w  (a2)+,d3
        lsl.l   #4,d3
        move.l  ms_points,a0
        add.l   d3,a0
        move.l  8(sp),d3                        ; (D3 as it came: the right)
        bsr.s   .inside
        bne.s   .enext
        dbf     d0,.corner
        subq.l  #1,d5
        bne.s   .within
        move.l  a5,d5                           ; all of them: chosen
        sub.l   ad_stack,d5
        lsr.l   #2,d5
        move.l  ad_stack,a5
        move.l  sel_f,a2
        add.l   MO_F(a4),a2
        move.w  #1,box_any
.take:  move.l  (a5)+,d0
        move.b  #1,(a2,d0.l)
        subq.l  #1,d5
        bne.s   .take
.enext: addq.l  #1,d7
        cmp.l   MO_NF(a4),d7
        blo     .each
        bsr     adj_free
.fon:   addq.l  #1,d6
        cmp.l   ms_nobj,d6
        blo     .fobject
.full:  tst.w   box_any
        movem.l (sp)+,d1-d7/a0-a5               ; (the flags kept)
        rts
.done:  jsr     mark_chosen
        movem.l (sp)+,d0-d7/a0-a5
        rts
.inside:                                        ; the point A0 in the box? → Z set if it is
        cmp.l   (a0),d1
        bgt.s   .out
        cmp.l   (a0),d3
        blt.s   .out
        cmp.l   4(a0),d2
        bgt.s   .out
        cmp.l   4(a0),d4
        blt.s   .out
        cmp.w   d0,d0
        rts
.out:   move.w  #0,ccr
        rts

; Is the flat face of the D0 faces in ad_stack seen from in front, as mesh.s's points are now? → Z clear if so
flat_seen:
        movem.l d0-d6/a0-a4,-(sp)
        move.l  ad_stack,a4
        move.l  ms_points,a3
        moveq   #0,d6                           ; D6 twice how large it is on the screen
.face:  move.l  (a4)+,d1
        move.l  ad_f,a0
        lea     (a0,d1.l*8),a0
        moveq   #0,d1
        move.w  (a0)+,d1
        lsl.l   #4,d1
        lea     (a3,d1.l),a1
        moveq   #0,d1
        move.w  (a0)+,d1
        lsl.l   #4,d1
        lea     (a3,d1.l),a2
        moveq   #0,d1
        move.w  (a0),d1
        lsl.l   #4,d1
        lea     (a3,d1.l),a0
        move.l  (a2),d1
        sub.l   (a1),d1
        move.l  4(a0),d2
        sub.l   4(a1),d2
        muls.l  d2,d1
        move.l  4(a2),d2
        sub.l   4(a1),d2
        move.l  (a0),d3
        sub.l   (a1),d3
        muls.l  d3,d2
        sub.l   d1,d2                           ; (down is more: the other way about)
        asr.l   #4,d2
        add.l   d2,d6
        subq.l  #1,d0
        bne.s   .face
        cmp.l   #32,d6
        sgt     d0
        tst.b   d0
        movem.l (sp)+,d0-d6/a0-a4               ; (the flags kept)
        rts

; ── Drawn ────────────────────────────────────────────────────────────────────

; The corners of the objects worked with over view D7, which has just been drawn (ms_points): those chosen orange. In
; the camera's only those that are seen
part_draw:
        cmp.w   #PART_CORNERS,part
        beq.s   .corners
        rts
.corners:
        movem.l d0-d7/a0-a5,-(sp)
        tst.l   ms_mem
        beq     .done
        move.w  d7,d6
        jsr     first_object
        lea     ms_objs,a3
        bra     .next
.object:
        bsr     in_work
        beq     .on
        move.l  MO_V(a3),d0
        move.l  sel_v,a4
        add.l   d0,a4
        lsl.l   #4,d0
        move.l  ms_points,a5
        add.l   d0,a5
        move.l  MO_NV(a3),d5
        bra     .pnext
.point: move.l  (a5),d1
        asr.l   #4,d1
        move.l  4(a5),d2
        asr.l   #4,d2
        cmp.l   #2,d1
        blt     .not
        cmp.l   #2,d2
        blt     .not
        move.l  ms_vw,d0
        subq.l  #3,d0
        cmp.l   d0,d1
        bgt     .not
        move.l  ms_vh,d0
        subq.l  #3,d0
        cmp.l   d0,d2
        bgt     .not
        cmp.w   #P_CAMERA,d6
        bne.s   .seen
        move.l  d2,d0                           ; is something much nearer there?
        mulu.l  ms_zline,d0
        move.l  ms_z,a0
        add.l   d0,a0
        move.l  (a0,d1.l*4),d0
        sub.l   8(a5),d0
        cmp.l   #$02000000,d0
        bgt.s   .not
.seen:  move.l  d2,d0
        mulu.l  ms_line,d0
        add.l   d1,d0
        move.l  ms_dst,a0
        add.l   d0,a0
        moveq   #C_WHITE,d4
        tst.b   (a4)
        beq.s   .plain
        move.w  #MS_MARK,d4
        bra.s   .dot
.plain: cmp.l   #MANY_CORNERS,ms_nv
        blo.s   .dot
        move.b  d4,(a0)
        bra.s   .not
.dot:   move.l  ms_line,d3                      ; three by three, dark round it
        sub.l   d3,a0
        sub.l   d3,a0
        moveq   #C_TEXT,d1
        move.b  d1,-1(a0)
        move.b  d1,(a0)
        move.b  d1,1(a0)
        moveq   #2,d2
.row:   add.l   d3,a0
        move.b  d1,-2(a0)
        move.b  d4,-1(a0)
        move.b  d4,(a0)
        move.b  d4,1(a0)
        move.b  d1,2(a0)
        dbf     d2,.row
        add.l   d3,a0
        move.b  d1,-1(a0)
        move.b  d1,(a0)
        move.b  d1,1(a0)
.not:   addq.l  #1,a4
        lea     MS_PT(a5),a5
.pnext: subq.l  #1,d5
        bpl     .point
.on:    lea     MO_SIZE(a3),a3
        jsr     im_skip
.next:  dbf     d7,.object
.done:  movem.l (sp)+,d0-d7/a0-a5
        rts

; ── Which faces are beside each other ────────────────────────────────────────

; Of the D0 faces at A0, whose points are numbered from D1 on, D2 of them: each one's sides, found by the point they go
; from. A side is face × 4 + 0, 1 or 2 → Z set if there was memory for it
adj_make:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,ad_f
        move.l  d0,ad_nf
        move.l  d1,ad_base
        move.l  d0,d6
        move.l  d2,d5
        lsl.l   #2,d2                           ; each point's first side, each side's next, a list of faces, those seen
        move.l  d0,d1
        mulu.l  #21,d1
        add.l   d2,d1
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,ad_mem
        beq.s   .full
        move.l  d0,a1                           ; A1 the points' first
        move.l  d0,ad_head
        lea     (a1,d5.l*4),a2                  ; A2 the sides' next
        move.l  a2,ad_next
        move.l  d6,d0
        lsl.l   #4,d0
        lea     (a2,d0.l),a3
        move.l  a3,ad_stack
        lea     (a3,d6.l*4),a3
        move.l  a3,ad_seen
        moveq   #-1,d7
        move.l  a1,a4
        bra.s   .hnext
.head:  move.l  d7,(a4)+
.hnext: subq.l  #1,d5
        bpl.s   .head
        move.l  d6,d5
        bra.s   .snext
.seen:  clr.b   (a3)+
.snext: subq.l  #1,d5
        bpl.s   .seen
        moveq   #0,d4                           ; D4 the side
        bra.s   .fnext
.face:  moveq   #2,d3
.side:  moveq   #0,d0
        move.w  (a0)+,d0
        sub.l   ad_base,d0
        move.l  (a1,d0.l*4),(a2)+
        move.l  d4,(a1,d0.l*4)
        addq.l  #1,d4
        dbf     d3,.side
        addq.l  #2,a0
        addq.l  #4,a2
        addq.l  #1,d4
.fnext: subq.l  #1,d6
        bpl.s   .face
        movem.l (sp)+,d0-d7/a0-a4
        cmp.w   d0,d0
        rts
.full:  moveq   #MSE_MEMORY,d0
        jsr     say_error
        movem.l (sp)+,d0-d7/a0-a4
        move.w  #0,ccr
        rts

adj_free:
        movem.l d0/a0,-(sp)
        move.l  ad_mem,a0
        rom     ROM_MEMFREE
        movem.l (sp)+,d0/a0
        rts

; The side of the face A0 whose line is bit D3 (2 the first … 0) → D0, D1 the points it goes between
adj_side:
        moveq   #0,d0
        moveq   #0,d1
        cmp.w   #1,d3
        beq.s   .second
        blt.s   .third
        move.w  (a0),d0
        move.w  2(a0),d1
        rts
.second:
        move.w  2(a0),d0
        move.w  4(a0),d1
        rts
.third: move.w  4(a0),d0
        move.w  (a0),d1
        rts

; The side from the point D0 to D1 → D2, −1 (N set) if there is none
adj_find:
        movem.l d0/d3/a0-a2,-(sp)
        move.l  ad_head,a0
        move.l  ad_next,a1
        sub.l   ad_base,d0
        move.l  (a0,d0.l*4),d2
        bmi.s   .out
.each:  move.l  d2,d3
        lsr.l   #2,d3
        move.l  ad_f,a2
        lea     (a2,d3.l*8),a2
        moveq   #3,d3
        and.l   d2,d3
        move.b  .ends(pc,d3.l),d3
        cmp.w   (a2,d3.l),d1
        beq.s   .out
        move.l  (a1,d2.l*4),d2
        bpl.s   .each
.out:   movem.l (sp)+,d0/d3/a0-a2
        tst.l   d2
        rts
.ends:  dc.b    2,4,0,0

; ── Objects given other faces ────────────────────────────────────────────────

; Every object with something chosen made anew by the routine A4, which works with wk_…: its points (wk_v, wk_nv, 1 in
; wk_p if chosen), its faces (wk_f, wk_nf, 1 in wk_s); it may add to them, and mark a face DEAD. What is chosen after
; that are the parts D6 (PART_…), as wk_p or wk_s says then. wk_undone ≠ 0: not after all (msg says why)
part_remake:
        movem.l d0-d7/a0-a6,-(sp)
        clr.l   ns_mem
        clr.w   wk_undone
        move.w  d6,ns_part
        bsr     part_most                       ; → D0 the faces of the largest object with something chosen, D1 of
        move.l  d0,d5                           ;   them all, D2 the first's points
        beq     .nothing
        move.l  d2,d4
        mulu.l  #66,d1                          ; (never more than three points and six faces more for each)
        move.l  d1,d3
        move.l  ms_nf,d1                        ; what is chosen then: never more than …
        mulu.l  #8,d1
        move.l  ms_nv,d0
        add.l   d0,d1
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,ns_mem
        beq     .full
        move.l  d0,ns_at
        move.l  d5,d1                           ; the room: D4 + 3 × D5 points of 6 + 4 + 1 bytes, 8 × D5 faces of 8 + 1
        mulu.l  #3,d1
        add.l   d1,d4
        addq.l  #4,d4
        move.l  d4,d1
        mulu.l  #11,d1
        move.l  d5,d0
        mulu.l  #72,d0
        add.l   d0,d1
        add.l   #64,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,wk_mem
        beq     .full
        move.l  d0,wk_map                       ; (longs, points, faces, then bytes)
        move.l  d0,a0
        lea     (a0,d4.l*4),a0
        move.l  a0,wk_v
        move.l  d4,d0
        mulu.l  #6,d0
        add.l   d0,a0
        addq.l  #3,a0
        move.l  a0,d0
        and.w   #$FFFC,d0
        move.l  d0,a0
        move.l  a0,wk_f
        move.l  d5,d0
        mulu.l  #64,d0
        add.l   d0,a0
        move.l  a0,wk_p
        add.l   d4,a0
        move.l  a0,wk_s
        move.l  d4,wk_most
        move.l  d3,d1
        moveq   #-1,d2
        jsr     im_begin                        ; → A1, A2, D7
        bne     .over
        lea     ms_objs,a3
        bra     .next
.object:
        bsr     wk_has
        beq     .stays
        bsr     wk_load
        movem.l d0-d7/a0-a6,-(sp)
        jsr     (a4)
        movem.l (sp)+,d0-d7/a0-a6
        tst.w   wk_undone
        bne     .drop
        bsr     wk_tidy
        bsr     wk_put
        bne     .large
        jsr     im_skip
        bra     .on
.stays: move.l  a3,-(sp)
        jsr     im_copy
        move.l  (sp)+,a3
        move.l  MO_NF(a3),d0                    ; nothing in it chosen then either
        cmp.w   #PART_FACES,ns_part
        beq.s   .none
        move.l  MO_NV(a3),d0
.none:  move.l  ns_at,a0
        bra.s   .nnext
.zero:  clr.b   (a0)+
.nnext: subq.l  #1,d0
        bpl.s   .zero
        move.l  a0,ns_at
.on:    lea     MO_SIZE(a3),a3
.next:  dbf     d7,.object
        tst.w   part_must                       ; (it had to do something, and did not: msg says why)
        beq.s   .did
        tst.l   part_done
        beq     .drop
.did:   bsr     im_exact
        jsr     im_end
        bne     .over
        move.w  ns_part,d0                      ; what is chosen now
        move.w  d0,part
        tst.l   ms_mem
        beq.s   .gone
        bsr     sel_new
        tst.w   part
        beq.s   .over
        move.l  sel_f,a1
        move.l  sel_nf,d0
        cmp.w   #PART_FACES,ns_part
        beq.s   .which
        move.l  sel_v,a1
        move.l  sel_nv,d0
.which: move.l  ns_mem,a0
        bra.s   .cnext
.chosen:
        move.b  (a0)+,(a1)+
.cnext: subq.l  #1,d0
        bpl.s   .chosen
        jsr     mark_chosen
        jsr     ticks
        bra.s   .over
.gone:  bsr     part_drop
        bra.s   .over
.large: moveq   #MSE_LARGE,d0
        jsr     say_error
        jsr     im_drop
        bra.s   .over
.drop:  jsr     im_drop
        jsr     beep
.over:  move.l  wk_mem,a0
        rom     ROM_MEMFREE
.free:  move.l  ns_mem,a0
        rom     ROM_MEMFREE
.done:  clr.w   part_must
        movem.l (sp)+,d0-d7/a0-a6
        rts
.full:  moveq   #MSE_MEMORY,d0
        jsr     say_error
        tst.l   ns_mem
        bne.s   .free
        bra.s   .done
.nothing:
        jsr     beep
        bra.s   .done

; Of the objects with something chosen: → D0 the most faces one has, D1 the faces of all of them, D2 the most points;
; Z set if there is none
part_most:
        movem.l d3-d4/a3,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        lea     ms_objs,a3
.each:  bsr.s   wk_has
        beq.s   .next
        move.l  MO_NF(a3),d4
        add.l   d4,d1
        cmp.l   d0,d4
        bls.s   .points
        move.l  d4,d0
.points:
        move.l  MO_NV(a3),d4
        cmp.l   d2,d4
        bls.s   .next
        move.l  d4,d2
.next:  lea     MO_SIZE(a3),a3
        addq.l  #1,d3
        cmp.l   ms_nobj,d3
        blo.s   .each
        movem.l (sp)+,d3-d4/a3
        tst.l   d0
        rts

; Is something of the object A3 (ms_objs) chosen? → Z clear if so (with faces their points are)
wk_has: movem.l d0/a0,-(sp)
        move.l  sel_v,a0
        add.l   MO_V(a3),a0
        move.l  MO_NV(a3),d0
        bra.s   .next
.each:  tst.b   (a0)+
        bne.s   .yes
.next:  subq.l  #1,d0
        bpl.s   .each
        movem.l (sp)+,d0/a0
        cmp.w   d0,d0
        rts
.yes:   movem.l (sp)+,d0/a0
        move.w  #0,ccr
        rts

; The object A2 (A3 its ms_objs) in the room
wk_load:
        movem.l d0-d1/a0-a1,-(sp)
        lea     OB_HEAD(a2),a0
        move.l  wk_v,a1
        moveq   #0,d0
        move.w  OB_NV(a2),d0
        move.l  d0,wk_nv
        bra.s   .pnext
.point: move.l  (a0)+,(a1)+
        move.w  (a0)+,(a1)+
.pnext: subq.l  #1,d0
        bpl.s   .point
        move.l  wk_f,a1
        moveq   #0,d0
        move.w  OB_NF(a2),d0
        move.l  d0,wk_nf
        bra.s   .fnext
.face:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
.fnext: subq.l  #1,d0
        bpl.s   .face
        move.l  sel_v,a0
        add.l   MO_V(a3),a0
        move.l  wk_p,a1
        move.l  wk_nv,d0
        move.l  wk_most,d1
        bsr.s   .marks
        move.l  sel_f,a0
        add.l   MO_F(a3),a0
        move.l  wk_s,a1
        move.l  wk_nf,d0
        move.l  d0,d1
        mulu.l  #8,d1
        bsr.s   .marks
        movem.l (sp)+,d0-d1/a0-a1
        rts
.marks: sub.l   d0,d1                           ; D0 of them, and nothing for the D1 − D0 that may come
        bra.s   .mnext
.mark:  move.b  (a0)+,(a1)+
.mnext: subq.l  #1,d0
        bpl.s   .mark
        bra.s   .cnext
.clear: clr.b   (a1)+
.cnext: subq.l  #1,d1
        bpl.s   .clear
        rts

; A point more, at D0, D1, D2 (hundredths) → D0 its number; too far out: wk_undone
wk_point:
        movem.l d1-d3/a0,-(sp)
        move.l  wk_nv,d3
        move.l  d3,-(sp)
        mulu.l  #6,d3
        move.l  wk_v,a0
        add.l   d3,a0
        bsr.s   .one
        move.l  d1,d0
        bsr.s   .one
        move.l  d2,d0
        bsr.s   .one
        addq.l  #1,wk_nv
        move.l  (sp)+,d0
        movem.l (sp)+,d1-d3/a0
        rts
.one:   move.w  d0,(a0)+
        tst.l   d0
        bpl.s   .far
        neg.l   d0
.far:   cmp.l   #WORLD,d0
        bls.s   .fits
        move.l  #txt_far,msg
        move.w  #1,wk_undone
.fits:  rts

; A face more, of the points D0, D1, D2, its lines and colour D3 (as a word)
wk_face:
        movem.l d4/a0,-(sp)
        move.l  wk_nf,d4
        move.l  wk_f,a0
        lea     (a0,d4.l*8),a0
        move.w  d0,(a0)+
        move.w  d1,(a0)+
        move.w  d2,(a0)+
        move.w  d3,(a0)
        addq.l  #1,wk_nf
        movem.l (sp)+,d4/a0
        rts

; Faces that are DEAD or have become a line, and points no face has, are gone from the room
wk_tidy:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  wk_f,a0
        move.l  a0,a1
        move.l  wk_s,a2
        move.l  a2,a3
        move.l  wk_nf,d7
        moveq   #0,d6
        bra.s   .fnext
.face:  move.b  (a2)+,d5
        move.l  (a0)+,d0
        move.l  (a0)+,d1
        move.l  d1,d2
        lsr.l   #8,d2
        cmp.b   #DEAD,d2
        beq.s   .fnext
        move.l  d0,d3                           ; its points: D3, D4, D2
        swap    d3
        move.w  d0,d4
        move.l  d1,d2
        swap    d2
        cmp.w   d3,d4
        beq.s   .fnext
        cmp.w   d4,d2
        beq.s   .fnext
        cmp.w   d3,d2
        beq.s   .fnext
        move.l  d0,(a1)+
        move.l  d1,(a1)+
        move.b  d5,(a3)+
        addq.l  #1,d6
.fnext: subq.l  #1,d7
        bpl.s   .face
        move.l  d6,wk_nf
        move.l  wk_map,a0                       ; the points that are left get their numbers
        move.l  wk_nv,d0
        bra.s   .cnext
.clear: clr.l   (a0)+
.cnext: subq.l  #1,d0
        bpl.s   .clear
        move.l  wk_map,a0
        move.l  wk_f,a1
        move.l  d6,d7
        moveq   #0,d0
        moveq   #1,d1
        bra.s   .unext
.used:  move.w  (a1)+,d0
        move.l  d1,(a0,d0.l*4)
        move.w  (a1)+,d0
        move.l  d1,(a0,d0.l*4)
        move.w  (a1)+,d0
        move.l  d1,(a0,d0.l*4)
        addq.l  #2,a1
.unext: subq.l  #1,d7
        bpl.s   .used
        move.l  wk_v,a1
        move.l  a1,a2
        move.l  wk_p,a3
        move.l  a3,a4
        move.l  wk_nv,d7
        moveq   #0,d5
        bra.s   .pnext
.point: move.b  (a3)+,d2
        move.l  (a1)+,d0
        move.w  (a1)+,d1
        tst.l   (a0)+
        beq.s   .pnext
        move.l  d5,-4(a0)
        addq.l  #1,d5
        move.l  d0,(a2)+
        move.w  d1,(a2)+
        move.b  d2,(a4)+
.pnext: subq.l  #1,d7
        bpl.s   .point
        move.l  d5,wk_nv
        move.l  wk_map,a0
        move.l  wk_f,a1
        moveq   #0,d0
        bra.s   .rnext
.number:
        move.w  (a1),d0
        move.w  2(a0,d0.l*4),(a1)+
        move.w  (a1),d0
        move.w  2(a0,d0.l*4),(a1)+
        move.w  (a1),d0
        move.w  2(a0,d0.l*4),(a1)+
        addq.l  #2,a1
.rnext: subq.l  #1,d6
        bpl.s   .number
        movem.l (sp)+,d0-d7/a0-a4
        rts

; What is in the room after the others at A1, with the object A2's name; nothing if it has no faces left. → Z clear if it
; is too much for one object
wk_put: movem.l d0/a0,-(sp)
        move.l  wk_nf,d0
        beq     .done
        cmp.l   #65535,d0
        bhi     .large
        cmp.l   #65535,wk_nv
        bhi     .large
        move.l  a2,a0
        moveq   #3,d0
.name:  move.l  (a0)+,(a1)+
        dbf     d0,.name
        move.w  wk_nv+2,(a1)+
        move.w  wk_nf+2,(a1)+
        move.l  OB_CHOSEN(a2),(a1)+
        move.l  wk_v,a0
        move.l  wk_nv,d0
        bra.s   .pnext
.point: move.l  (a0)+,(a1)+
        move.w  (a0)+,(a1)+
.pnext: subq.l  #1,d0
        bpl.s   .point
        move.l  wk_f,a0
        move.l  wk_nf,d0
        bra.s   .fnext
.face:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
.fnext: subq.l  #1,d0
        bpl.s   .face
        addq.l  #1,im_objs
        move.l  a1,-(sp)
        move.l  ns_at,a1
        move.l  wk_s,a0
        move.l  wk_nf,d0
        cmp.w   #PART_FACES,ns_part
        beq.s   .cnext
        move.l  wk_p,a0
        move.l  wk_nv,d0
        bra.s   .cnext
.chosen:
        move.b  (a0)+,(a1)+
.cnext: subq.l  #1,d0
        bpl.s   .chosen
        move.l  a1,ns_at
        move.l  (sp)+,a1
.done:  movem.l (sp)+,d0/a0
        cmp.w   d0,d0
        rts
.large: movem.l (sp)+,d0/a0
        move.w  #0,ccr
        rts

; The objects made (up to A1) in no more memory than they take: Undo keeps them
im_exact:
        movem.l d0-d2/a0/a2,-(sp)
        move.l  a1,d1
        sub.l   im_mem,d1
        move.l  d1,-(sp)
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  (sp)+,d1
        tst.l   d0
        beq.s   .done                           ; (no memory: as it is)
        move.l  im_mem,a0
        move.l  d0,im_mem
        move.l  d0,a1
        move.l  a0,a2
        lsr.l   #1,d1
.copy:  move.w  (a0)+,(a1)+
        subq.l  #1,d1
        bne.s   .copy
        move.l  a2,a0
        rom     ROM_MEMFREE
.done:  movem.l (sp)+,d0-d2/a0/a2
        rts

; ── What can be done with faces ──────────────────────────────────────────────

; Delete: the faces chosen are gone, and one sees into it. Corners: not
part_delete:
        cmp.w   #PART_FACES,part
        bne.s   .corners
        bsr     any_chosen
        beq.s   .no
        lea     .each(pc),a4
        moveq   #PART_FACES,d6
        bsr     part_remake
        jmp     redraw
.corners:
        move.l  #txt_not_corners,msg
.no:    jmp     refused
.each:  move.l  wk_f,a0
        move.l  wk_s,a1
        move.l  wk_nf,d0
        bra.s   .next
.face:  tst.b   (a1)+
        beq.s   .stays
        move.b  #DEAD,6(a0)
.stays: addq.l  #8,a0
.next:  subq.l  #1,d0
        bpl.s   .face
        rts

; The colour cur_rgb for the faces chosen
part_colour:
        movem.l d0-d3/d6-d7/a0-a4,-(sp)
        cmp.w   #PART_FACES,part
        bne.s   .done
        bsr     any_chosen
        beq.s   .done
        moveq   #0,d1
        move.l  cur_rgb,d2
        jsr     im_begin                        ; → D3 its number
        bne.s   .done
        move.l  sel_f,a4
        bra.s   .next
.each:  jsr     im_copy
        lea     OB_HEAD(a3),a0
        moveq   #0,d0
        move.w  OB_NV(a3),d0
        mulu.l  #6,d0
        add.l   d0,a0
        moveq   #0,d0
        move.w  OB_NF(a3),d0
        bra.s   .fnext
.face:  tst.b   (a4)+
        beq.s   .not
        move.b  d3,7(a0)
.not:   addq.l  #8,a0
.fnext: subq.l  #1,d0
        bpl.s   .face
.next:  dbf     d7,.each
        jsr     colour_drop
        jsr     im_end
.done:  movem.l (sp)+,d0-d3/d6-d7/a0-a4
        rts

; Pull Out: asked how far
ask_pull:
        cmp.w   #PART_FACES,part
        bne.s   .how
        bsr     any_chosen
        beq.s   .how
        lea     line,a1
        move.l  pull_by,d0
        jsr     put_hundredths
        move.l  pull_in,d0
        beq.s   .straight
        move.b  #',',(a1)+
        jsr     put_hundredths
.straight:
        clr.b   (a1)
        lea     line,a0
        moveq   #ASK_PULL,d0
        jsr     ask
        jmp     redraw
.how:   move.l  #txt_first_faces,msg
        jmp     refused

; The faces chosen pulled out D0 (hundredths; less than 0: pushed in), those beside each other together, with new
; sides from where they were; and D1 smaller all the way round (less than 0: larger), which makes the sides slant
part_pull:
        move.l  d0,pull_by
        move.l  d1,pull_in
        clr.w   pull_id
        move.l  #txt_crossing,msg
        lea     pull_object(pc),a4
        moveq   #PART_FACES,d6
        bsr     part_remake
        tst.w   wk_undone
        bne.s   .not
        clr.l   msg
.not:   jmp     redraw

pull_object:
        move.l  wk_f,a0
        move.l  wk_nf,d0
        moveq   #0,d1
        move.l  wk_nv,d2
        bsr     adj_make
        beq.s   .made
        move.w  #1,wk_undone
        rts
.made:  move.l  wk_map,a0                       ; no point has another yet
        move.l  wk_nv,d0
        bra.s   .cnext
.clear: move.l  #-1,(a0)+
.cnext: subq.l  #1,d0
        bpl.s   .clear
        moveq   #0,d7
.each:  move.l  wk_s,a0
        tst.b   (a0,d7.l)
        beq.s   .next
        move.l  ad_seen,a0
        tst.b   (a0,d7.l)
        bne.s   .next
        bsr.s   .piece
.next:  addq.l  #1,d7
        cmp.l   ad_nf,d7
        blo.s   .each
        bra     adj_free
; Those chosen that are beside D7, and beside those …
.piece: movem.l d7,-(sp)
        move.l  ad_stack,a4                     ; A4 the one looked at, A5 where the next goes
        move.l  a4,a5
        move.l  d7,(a5)+
        move.l  ad_seen,a2
        addq.b  #1,pull_id+1                    ; (each piece its number, never 0)
        bne.s   .number
        addq.b  #1,pull_id+1
.number:
        move.b  pull_id+1,(a2,d7.l)
        moveq   #0,d6                           ; D6 the sides it has to the others
        fmove.l #0,fp5                          ; FP5, FP6, FP7 the way it looks: the larger faces the most
        fmove.x fp5,fp6
        fmove.x fp5,fp7
.face:  move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        bsr     wk_cross                        ; → FP0, FP1, FP2
        fadd.x  fp0,fp5
        fadd.x  fp1,fp6
        fadd.x  fp2,fp7
        moveq   #2,d3
.side:  bsr     adj_side
        exg     d0,d1
        bsr     adj_find
        bmi.s   .edge
        lsr.l   #2,d2
        move.l  wk_s,a1
        tst.b   (a1,d2.l)
        beq.s   .edge
        tst.b   (a2,d2.l)
        bne.s   .snext
        move.b  pull_id+1,(a2,d2.l)
        move.l  d2,(a5)+
        bra.s   .snext
.edge:  addq.l  #1,d6
.snext: dbf     d3,.side
        cmp.l   a5,a4
        bne.s   .face
        tst.l   d6
        beq     .whole                          ; (all of it round: nothing to pull it from)
        fmove.x fp5,fp0
        fmul.x  fp0,fp0
        fmove.x fp6,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fmove.x fp7,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fmove.l #0,fp1
        fcmp.x  fp1,fp0
        fbeq    .whole
        fdiv.x  fp0,fp5
        fdiv.x  fp0,fp6
        fdiv.x  fp0,fp7
        fmove.d fp5,pull_n
        fmove.d fp6,pull_n+8
        fmove.d fp7,pull_n+16
        fmove.l pull_by,fp1
        fmul.x  fp1,fp5
        fmul.x  fp1,fp6
        fmul.x  fp1,fp7
        fmove.l fp5,d0
        fmove.l fp6,d1
        fmove.l fp7,d2
        movem.l d0-d2,pull_way
        move.l  wk_nv,d5                        ; D5 the first of its new points
        move.l  ad_stack,a4
.again: move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        moveq   #2,d3
.point: moveq   #0,d0
        move.w  (a0)+,d0
        bsr     .moved                          ; → D0 the one it has there
        dbf     d3,.point
        cmp.l   a5,a4
        bne.s   .again
        bsr     ring_close                      ; (short sides may be gone)
        move.l  ad_stack,a4
.walls: move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        moveq   #2,d3                           ; the new sides, in its colour
.wall:  bsr     adj_side
        movem.l d0-d1,-(sp)
        exg     d0,d1
        bsr     adj_find
        move.l  d2,wall_by                      ; what is beside it there
        movem.l (sp)+,d0-d1                     ; (the flags: movem leaves them)
        bmi.s   .new
        lsr.l   #2,d2
        move.l  wk_s,a1
        tst.b   (a1,d2.l)
        bne.s   .wnext
.new:   movem.l d3-d4,-(sp)
        moveq   #0,d3
        move.b  7(a0),d3
        move.l  d0,d4                           ; D4 from, D1 to: from, to, to's new; from, to's new, from's new
        move.l  d1,d0
        bsr     .moved
        move.l  d0,d2
        move.l  d4,d0
        bsr     wall_lines
        bsr     wk_face
        bsr     .moved
        exg     d0,d2                           ; (D0 to's new, D2 from's new)
        move.l  d0,d1
        move.l  d4,d0
        and.w   #$FF,d3
        or.w    #3<<8,d3
        bsr     wk_face
        movem.l (sp)+,d3-d4
.wnext: dbf     d3,.wall
        cmp.l   a5,a4
        bne     .walls
        bsr     ring_fill                       ; the face itself anew, if it is smaller and one flat one …
        bne     .whole
        clr.l   pull_left
        clr.l   pull_left+4
        move.l  ad_stack,a4                     ; … or its faces go to the new points
.go:    move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        bsr     wk_cross
        fmove.d fp0,wall_way
        fmove.d fp1,wall_way+8
        fmove.d fp2,wall_way+16
        moveq   #2,d3
.corner:
        moveq   #0,d0
        move.w  (a0),d0
        bsr     .moved
        move.w  d0,(a0)+
        dbf     d3,.corner
        tst.l   pull_in
        beq.s   .right
        subq.l  #6,a0
        bsr     turned_round
        beq.s   .right
        move.w  #1,wk_undone
.right:
        cmp.l   a5,a4
        bne.s   .go
        tst.l   pull_in                         ; is there anything left of it?
        beq.s   .whole
        fmove.d pull_left,fp0
        fcmp.l  #0,fp0
        fbgt    .whole
        move.w  #1,wk_undone
.whole: movem.l (sp)+,d7
        rts
; The new point for D0 (one of this piece's: from D5 on) → D0, made if there is none
.moved: movem.l d1-d3/a0-a1,-(sp)
        move.l  wk_map,a1
        lea     (a1,d0.l*4),a1
        cmp.l   (a1),d5
        ble.s   .there
        move.l  wk_v,a0
        mulu.l  #6,d0
        add.l   d0,a0
        move.w  2(a0),d1
        ext.l   d1
        move.w  4(a0),d2
        ext.l   d2
        move.w  (a0),d0
        ext.l   d0
        add.l   pull_way,d0
        add.l   pull_way+4,d1
        add.l   pull_way+8,d2
        tst.l   pull_in
        beq.s   .out
        movem.l d0-d2,-(sp)
        move.l  a1,d0
        sub.l   wk_map,d0
        lsr.l   #2,d0
        bsr     pull_inwards                    ; → D0, D1, D2
        add.l   (sp)+,d0
        add.l   (sp)+,d1
        add.l   (sp)+,d2
.out:   bsr     wk_point
        move.l  d0,(a1)
.there: move.l  (a1),d0
        movem.l (sp)+,d1-d3/a0-a1
        rts

; The new points of the piece in hand (from number D5 on; its faces from ad_stack to A5): a side that would go the other
; way now, or is no longer there, is gone, and its two ends are one point between them; and so on with that
ring_close:
        movem.l d0-d7/a0-a6,-(sp)
        tst.l   pull_in
        beq     .done
        move.l  wk_nv,d6
        sub.l   d5,d6                           ; D6 how many
        move.l  d6,d1
        mulu.l  #20,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,ring_mem
        beq     .done
        move.l  d0,a6                           ; A6 for each: the sum of those that are one with it (x, y, z, how many),
        move.l  d0,a0                           ;   and which it is one with
        move.l  wk_v,a1
        move.l  d5,d0
        mulu.l  #6,d0
        add.l   d0,a1
        moveq   #0,d0
.each:  move.w  (a1)+,d1
        ext.l   d1
        move.l  d1,(a0)+
        move.w  (a1)+,d1
        ext.l   d1
        move.l  d1,(a0)+
        move.w  (a1)+,d1
        ext.l   d1
        move.l  d1,(a0)+
        move.l  #1,(a0)+
        move.l  d0,(a0)+
        addq.l  #1,d0
        cmp.l   d6,d0
        blo.s   .each
.round: moveq   #0,d7                           ; D7 is any gone this time?
        move.l  ad_stack,a4
.face:  move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        moveq   #2,d3
.side:  bsr     adj_side
        exg     d0,d1
        bsr     adj_find
        exg     d0,d1
        tst.l   d2                              ; on the piece's edge?
        bmi.s   .edge
        lsr.l   #2,d2
        move.l  wk_s,a1
        tst.b   (a1,d2.l)
        bne     .next
.edge:  move.l  wk_map,a1
        move.l  (a1,d0.l*4),d2                  ; A2, A3 what its ends are one with
        sub.l   d5,d2
        mulu.l  #20,d2
        move.l  16(a6,d2.l),d2
        mulu.l  #20,d2
        lea     (a6,d2.l),a2
        move.l  (a1,d1.l*4),d2
        sub.l   d5,d2
        mulu.l  #20,d2
        move.l  16(a6,d2.l),d2
        mulu.l  #20,d2
        lea     (a6,d2.l),a3
        cmp.l   a2,a3
        beq     .next
        movem.l a0/a2-a3,-(sp)
        move.l  wk_v,a1
        mulu.l  #6,d0
        lea     (a1,d0.l),a0
        mulu.l  #6,d1
        add.l   d1,a1
        fmove.l 12(a2),fp5
        fmove.l 12(a3),fp6
        fmove.l #0,fp0
        moveq   #2,d0
.axis:  fmove.w (a1)+,fp1                       ; as it went …
        fsub.w  (a0)+,fp1
        fmove.l (a3)+,fp2                       ; … and as it goes (hundredths, as they will be)
        fdiv.x  fp6,fp2
        fint.x  fp2,fp2
        fmove.l (a2)+,fp3
        fdiv.x  fp5,fp3
        fint.x  fp3,fp3
        fsub.x  fp3,fp2
        fmul.x  fp2,fp1
        fadd.x  fp1,fp0
        dbf     d0,.axis
        movem.l (sp)+,a0/a2-a3
        fmove.l #0,fp1
        fcmp.x  fp1,fp0
        fbgt    .next
        moveq   #1,d7
        move.l  16(a3),d0                       ; those of A3 are A2's
        move.l  16(a2),d1
        move.l  (a3),d2
        add.l   d2,(a2)
        move.l  4(a3),d2
        add.l   d2,4(a2)
        move.l  8(a3),d2
        add.l   d2,8(a2)
        move.l  12(a3),d2
        add.l   d2,12(a2)
        move.l  a6,a1
        move.l  d6,d2
.whose: cmp.l   16(a1),d0
        bne.s   .not
        move.l  d1,16(a1)
.not:   lea     20(a1),a1
        subq.l  #1,d2
        bne.s   .whose
.next:  dbf     d3,.side
        cmp.l   a5,a4
        bne     .face
        tst.w   d7
        bne     .round
        moveq   #0,d0                           ; where they are now
        move.l  a6,a0
.put:   cmp.l   16(a0),d0
        bne.s   .other
        cmp.l   #1,12(a0)
        beq.s   .other
        move.l  d0,d1
        add.l   d5,d1
        mulu.l  #6,d1
        move.l  wk_v,a1
        add.l   d1,a1
        move.l  a0,a2
        moveq   #2,d3
.mean:  fmove.l (a2)+,fp0
        fdiv.l  12(a0),fp0
        fmove.w fp0,(a1)+
        dbf     d3,.mean
.other: lea     20(a0),a0
        addq.l  #1,d0
        cmp.l   d6,d0
        blo.s   .put
        move.l  wk_map,a0                       ; and whose they are
        move.l  d5,d0
        bra.s   .mnext
.map:   move.l  (a0)+,d1
        cmp.l   d5,d1
        blt.s   .mnext
        sub.l   d5,d1
        mulu.l  #20,d1
        move.l  16(a6,d1.l),d1
        add.l   d5,d1
        move.l  d1,-4(a0)
.mnext: dbf     d0,.map
        move.l  ring_mem,a0
        rom     ROM_MEMFREE
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The piece in hand, if it is one flat face of one colour and gets smaller: what its new edge is round, holes and all, cut
; in faces again (solid_make.i does it for letters) → Z clear if so; else its own faces are to be moved
ring_fill:
        movem.l d0-d7/a0-a6,-(sp)
        clr.l   ring_mem
        tst.l   pull_in
        beq     .not
        move.l  wk_nv,d6
        sub.l   d5,d6                           ; D6 how many new points
        move.l  d6,d1
        lsl.l   #3,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,ring_mem
        beq     .not
        move.l  d0,a6                           ; A6 the one after each round the edge, then whose points the outlines' are
        move.l  a6,a0
        move.l  d6,d0
.clear: move.l  #-1,(a0)+
        subq.l  #1,d0
        bne.s   .clear
        move.l  ad_stack,a4
        move.l  (a4),d0
        move.l  ad_f,a0
        move.b  7(a0,d0.l*8),d7                 ; D7 its colour
.face:  move.l  (a4)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        cmp.b   7(a0),d7
        bne     .not
        bsr     wk_cross                        ; does it look the piece's way?
        fmove.x fp0,fp3
        fmul.x  fp3,fp3
        fmove.x fp1,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3
        fmul.d  same_plane,fp3
        fmul.d  pull_n,fp0
        fmul.d  pull_n+8,fp1
        fmul.d  pull_n+16,fp2
        fadd.x  fp1,fp0
        fadd.x  fp2,fp0
        fcmp.x  fp3,fp0
        fblt    .not
        moveq   #2,d3
.side:  bsr     adj_side
        exg     d0,d1
        bsr     adj_find
        exg     d0,d1
        tst.l   d2
        bmi.s   .edge
        lsr.l   #2,d2
        move.l  wk_s,a1
        tst.b   (a1,d2.l)
        beq.s   .edge
        btst    d3,6(a0)                        ; (a line in it: more than one)
        bne     .not
        bra.s   .next
.edge:  move.l  wk_map,a1
        move.l  (a1,d0.l*4),d0
        move.l  (a1,d1.l*4),d1
        sub.l   d5,d0
        sub.l   d5,d1
        cmp.l   d0,d1
        beq.s   .next
        tst.l   (a6,d0.l*4)                     ; (two edges in one point)
        bpl     .not
        move.l  d1,(a6,d0.l*4)
.next:  dbf     d3,.side
        cmp.l   a5,a4
        bne     .face
        ; across (in_ways) and up (24 on), so that the edge goes against the clock
        fmove.d pull_n,fp0
        fabs.x  fp0,fp0
        fmove.d pull_n+8,fp1
        fabs.x  fp1,fp1
        fmove.d pull_n+16,fp2
        fabs.x  fp2,fp2
        lea     in_ways,a0
        moveq   #5,d0
.zero:  clr.l   (a0)+
        dbf     d0,.zero
        lea     in_ways,a0                      ; the axis it looks along the least: the start of up
        fcmp.x  fp1,fp0
        fbgt    .noy
        fcmp.x  fp2,fp0
        fbgt    .z
        fmove.d pull_n,fp3
        bra.s   .least
.noy:   fcmp.x  fp2,fp1
        fbgt    .z
        addq.l  #8,a0
        fmove.d pull_n+8,fp3
        bra.s   .least
.z:     lea     16(a0),a0
        fmove.d pull_n+16,fp3
.least: move.l  #$3FF00000,(a0)                 ; (1.0) less what it has of the way out, 1 long
        fmove.l #1,fp4
        fmove.x fp3,fp5
        fmul.x  fp5,fp5
        fsub.x  fp5,fp4
        fsqrt.x fp4,fp4
        lea     in_ways,a0
        lea     pull_n,a1
        moveq   #2,d0
.up:    fmove.d (a1)+,fp0
        fmul.x  fp3,fp0
        fneg.x  fp0,fp0
        fadd.d  (a0),fp0
        fdiv.x  fp4,fp0
        fmove.d fp0,24(a0)
        addq.l  #8,a0
        dbf     d0,.up
        lea     in_ways+24,a0                   ; across = up × the way out
        lea     pull_n,a1
        fmove.d 8(a0),fp0
        fmul.d  16(a1),fp0
        fmove.d 16(a0),fp1
        fmul.d  8(a1),fp1
        fsub.x  fp1,fp0
        fmove.d fp0,in_ways
        fmove.d 16(a0),fp0
        fmul.d  (a1),fp0
        fmove.d (a0),fp1
        fmul.d  16(a1),fp1
        fsub.x  fp1,fp0
        fmove.d fp0,in_ways+8
        fmove.d (a0),fp0
        fmul.d  8(a1),fp0
        fmove.d 8(a0),fp1
        fmul.d  (a1),fp1
        fsub.x  fp1,fp0
        fmove.d fp0,in_ways+16
        ; its outlines
        jsr     gn_begin
        bne     .not
        fmove.l #0,fp7                          ; FP7 how large they are together
        fmove.d fp7,pull_left
        moveq   #0,d3
.ring:  move.l  d3,d2
        tst.l   (a6,d2.l*4)
        bmi     .rnext
        move.l  ct_n,d0
        cmp.l   #CT_MAX,d0
        bhs     .not
        mulu.l  #20,d0
        move.l  ct_at,a2
        add.l   d0,a2
        move.l  pt_n,(a2)
        clr.l   4(a2)
.point: cmp.l   #PT_MAX,pt_n
        bhs     .not
        move.l  pt_n,d0
        lea     (a6,d6.l*4),a0
        move.l  d2,(a0,d0.l*4)
        move.l  pt_x,a0
        lea     (a0,d0.l*8),a0
        move.l  d2,d1
        add.l   d5,d1
        mulu.l  #6,d1
        move.l  wk_v,a1
        add.l   d1,a1
        lea     in_ways,a3
        bsr     .along
        move.l  d0,(a0)+
        lea     in_ways+24,a3
        bsr     .along
        move.l  d0,(a0)
        addq.l  #1,pt_n
        addq.l  #1,4(a2)
        move.l  (a6,d2.l*4),d1
        bmi     .not                            ; (it goes nowhere)
        move.l  #-1,(a6,d2.l*4)
        move.l  d1,d2
        cmp.l   d3,d2
        bne.s   .point
        cmp.l   #3,4(a2)
        bhs.s   .ringed
        move.l  (a2),pt_n                       ; (closed to a line or a point: nothing)
        bra.s   .rnext
.ringed:
        jsr     ct_area
        fmove.d fp0,8(a2)
        fadd.d  pull_left,fp0
        fmove.d fp0,pull_left
        move.l  #-1,16(a2)
        addq.l  #1,ct_n
.rnext: addq.l  #1,d3
        cmp.l   d6,d3
        blo     .ring
        fmove.d pull_left,fp0
        fcmp.l  #0,fp0
        fble    .none
        moveq   #0,d0
        jsr     ct_together
        moveq   #0,d4
        move.l  pt_n,d3                         ; D3 how many faces it is to be: one a point, two more a hole, two less
        move.l  ct_at,a2                        ;   an outline
.cut:   subq.l  #2,d3
        fmove.d 8(a2),fp0
        fcmp.l  #0,fp0
        fble    .hole
        jsr     cut_up
        bra.s   .cnext
.hole:  addq.l  #4,d3
.cnext: lea     20(a2),a2
        addq.l  #1,d4
        cmp.l   ct_n,d4
        blo.s   .cut
        tst.w   gn_full
        bne     .not
        add.l   d3,d3
        cmp.l   gn_nf,d3                        ; (fewer: a corner was left out)
        bne     .none
        tst.l   d3
        beq     .none
        fmove.l #0,fp7                          ; are its faces as large together? (Else the edge crosses itself)
        move.l  gn_f,a0
        move.l  pt_x,a3
.sum:   moveq   #0,d0
        move.w  (a0),d0
        lea     (a3,d0.l*8),a1
        move.w  2(a0),d0
        lea     (a3,d0.l*8),a4
        move.w  4(a0),d0
        lea     (a3,d0.l*8),a5
        jsr     turns
        fabs.x  fp0,fp0
        fadd.x  fp0,fp7
        lea     16(a0),a0                       ; (every other one is for behind)
        subq.l  #2,d3
        bgt.s   .sum
        fsub.d  pull_left,fp7
        fabs.x  fp7,fp7
        fmove.d pull_left,fp0
        fmul.d  hair_off,fp0
        fcmp.x  fp0,fp7
        fbgt    .none
        move.l  52(sp),a5                       ; (as it came)
        move.l  ad_stack,a4                     ; so the old ones go
.gone:  move.l  (a4)+,d0
        move.l  ad_f,a0
        move.b  #DEAD,6(a0,d0.l*8)
        cmp.l   a5,a4
        bne.s   .gone
        move.l  gn_f,a0
        move.l  gn_nf,d4
        lea     (a6,d6.l*4),a3
.new:   moveq   #0,d0
        move.w  (a0),d0
        move.l  (a3,d0.l*4),d0
        add.l   d5,d0
        moveq   #0,d1
        move.w  2(a0),d1
        move.l  (a3,d1.l*4),d1
        add.l   d5,d1
        moveq   #0,d2
        move.w  4(a0),d2
        move.l  (a3,d2.l*4),d2
        add.l   d5,d2
        moveq   #0,d3
        move.b  6(a0),d3
        lsl.w   #8,d3
        move.b  d7,d3
        move.l  wk_s,a1
        add.l   wk_nf,a1
        move.b  #1,(a1)
        bsr     wk_face
        lea     16(a0),a0
        subq.l  #2,d4
        bgt.s   .new
        bra.s   .filled
.none:  move.w  #1,wk_undone                    ; nothing left, or it crosses itself
.filled:
        bsr.s   .free
        movem.l (sp)+,d0-d7/a0-a6
        move.w  #0,ccr
        rts
.not:   bsr.s   .free
        movem.l (sp)+,d0-d7/a0-a6
        cmp.w   d0,d0
        rts
.free:  move.l  ring_mem,a0
        rom     ROM_MEMFREE
        rts
.along: fmove.w (a1),fp0                        ; the point A1 along the way A3, in sixteenths → D0
        fmul.d  (a3),fp0
        fmove.w 2(a1),fp1
        fmul.d  8(a3),fp1
        fadd.x  fp1,fp0
        fmove.w 4(a1),fp1
        fmul.d  16(a3),fp1
        fadd.x  fp1,fp0
        fmul.l  #16,fp0
        fmove.l fp0,d0
        rts

; Does the face A0 look the other way than it did (wall_way)? → Z clear if so. (A sliver may: rounded to hundredths)
turned_round:
        movem.l d0/a1-a3,-(sp)
        bsr     wk_cross
        lea     wall_way,a1
        fmove.l #0,fp5
        moveq   #2,d0
.long:  fmove.d (a1)+,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp5
        dbf     d0,.long
        fmove.l #0,fp4
        fcmp.x  fp4,fp5
        fbeq    .no
        fsqrt.x fp5,fp5
        fmul.d  wall_way,fp0
        fmul.d  wall_way+8,fp1
        fmul.d  wall_way+16,fp2
        fadd.x  fp1,fp0
        fadd.x  fp2,fp0
        fdiv.x  fp5,fp0                         ; FP0 how large it is, the old way
        fmove.d pull_left,fp3
        fadd.x  fp0,fp3
        fmove.d fp3,pull_left
        moveq   #0,d0
        move.w  (a0),d0
        mulu.l  #6,d0
        move.l  wk_v,a1
        add.l   d0,a1
        moveq   #0,d0
        move.w  2(a0),d0
        mulu.l  #6,d0
        move.l  wk_v,a2
        add.l   d0,a2
        moveq   #0,d0
        move.w  4(a0),d0
        mulu.l  #6,d0
        move.l  wk_v,a3
        add.l   d0,a3
        moveq   #2,d0                           ; FP4 about how long two of its sides are: no side is longer
.side:  fmove.w (a2),fp3
        fsub.w  (a1)+,fp3
        fabs.x  fp3,fp3
        fadd.x  fp3,fp4
        fmove.w (a3)+,fp3
        fsub.w  (a2)+,fp3
        fabs.x  fp3,fp3
        fadd.x  fp3,fp4
        dbf     d0,.side
        move.l  pull_in,d0                      ; (so thin a sliver may be: a little more the further in)
        bpl.s   .in
        neg.l   d0
.in:    lsr.l   #4,d0
        addq.l  #3,d0
        neg.l   d0
        fmul.l  d0,fp4
        fcmp.x  fp4,fp0
        fbge    .no
        movem.l (sp)+,d0/a1-a3
        move.w  #0,ccr
        rts
.no:    movem.l (sp)+,d0/a1-a3
        cmp.w   d0,d0
        rts

; How far the point D0 of the piece in hand (those with pull_id in ad_seen) goes for all its sides to come pull_in
; closer → D0, D1, D2; nothing for one that is not on the edge of it
pull_inwards:
        movem.l d3-d7/a0-a4,-(sp)
        move.l  d0,d6
        lea     in_ways,a4                      ; the way in from the side to it, and from the one after it
        moveq   #0,d7                           ; bit 0, bit 1: there is one
        move.l  ad_head,a0
        move.l  (a0,d6.l*4),d4                  ; D4 a side that goes from it
        bmi     .all
.side:  move.l  d4,d5
        lsr.l   #2,d5
        move.l  ad_seen,a0
        move.b  (a0,d5.l),d0
        cmp.b   pull_id+1,d0
        bne     .next
        move.l  ad_f,a3
        lea     (a3,d5.l*8),a3
        moveq   #3,d3
        and.l   d4,d3
        moveq   #0,d0                           ; the point after it: a side of the piece's edge?
        lea     side_after,a0
        move.b  (a0,d3.l),d0
        move.w  (a3,d0.l),d0
        and.l   #$FFFF,d0
        move.l  d0,d5
        move.l  d6,d1
        bsr     adj_find
        bsr     .chosen
        bne.s   .before
        move.l  d6,d0
        move.l  d5,d1
        lea     24(a4),a1
        bsr     way_in
        bset    #1,d7
.before:
        moveq   #0,d1                           ; and the one before it?
        lea     side_last,a0
        move.b  (a0,d3.l),d1
        move.w  (a3,d1.l),d1
        and.l   #$FFFF,d1
        move.l  d1,d5
        move.l  d6,d0
        bsr     adj_find
        bsr     .chosen
        bne.s   .next
        move.l  d5,d0
        move.l  d6,d1
        move.l  a4,a1
        bsr     way_in
        bset    #0,d7
.next:  move.l  ad_next,a0
        move.l  (a0,d4.l*4),d4
        bpl     .side
.all:   moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        cmp.w   #3,d7
        bne.s   .done
        fmove.l #1,fp3                          ; both added, and longer the sharper the corner
        moveq   #2,d3
        move.l  a4,a0
.dot:   fmove.d (a0),fp0
        fmul.d  24(a0),fp0
        fadd.x  fp0,fp3
        addq.l  #8,a0
        dbf     d3,.dot
        fcmp.d  sharpest,fp3
        fbge    .blunt
        fmove.d sharpest,fp3
.blunt: fmove.l pull_in,fp4
        fdiv.x  fp3,fp4
        fmove.d (a4),fp0
        fadd.d  24(a4),fp0
        fmul.x  fp4,fp0
        fmove.l fp0,d0
        fmove.d 8(a4),fp0
        fadd.d  32(a4),fp0
        fmul.x  fp4,fp0
        fmove.l fp0,d1
        fmove.d 16(a4),fp0
        fadd.d  40(a4),fp0
        fmul.x  fp4,fp0
        fmove.l fp0,d2
.done:  movem.l (sp)+,d3-d7/a0-a4
        rts
.chosen:                                        ; is the face with side D2 (−1 none) chosen? → Z clear if so
        tst.l   d2
        bmi.s   .nobody
        lsr.l   #2,d2
        move.l  wk_s,a0
        tst.b   (a0,d2.l)
        rts
.nobody:
        cmp.w   d2,d2
        rts

; The way in from a side of the piece, from the point D0 to D1 → three doubles at A1, 1 long together
way_in: movem.l d0-d1/a0/a2,-(sp)
        move.l  wk_v,a0
        mulu.l  #6,d0
        lea     (a0,d0.l),a2
        mulu.l  #6,d1
        add.l   d1,a0
        fmove.w (a0)+,fp3
        fsub.w  (a2)+,fp3
        fmove.w (a0)+,fp4
        fsub.w  (a2)+,fp4
        fmove.w (a0),fp5
        fsub.w  (a2),fp5
        fmove.d pull_n+8,fp0                    ; pull_n × (FP3, FP4, FP5)
        fmul.x  fp5,fp0
        fmove.d pull_n+16,fp6
        fmul.x  fp4,fp6
        fsub.x  fp6,fp0
        fmove.d pull_n+16,fp1
        fmul.x  fp3,fp1
        fmove.d pull_n,fp6
        fmul.x  fp5,fp6
        fsub.x  fp6,fp1
        fmove.d pull_n,fp2
        fmul.x  fp4,fp2
        fmove.d pull_n+8,fp6
        fmul.x  fp3,fp6
        fsub.x  fp6,fp2
        fmove.x fp0,fp3
        fmul.x  fp3,fp3
        fmove.x fp1,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3
        fmove.l #0,fp4
        fcmp.x  fp4,fp3
        fbeq    .none
        fdiv.x  fp3,fp0
        fdiv.x  fp3,fp1
        fdiv.x  fp3,fp2
.none:  fmove.d fp0,(a1)
        fmove.d fp1,8(a1)
        fmove.d fp2,16(a1)
        movem.l (sp)+,d0-d1/a0/a2
        rts

; The lines (into D3, its colour) of the side from D0 to D1 and D2 above it: none along D0–D1 if what is beside it there
; (wall_by) goes on straight into it in the same colour; then that has none there either
wall_lines:
        movem.l d0-d2/d4/a0-a3,-(sp)
        or.w    #6<<8,d3
        move.l  wall_by,d4
        bmi     .done
        lsr.l   #2,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        cmp.b   7(a0),d3
        bne     .done
        move.l  wk_v,a3
        mulu.l  #6,d0
        lea     (a3,d0.l),a1
        mulu.l  #6,d1
        lea     (a3,d1.l),a2
        mulu.l  #6,d2
        add.l   d2,a3
        bsr     cross
        lea     wall_way,a1
        fmove.d fp0,(a1)
        fmove.d fp1,8(a1)
        fmove.d fp2,16(a1)
        bsr     wk_cross
        fmove.x fp0,fp5                         ; FP5 how long both are, squared
        fmul.x  fp5,fp5
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp5
        fmove.x fp2,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp5
        fmul.d  (a1),fp0
        fmul.d  8(a1),fp1
        fmul.d  16(a1),fp2
        fadd.x  fp1,fp0
        fadd.x  fp2,fp0                         ; FP0 one on the other
        fmove.l #0,fp1
        fcmp.x  fp1,fp0
        fble    .done
        moveq   #2,d4
.sum:   fmove.d (a1)+,fp2
        fmul.x  fp2,fp2
        fadd.x  fp2,fp1
        dbf     d4,.sum
        fmul.x  fp1,fp5
        fmul.x  fp0,fp0
        fmul.d  same_plane,fp5
        fcmp.x  fp5,fp0
        fblt    .done
        moveq   #3,d4                           ; (its side's line)
        and.l   wall_by,d4
        neg.w   d4
        addq.w  #2,d4
        bclr    d4,6(a0)
        and.w   #$02FF,d3
.done:  movem.l (sp)+,d0-d2/d4/a0-a3
        rts

; The face A0 of the room: how large it is and the way it looks → FP0, FP1, FP2 (twice its area long)
wk_cross:
        movem.l d0/a1-a4,-(sp)
        move.l  wk_v,a4
        moveq   #0,d0
        move.w  (a0),d0
        mulu.l  #6,d0
        lea     (a4,d0.l),a1
        moveq   #0,d0
        move.w  2(a0),d0
        mulu.l  #6,d0
        lea     (a4,d0.l),a2
        moveq   #0,d0
        move.w  4(a0),d0
        mulu.l  #6,d0
        lea     (a4,d0.l),a3
        bsr.s   cross
        movem.l (sp)+,d0/a1-a4
        rts
; (A2 − A1) × (A3 − A1), points of three words each → FP0, FP1, FP2 (FP3, FP4 are lost)
cross:  fmove.w 2(a2),fp0                       ; x = y1 z2 − z1 y2
        fsub.w  2(a1),fp0
        fmove.w 4(a3),fp3
        fsub.w  4(a1),fp3
        fmul.x  fp3,fp0
        fmove.w 4(a2),fp3
        fsub.w  4(a1),fp3
        fmove.w 2(a3),fp4
        fsub.w  2(a1),fp4
        fmul.x  fp4,fp3
        fsub.x  fp3,fp0
        fmove.w 4(a2),fp1                       ; y = z1 x2 − x1 z2
        fsub.w  4(a1),fp1
        fmove.w (a3),fp3
        fsub.w  (a1),fp3
        fmul.x  fp3,fp1
        fmove.w (a2),fp3
        fsub.w  (a1),fp3
        fmove.w 4(a3),fp4
        fsub.w  4(a1),fp4
        fmul.x  fp4,fp3
        fsub.x  fp3,fp1
        fmove.w (a2),fp2                        ; z = x1 y2 − y1 x2
        fsub.w  (a1),fp2
        fmove.w 2(a3),fp3
        fsub.w  2(a1),fp3
        fmul.x  fp3,fp2
        fmove.w 2(a2),fp3
        fsub.w  2(a1),fp3
        fmove.w (a3),fp4
        fsub.w  (a1),fp4
        fmul.x  fp4,fp3
        fsub.x  fp3,fp2
        rts

; M: faces get a point in the middle, which is what is chosen then; edges between corners chosen are halved
part_middle:
        tst.w   part
        beq.s   .how
        bsr     any_chosen
        beq.s   .how
        clr.l   part_done
        move.w  #1,part_must
        cmp.w   #PART_FACES,part
        beq.s   .faces
        move.l  #txt_no_line,msg                ; (if there is nothing to halve)
        lea     halve_object,a4
        bra.s   .do
.faces: move.w  #1,work_all
        lea     middle_object,a4
.do:    moveq   #PART_CORNERS,d6
        bsr     part_remake
        tst.l   part_done
        beq.s   .none
        clr.l   msg
.none:  jmp     redraw
.how:   move.l  #txt_first_parts,msg
        jmp     refused

middle_object:
        move.l  wk_p,a0                         ; (only the new ones are chosen then)
        move.l  wk_nv,d0
        bra.s   .nnext
.none:  clr.b   (a0)+
.nnext: subq.l  #1,d0
        bpl.s   .none
        move.l  wk_f,a0
        move.l  wk_nf,d0
        moveq   #0,d1
        move.l  wk_nv,d2
        bsr     adj_make
        beq.s   .made
        move.w  #1,wk_undone
        rts
.made:  move.l  MO_F(a3),d0                     ; (A3 the object in ms_objs, from part_remake)
        move.l  ms_norms,a3
        lea     (a3,d0.l*8),a3
        moveq   #0,d7
.each:  move.l  wk_s,a0
        tst.b   (a0,d7.l)
        beq.s   .next
        move.l  ad_seen,a0
        tst.b   (a0,d7.l)
        bne.s   .next
        move.l  d7,d0
        bsr     flat_list                       ; → ad_stack, D0
        move.l  d0,d6
        bsr.s   .face
.next:  addq.l  #1,d7
        cmp.l   ad_nf,d7
        blo.s   .each
        bra     adj_free
; The D6 faces in ad_stack: their middle, each counted for as large as it is
.face:  fmove.l #0,fp5
        fmove.x fp5,fp6
        fmove.x fp5,fp7
        fmove.d fp5,mid_all
        move.l  ad_stack,a5
        move.l  d6,d5
.sum:   move.l  (a5)+,d4
        move.l  ad_f,a0
        lea     (a0,d4.l*8),a0
        bsr     wk_cross
        fmul.x  fp0,fp0
        fmul.x  fp1,fp1
        fmul.x  fp2,fp2
        fadd.x  fp1,fp0
        fadd.x  fp2,fp0
        fsqrt.x fp0,fp0                         ; FP0 its size
        fmove.d mid_all,fp1
        fadd.x  fp0,fp1
        fmove.d fp1,mid_all
        moveq   #2,d3
.corner:
        moveq   #0,d0
        move.w  (a0)+,d0
        mulu.l  #6,d0
        move.l  wk_v,a1
        add.l   d0,a1
        fmove.w (a1)+,fp1
        fmul.x  fp0,fp1
        fadd.x  fp1,fp5
        fmove.w (a1)+,fp1
        fmul.x  fp0,fp1
        fadd.x  fp1,fp6
        fmove.w (a1)+,fp1
        fmul.x  fp0,fp1
        fadd.x  fp1,fp7
        dbf     d3,.corner
        subq.l  #1,d5
        bne.s   .sum
        fmove.d mid_all,fp0
        fmove.l #0,fp1
        fcmp.x  fp1,fp0
        fbeq    .no
        fmul.l  #3,fp0
        fdiv.x  fp0,fp5
        fdiv.x  fp0,fp6
        fdiv.x  fp0,fp7
        fmove.l fp5,d0
        fmove.l fp6,d1
        fmove.l fp7,d2
        bsr     wk_point                        ; → D0
        move.l  d0,d5                           ; D5 its number
        move.l  d0,d1
        mulu.l  #6,d1
        move.l  wk_v,a4
        add.l   d1,a4                           ; A4 where it is
        moveq   #0,d4                           ; first: is every new face to look the same way?
        bsr.s   .fan
        bne.s   .not
        moveq   #1,d4
        bsr.s   .fan
        move.l  ad_stack,a5                     ; and the old ones go
        move.l  d6,d0
.gone:  move.l  (a5)+,d1
        move.l  ad_f,a0
        move.b  #DEAD,6(a0,d1.l*8)
        subq.l  #1,d0
        bne.s   .gone
        move.l  wk_p,a0
        move.b  #1,(a0,d5.l)
        addq.l  #1,part_done
.no:    rts
.not:   subq.l  #1,wk_nv                        ; (not after all)
        move.l  #txt_not_round,msg
        rts
; A face from each side round them to the middle: D4 = 0 only looked at → Z set if all would look the right way
.fan:   move.l  ad_stack,a5
        move.l  d6,d0
.fface: move.l  d0,-(sp)
        move.l  (a5)+,d1
        move.l  ad_f,a0
        lea     (a0,d1.l*8),a0
        moveq   #2,d3
.side:  bsr     adj_side
        movem.l d0-d1,-(sp)
        exg     d0,d1
        bsr     adj_find
        bmi.s   .edge
        lsr.l   #2,d2                           ; one of these too? (Then it is no side of theirs)
        movem.l d6/a5,-(sp)
        move.l  ad_stack,a5
.among: cmp.l   (a5)+,d2
        beq.s   .is
        subq.l  #1,d6
        bne.s   .among
        moveq   #1,d2
.is:    movem.l (sp)+,d6/a5                     ; (the flags kept: equal, or not)
        bne.s   .edge
        movem.l (sp)+,d0-d1
        bra.s   .snext
.edge:  movem.l (sp)+,d0-d1
        tst.w   d4
        bne.s   .put
        movem.l d0-d1,-(sp)
        move.l  wk_v,a1
        mulu.l  #6,d0
        mulu.l  #6,d1
        lea     (a1,d1.l),a2
        lea     (a1,d0.l),a1
        exg     a3,a4
        bsr     cross                           ; (A3 the middle)
        exg     a3,a4
        fmul.w  (a3,d7.l*8),fp0
        fmul.w  2(a3,d7.l*8),fp1
        fmul.w  4(a3,d7.l*8),fp2
        fadd.x  fp1,fp0
        fadd.x  fp2,fp0
        movem.l (sp)+,d0-d1
        fmove.l #0,fp1
        fcmp.x  fp1,fp0
        fbgt    .snext
        move.l  (sp)+,d0
        move.w  #0,ccr
        rts
.put:   move.l  d3,-(sp)                        ; from, to, the middle: lines all round
        moveq   #0,d3
        move.b  7(a0),d3
        or.w    #7<<8,d3
        move.l  d5,d2
        bsr     wk_face
        move.l  (sp)+,d3
.snext: dbf     d3,.side
        move.l  (sp)+,d0
        subq.l  #1,d0
        bne     .fface
        cmp.w   d0,d0
        rts

; Each line between two corners chosen gets a corner in its middle, and the faces beside it one more side
halve_object:
        move.l  wk_f,a0
        move.l  wk_nf,d0
        moveq   #0,d1
        move.l  wk_nv,d2
        bsr     adj_make
        beq.s   .made
        move.w  #1,wk_undone
        rts
.made:  move.l  ad_nf,d0                        ; a side's middle, in ad_stack's and ad_next's place there is none: a map
        lsl.l   #4,d0                           ;   of its own
        move.l  d0,d1
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,half_of
        bne.s   .room
        move.w  #1,wk_undone
        bra     adj_free
.room:  move.l  d0,a5
        move.l  ad_nf,d0
        lsl.l   #2,d0
.clear: clr.l   (a5)+
        subq.l  #1,d0
        bne.s   .clear
        move.l  half_of,a5
        moveq   #0,d7
.face:  move.l  ad_f,a0
        lea     (a0,d7.l*8),a0
        moveq   #2,d3
.side:  bsr     adj_side
        move.l  wk_p,a1
        cmp.b   #1,(a1,d0.l)
        bne     .next
        cmp.b   #1,(a1,d1.l)
        bne     .next
        move.l  d7,d6                           ; D6 the side, D5 the same one the other way
        lsl.l   #2,d6
        addq.l  #2,d6
        sub.l   d3,d6
        tst.l   (a5,d6.l*4)
        bne     .next
        exg     d0,d1
        bsr     adj_find
        move.l  d2,d5
        btst    d3,6(a0)                        ; a line, for one of the two
        bne.s   .line
        tst.l   d5
        bmi     .next
        move.l  d5,d2
        lsr.l   #2,d2
        move.w  d5,d4
        and.w   #3,d4
        neg.w   d4
        addq.w  #2,d4
        move.l  ad_f,a1
        btst    d4,6(a1,d2.l*8)
        beq.s   .next
.line:  move.l  wk_v,a1
        mulu.l  #6,d0
        mulu.l  #6,d1
        lea     (a1,d1.l),a2
        lea     (a1,d0.l),a1
        movem.l d3,-(sp)
        bsr     .half
        move.l  d3,-(sp)
        bsr     .half
        move.l  d3,-(sp)
        bsr     .half
        move.l  d3,d2
        move.l  (sp)+,d1
        move.l  (sp)+,d0
        movem.l (sp)+,d3
        bsr     wk_point                        ; → D0
        move.l  wk_p,a1
        move.b  #2,(a1,d0.l)
        addq.l  #1,d0                           ; (0: none)
        move.l  d0,(a5,d6.l*4)
        tst.l   d5
        bmi.s   .next
        move.l  d0,(a5,d5.l*4)
.next:  dbf     d3,.side
        addq.l  #1,d7
        cmp.l   ad_nf,d7
        blo     .face
        ; the faces with one, two or three such sides in two, three or four
        moveq   #0,d7
.cut:   move.l  d7,d0
        lsl.l   #4,d0
        lea     (a5,d0.l),a2                    ; A2 its sides' middles
        moveq   #0,d6
        tst.l   (a2)
        beq.s   .c1
        addq.l  #1,d6
.c1:    tst.l   4(a2)
        beq.s   .c2
        addq.l  #1,d6
.c2:    tst.l   8(a2)
        beq.s   .c3
        addq.l  #1,d6
.c3:    tst.l   d6
        beq     .cnext
        move.l  ad_f,a0
        lea     (a0,d7.l*8),a0
        ; turned so that the first side has one and the last has none; with two, that the first has none
        moveq   #2,d5
.turn:  cmp.l   #3,d6
        beq.s   .so
        cmp.l   #1,d6
        bne.s   .two
        tst.l   (a2)
        bne.s   .so
        bra.s   .round
.two:   tst.l   (a2)
        beq.s   .so
.round: move.w  (a0),d0                         ; the next side first
        move.w  2(a0),(a0)
        move.w  4(a0),2(a0)
        move.w  d0,4(a0)
        move.b  6(a0),d0
        move.b  d0,d1
        lsl.b   #1,d0
        lsr.b   #2,d1
        and.b   #1,d1
        and.b   #6,d0
        or.b    d1,d0
        move.b  d0,6(a0)
        move.l  (a2),d0
        move.l  4(a2),(a2)
        move.l  8(a2),4(a2)
        move.l  d0,8(a2)
        dbf     d5,.turn
.so:    moveq   #0,d4                           ; D4 its lines, A3 its colour, A4 its points
        move.b  6(a0),d4
        moveq   #0,d5
        move.b  7(a0),d5
        move.b  #DEAD,6(a0)
        lea     tri_v,a4                        ; its points, then its middles
        moveq   #0,d0
        move.w  (a0),d0
        move.l  d0,(a4)
        move.w  2(a0),d0
        move.l  d0,4(a4)
        move.w  4(a0),d0
        move.l  d0,8(a4)
        move.l  (a2),d0
        subq.l  #1,d0
        move.l  d0,12(a4)
        move.l  4(a2),d0
        subq.l  #1,d0
        move.l  d0,16(a4)
        move.l  8(a2),d0
        subq.l  #1,d0
        move.l  d0,20(a4)
        lea     cut_one,a1
        cmp.l   #1,d6
        beq.s   .pieces
        lea     cut_two,a1
        cmp.l   #2,d6
        beq.s   .pieces
        lea     cut_three,a1
.pieces:                                        ; which three of the six, and whose line each side of them is (−1 none)
        moveq   #0,d0
        move.b  (a1)+,d0
        bmi.s   .cnext
        move.l  (a4,d0.w*4),-(sp)
        move.b  (a1)+,d0
        move.l  (a4,d0.w*4),-(sp)
        move.b  (a1)+,d0
        move.l  (a4,d0.w*4),-(sp)
        moveq   #0,d3
        moveq   #2,d1
.lines: add.w   d3,d3
        move.b  (a1)+,d0
        bmi.s   .inner
        btst    d0,d4
        beq.s   .inner
        addq.w  #1,d3
.inner: dbf     d1,.lines
        lsl.w   #8,d3
        or.w    d5,d3
        move.l  (sp)+,d2
        move.l  (sp)+,d1
        move.l  (sp)+,d0
        bsr     wk_face
        bra.s   .pieces
.cnext: addq.l  #1,d7
        cmp.l   ad_nf,d7
        blo     .cut
        move.l  wk_p,a1                         ; the new corners are the ones chosen now
        move.l  wk_nv,d0
.mark:  cmp.b   #2,(a1)
        seq     d1
        and.b   #1,d1
        beq.s   .old
        addq.l  #1,part_done
.old:   move.b  d1,(a1)+
        subq.l  #1,d0
        bne.s   .mark
        move.l  half_of,a0
        rom     ROM_MEMFREE
        bra     adj_free
.half:  move.w  (a1)+,d3
        ext.l   d3
        move.w  (a2)+,d2
        ext.l   d2
        add.l   d2,d3
        asr.l   #1,d3
        rts

; Put Together, with corners: those chosen in an object become one, in their middle
part_together:
        cmp.w   #PART_CORNERS,part
        bne.s   .how
        bsr     any_chosen
        cmp.l   #2,d0
        blo.s   .how
        move.l  #txt_first_corners,msg
        clr.l   part_done
        move.w  #1,part_must
        lea     .object(pc),a4
        moveq   #PART_CORNERS,d6
        bsr     part_remake
        tst.l   part_done
        beq.s   .none
        clr.l   msg
.none:  jmp     redraw
.how:   move.l  #txt_first_corners,msg
        jmp     refused
.object:
        move.l  wk_p,a0
        move.l  wk_v,a1
        move.l  wk_nv,d0
        moveq   #0,d1                           ; D1 how many, D2, D3, D4 where they are together
        moveq   #0,d2
        moveq   #0,d3
        moveq   #0,d4
        moveq   #-1,d6                          ; D6 the first
        moveq   #0,d7
.each:  tst.b   (a0,d7.l)
        beq.s   .not
        tst.l   d6
        bpl.s   .more
        move.l  d7,d6
.more:  addq.l  #1,d1
        move.w  (a1),d5
        ext.l   d5
        add.l   d5,d2
        move.w  2(a1),d5
        ext.l   d5
        add.l   d5,d3
        move.w  4(a1),d5
        ext.l   d5
        add.l   d5,d4
.not:   addq.l  #6,a1
        addq.l  #1,d7
        cmp.l   d0,d7
        blo.s   .each
        cmp.l   #2,d1
        blo     .done
        addq.l  #1,part_done
        divs.l  d1,d2
        divs.l  d1,d3
        divs.l  d1,d4
        move.l  d6,d5
        mulu.l  #6,d5
        move.l  wk_v,a1
        add.l   d5,a1
        move.w  d2,(a1)+
        move.w  d3,(a1)+
        move.w  d4,(a1)
        move.l  wk_f,a1
        move.l  wk_nf,d5
        moveq   #0,d0
.face:  moveq   #2,d3
.corner:
        move.w  (a1),d0
        tst.b   (a0,d0.l)
        beq.s   .other
        move.w  d6,(a1)
.other: addq.l  #2,a1
        dbf     d3,.corner
        addq.l  #2,a1
        subq.l  #1,d5
        bne.s   .face
        move.l  wk_nv,d0                        ; and it is chosen
        move.l  a0,a1
.clear: clr.b   (a1)+
        subq.l  #1,d0
        bne.s   .clear
        move.b  #1,(a0,d6.l)
        move.l  wk_f,a0                         ; a face that is only a line now: if a line was drawn along it, the
        move.l  wk_nf,d7                        ;   faces beside it have it
.thin:  move.w  (a0),d0
        move.w  2(a0),d1
        move.w  4(a0),d2
        move.b  6(a0),d3
        cmp.w   d0,d1
        bne.s   .second
        cmp.w   d1,d2
        beq.s   .tnext                          ; (a point)
        and.b   #3,d3
        bra.s   .line
.second:
        cmp.w   d1,d2
        bne.s   .third
        and.b   #5,d3
        bra.s   .line
.third: cmp.w   d0,d2
        bne.s   .tnext
        and.b   #6,d3
        move.w  d1,d2
.line:  tst.b   d3                              ; from D0 to D2
        beq.s   .tnext
        move.l  wk_f,a1
        move.l  wk_nf,d5
.beside:
        moveq   #0,d4                           ; which of its corners those are, the first in bit 2
        moveq   #2,d3
.which: add.w   d4,d4
        move.w  (a1)+,d1
        cmp.w   d0,d1
        beq.s   .one
        cmp.w   d2,d1
        bne.s   .neither
.one:   addq.w  #1,d4
.neither:
        dbf     d3,.which
        cmp.w   #6,d4                           ; the first and the second: its first side …
        bne.s   .b3
        or.b    #4,(a1)
.b3:    cmp.w   #3,d4
        bne.s   .b5
        or.b    #2,(a1)
.b5:    cmp.w   #5,d4
        bne.s   .b7
        or.b    #1,(a1)
.b7:    addq.l  #2,a1
        subq.l  #1,d5
        bne.s   .beside
.tnext: addq.l  #8,a0
        subq.l  #1,d7
        bne.s   .thin
.done:  rts

        data
        even
pull_by:        dc.l    500                     ; Pull Out, as last
same_plane:     dc.d    0.9998
sharpest:       dc.d    0.12
hair_off:       dc.d    0.01
side_after:     dc.b    2,4,0,0                 ; where a face has the point after its side's first, and before it
side_last:      dc.b    4,0,2,0
; The points 0–2, the middles 3–5 of the sides after each; and the lines of the piece's sides
cut_one:        dc.b    0,3,2,2,-1,0,3,1,2,2,1,-1,-1
cut_two:        dc.b    4,2,5,1,0,-1,0,1,4,2,1,-1,0,4,5,-1,-1,0,-1
cut_three:      dc.b    0,3,5,2,-1,0,3,1,4,2,1,-1,5,4,2,-1,1,0,3,4,5,-1,-1,-1,-1
        even
menu_part:      dc.l    txt_m_part
menu_parts:     dc.w    M_PART
                dc.l    txt_m_objects
                dc.w    M_PART+1
                dc.l    txt_m_faces
                dc.w    M_PART+2
                dc.l    txt_m_corners
                dc.w    -1
txt_m_part:     dc.b    "Take Hold of",0
txt_m_objects:  dc.b    "Objects",9,"O",0
txt_m_faces:    dc.b    "Faces",9,"F",0
txt_m_corners:  dc.b    "Corners",9,"C",0
txt_m_pull:     dc.b    "Pull Faces Out...",9,"E",0
txt_m_middle:   dc.b    "Corner in the Middle",9,"M",0
txt_a_pull:     dc.b    "How far out: ",0
txt_h_pull:     dc.b    "-2 pushes in   1,0.5 also half a step in at its edge   0,2",0
txt_crossing:   dc.b    "There is no room for so much there",0
txt_h_faces:    dc.b    "Faces: press one, Shift for more. O: objects, C: corners",0
txt_h_corners:  dc.b    "Corners: press one, Shift for more. O: objects, F: faces",0
txt_faces_are:  dc.b    "Faces: ",0
txt_corners:    dc.b    " corners: ",0
txt_corner_at:  dc.b    "Corner at ",0
txt_first_faces:
                dc.b    "First F, and press the faces it is for",0
txt_first_parts:
                dc.b    "First F or C, and press the faces or corners it is for",0
txt_first_corners:
                dc.b    "Two corners or more are put together",0
txt_not_corners:
                dc.b    "Corners go when they are put together (Cmd+G); faces can be deleted",0
txt_not_round:  dc.b    "Its middle does not see all of its sides",0
txt_no_line:    dc.b    "No line goes between the corners chosen",0
part_names:     dc.b    "Objects",0,"Faces",0,"Corners",0,0
part_keys:      dc.b    "o",M_PART,"O",M_PART,"f",M_PART+1,"F",M_PART+1,"c",M_PART+2,"C",M_PART+2
                dc.b    "e",M_PULL,"E",M_PULL,"m",M_MIDDLE,"M",M_MIDDLE,0,0
        even

        bss
        even
part:           ds.w    1                       ; 0 whole objects, PART_…
work_all:       ds.w    1                       ; corners: every object's
part_hit:       ds.l    1                       ; pressed
part_done:      ds.l    1
box_seen:       ds.w    1                       ; part_in_box's
box_any:        ds.w    1
part_must:      ds.w    1
sel_mem:        ds.l    1
sel_f:          ds.l    1
sel_v:          ds.l    1
sel_nf:         ds.l    1
sel_nv:         ds.l    1
ad_mem:         ds.l    1                       ; adj_make's
ad_f:           ds.l    1
ad_nf:          ds.l    1
ad_base:        ds.l    1
ad_head:        ds.l    1
ad_next:        ds.l    1
ad_stack:       ds.l    1
ad_seen:        ds.l    1
wk_mem:         ds.l    1                       ; part_remake's
wk_map:         ds.l    1
wk_v:           ds.l    1
wk_f:           ds.l    1
wk_p:           ds.l    1
wk_s:           ds.l    1
wk_nv:          ds.l    1
wk_nf:          ds.l    1
wk_most:        ds.l    1
wk_undone:      ds.w    1
ns_part:        ds.w    1
ns_mem:         ds.l    1
ns_at:          ds.l    1
pull_way:       ds.l    3
pull_in:        ds.l    1                       ; … and as much smaller all round
pull_id:        ds.w    1
pull_left:      ds.l    2                       ; how large all of it is then
ring_mem:       ds.l    1
pull_n:         ds.l    6                       ; the way a piece looks
in_ways:        ds.l    12
wall_by:        ds.l    1
wall_way:       ds.l    6
mid_all:        ds.l    2
half_of:        ds.l    1
tri_v:          ds.l    6
        even

        text
