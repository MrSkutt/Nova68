; solid_make.i — new objects for Solid: a profile spun round a line, an outline with depth (letters too), and the
; ready ones, which are made of those two.
;
; An object is made in a room of its own (gn_…: points and faces as a .n68m has them) across (u), up (v) and away
; (w), and put among the others by add_made, whose axes ax_u, ax_v and ax_w say which are which. Its faces are
; turned about if it came out inside out.

GN_POINTS       equ     24000                   ; points and faces there is room for …
GN_FACES        equ     48000
PT_MAX          equ     6000                    ; … the outlines' points …
ND_MAX          equ     1600                    ; … of one letter's, with the ways to its holes …
CT_MAX          equ     400                     ; … and how many outlines
MK_MAX          equ     100                     ; points pressed
MK_SPIN         equ     1                       ; making
MK_DEPTH        equ     2
MK_CURVE        equ     5                       ; a round one's curve is of so many lines
MK_NEAR         equ     6
FONTS_MAX       equ     16
FONT_MAX        equ     131072

; ── The room it is made in ───────────────────────────────────────────────────

; Nothing made yet → Z set if there is memory for it
gn_begin:
        movem.l d0-d2/a0,-(sp)
        clr.l   gn_nv
        clr.l   gn_nf
        clr.l   pt_n
        clr.l   ct_n
        clr.w   gn_full
        move.l  gn_v,d0
        bne.s   .have
        move.l  #(GN_POINTS*6)+(GN_FACES*8)+(PT_MAX*12)+(CT_MAX*20),d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,gn_v
        beq.s   .none
        add.l   #GN_POINTS*6,d0
        move.l  d0,gn_f
        add.l   #GN_FACES*8,d0
        move.l  d0,pt_x                         ; its points' x.l, y.l; the next one's number.l
        add.l   #PT_MAX*8,d0
        move.l  d0,pt_next
        add.l   #PT_MAX*4,d0
        move.l  d0,ct_at                        ; an outline: its first point.l, how many.l, its area.d, whose
.have:  movem.l (sp)+,d0-d2/a0                  ;   hole it is.l (−1 none's)
        cmp.w   d0,d0
        rts
.none:  moveq   #MSE_MEMORY,d0
        bsr     say_error
        movem.l (sp)+,d0-d2/a0
        move.w  #0,ccr
        rts

; A point: FP0 across, FP1 up, FP2 away
gn_point:
        movem.l d0/a0,-(sp)
        move.l  gn_nv,d0
        cmp.l   #GN_POINTS,d0
        bhs.s   .full
        mulu.l  #6,d0
        move.l  gn_v,a0
        add.l   d0,a0
        move.l  ax_u,d0
        fmove.w fp0,(a0,d0.l*2)
        move.l  ax_v,d0
        fmove.w fp1,(a0,d0.l*2)
        move.l  ax_w,d0
        fmove.w fp2,(a0,d0.l*2)
        addq.l  #1,gn_nv
        movem.l (sp)+,d0/a0
        rts
.full:  move.w  #1,gn_full
        movem.l (sp)+,d0/a0
        rts

; A face of the points D0, D1, D2; D3 its lines (4 the first side, 2, 1)
gn_face:
        movem.l d4/a0,-(sp)
        move.l  gn_nf,d4
        cmp.l   #GN_FACES,d4
        bhs.s   .full
        move.l  gn_f,a0
        lea     (a0,d4.l*8),a0
        move.w  d0,(a0)+
        move.w  d1,(a0)+
        move.w  d2,(a0)+
        move.b  d3,(a0)+
        clr.b   (a0)
        addq.l  #1,gn_nf
        movem.l (sp)+,d4/a0
        rts
.full:  move.w  #1,gn_full
        movem.l (sp)+,d4/a0
        rts

; Made: with the name A0 it is an object after the others, in the colour there is, and it alone is chosen.
; D0 = 0: only shown as it would be → Z set if it was
add_made:
        movem.l d0-d7/a0-a5,-(sp)
        tst.w   gn_full
        bne     .large
        tst.l   gn_nf
        beq     .large
        bsr     gn_outside                      ; (the right way out)
        move.l  d0,d6
        move.l  a0,a5
        move.l  gn_nv,d1
        mulu.l  #6,d1
        move.l  gn_nf,d0
        lsl.l   #3,d0
        add.l   d0,d1
        add.l   #OB_HEAD+8,d1
        move.l  cur_rgb,d2
        bsr     im_begin
        bne     .out
        bra.s   .next
.each:  bsr     im_copy
        clr.l   OB_CHOSEN(a3)
.next:  dbf     d7,.each
        move.l  a5,a0
        bsr     put_name
        move.w  gn_nv+2,(a1)+
        move.w  gn_nf+2,(a1)+
        moveq   #0,d0
        tst.l   d6
        beq.s   .marked
        moveq   #1,d0
.marked:
        move.l  d0,(a1)+
        move.l  gn_v,a0
        move.l  gn_nv,d0
        bra.s   .pnext
.point: move.l  (a0)+,(a1)+
        move.w  (a0)+,(a1)+
.pnext: subq.l  #1,d0
        bpl.s   .point
        move.l  gn_f,a0
        move.l  gn_nf,d0
        bra.s   .fnext
.face:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.b  d3,-1(a1)
.fnext: subq.l  #1,d0
        bpl.s   .face
        addq.l  #1,im_objs
        tst.l   d6
        beq.s   .show
        bsr     im_end
        bra.s   .out
.show:  bsr     im_preview
        cmp.w   d0,d0
.out:   movem.l (sp)+,d0-d7/a0-a5
        rts
.large: move.l  #txt_toomuch,msg
        bsr     beep
        movem.l (sp)+,d0-d7/a0-a5
        move.w  #0,ccr
        rts

; Is it inside out? How much it holds, told from its faces, is then less than nothing: they are turned about
gn_outside:
        movem.l d0-d2/d7/a0-a5,-(sp)
        move.l  gn_f,a4
        move.l  gn_v,a3
        move.l  gn_nf,d7
        fmove.l #0,fp7
.face:  moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a2
        addq.l  #2,a4
        fmove.w 2(a1),fp0                       ; a · (b × c)
        fmul.w  4(a2),fp0
        fmove.w 4(a1),fp1
        fmul.w  2(a2),fp1
        fsub.x  fp1,fp0
        fmul.w  (a0),fp0
        fadd.x  fp0,fp7
        fmove.w 4(a1),fp0
        fmul.w  (a2),fp0
        fmove.w (a1),fp1
        fmul.w  4(a2),fp1
        fsub.x  fp1,fp0
        fmul.w  2(a0),fp0
        fadd.x  fp0,fp7
        fmove.w (a1),fp0
        fmul.w  2(a2),fp0
        fmove.w 2(a1),fp1
        fmul.w  (a2),fp1
        fsub.x  fp1,fp0
        fmul.w  4(a0),fp0
        fadd.x  fp0,fp7
        subq.l  #1,d7
        bne     .face
        fmove.l #0,fp0
        fcmp.x  fp0,fp7
        fbge    .right
        move.l  gn_f,a0
        move.l  gn_nf,d0
        bsr     flip_faces
.right: movem.l (sp)+,d0-d2/d7/a0-a5
        rts

; ── Outlines ─────────────────────────────────────────────────────────────────

; An outline begins
ct_begin:
        movem.l d0/a0,-(sp)
        move.l  ct_n,d0
        cmp.l   #CT_MAX,d0
        bhs.s   .full
        mulu.l  #20,d0
        move.l  ct_at,a0
        add.l   d0,a0
        move.l  pt_n,(a0)
        clr.l   4(a0)
        movem.l (sp)+,d0/a0
        rts
.full:  move.w  #1,gn_full
        movem.l (sp)+,d0/a0
        rts

; Its next point: D0 across, D1 up (the same as the one before: not again)
ct_point:
        movem.l d2/a0,-(sp)
        tst.w   gn_full
        bne.s   .done
        move.l  pt_n,d2
        cmp.l   #PT_MAX,d2
        bhs.s   .full
        move.l  pt_x,a0
        lea     (a0,d2.l*8),a0
        move.l  ct_n,d2
        mulu.l  #20,d2
        add.l   ct_at,d2
        exg     d2,a1
        tst.l   4(a1)
        beq.s   .first
        cmp.l   -8(a0),d0
        bne.s   .first
        cmp.l   -4(a0),d1
        beq.s   .same
.first: move.l  d0,(a0)
        move.l  d1,4(a0)
        addq.l  #1,pt_n
        addq.l  #1,4(a1)
.same:  exg     d2,a1
.done:  movem.l (sp)+,d2/a0
        rts
.full:  move.w  #1,gn_full
        bra.s   .done

; It ends: its last point is not its first once more; fewer than three are no outline
ct_end: movem.l d0-d3/a0-a2,-(sp)
        tst.w   gn_full
        bne     .done
        move.l  ct_n,d0
        mulu.l  #20,d0
        move.l  ct_at,a2
        add.l   d0,a2
        move.l  (a2),d1
        move.l  pt_x,a0
        lea     (a0,d1.l*8),a0
.last:  move.l  4(a2),d2
        cmp.l   #3,d2
        blo     .none
        move.l  d2,d3
        subq.l  #1,d3
        move.l  (a0,d3.l*8),d0
        cmp.l   (a0),d0
        bne.s   .open
        move.l  4(a0,d3.l*8),d0
        cmp.l   4(a0),d0
        bne.s   .open
        subq.l  #1,4(a2)
        subq.l  #1,pt_n
        bra.s   .last
.open:  bsr     ct_straight
        cmp.l   #3,4(a2)
        blo.s   .none
        bsr     ct_area
        fmove.d fp0,8(a2)
        move.l  #-1,16(a2)
        addq.l  #1,ct_n
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts
.none:  move.l  (a2),pt_n
        bra.s   .done

; The points of the outline A2 (the last there is) that are in line with those beside them: away, as they would
; only make more faces (FP0–FP2 are lost)
ct_straight:
        movem.l d0-d2/a0-a5,-(sp)
        move.l  (a2),d0
        move.l  pt_x,a0
        lea     (a0,d0.l*8),a0                  ; A0 the one looked at, A3 where the next that stays goes
        move.l  a0,a3
        move.l  4(a2),d2
        lea     (a0,d2.l*8),a4
        move.l  a4,d1                           ; D1 the end
        lea     -8(a4),a1                       ; A1 the one before
.each:  lea     8(a0),a5                        ; A5 the one after: the last one's, the first
        cmp.l   a5,d1
        bne.s   .after
        move.l  (a2),d0
        move.l  pt_x,a5
        lea     (a5,d0.l*8),a5
.after: move.l  a0,a4
        bsr     turns
        fmove.l #0,fp1
        fcmp.x  fp1,fp0
        fbne    .stays
        subq.l  #1,4(a2)
        subq.l  #1,pt_n
        bra.s   .next
.stays: move.l  (a0),(a3)
        move.l  4(a0),4(a3)
        move.l  a3,a1
        addq.l  #8,a3
.next:  addq.l  #8,a0
        cmp.l   a0,d1
        bne.s   .each
        movem.l (sp)+,d0-d2/a0-a5
        rts

; Twice the area of the outline A2 → FP0, more than 0 if it goes against the clock
ct_area:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  (a2),d0
        move.l  pt_x,a0
        lea     (a0,d0.l*8),a0
        move.l  4(a2),d2
        move.l  d2,d0
        subq.l  #1,d0
        lea     (a0,d0.l*8),a1                  ; A1 the one before A0
        fmove.l #0,fp0
.each:  fmove.l (a1),fp1
        fmul.l  4(a0),fp1
        fadd.x  fp1,fp0
        fmove.l (a0),fp1
        fmul.l  4(a1),fp1
        fsub.x  fp1,fp0
        move.l  a0,a1
        addq.l  #8,a0
        subq.l  #1,d2
        bne.s   .each
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The outlines from number D0 on belong together (a letter): the largest goes against the clock, and those that
; go the other way are holes, each in the smallest one round it
ct_together:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d6                           ; D6 the first, D7 one past the last
        move.l  ct_n,d7
        cmp.l   d6,d7
        ble     .done
        fmove.l #0,fp7                          ; the largest
        bsr     .first
        move.l  d6,d5
.large: fmove.d 8(a2),fp0
        fabs.x  fp0,fp1
        fabs.x  fp7,fp2
        fcmp.x  fp2,fp1
        fble    .not
        fmove.x fp0,fp7
.not:   lea     20(a2),a2
        addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .large
        fmove.l #0,fp6
        fcmp.x  fp6,fp7
        fbge    .ways
        bsr     .first                          ; … goes with it: all of them the other way
        move.l  d6,d5
.back:  move.l  (a2),d0
        move.l  pt_x,a0
        lea     (a0,d0.l*8),a0
        move.l  4(a2),d1
        lea     -8(a0,d1.l*8),a1
        lsr.l   #1,d1
.swap:  move.l  (a0),d2
        move.l  4(a0),d3
        move.l  (a1),(a0)+
        move.l  4(a1),(a0)+
        move.l  d2,(a1)
        move.l  d3,4(a1)
        subq.l  #8,a1
        subq.l  #1,d1
        bne.s   .swap
        fmove.d 8(a2),fp0
        fneg.x  fp0,fp0
        fmove.d fp0,8(a2)
        lea     20(a2),a2
        addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .back
.ways:  ; each point's next
        bsr     .first
        move.l  d6,d5
.links: move.l  (a2),d0
        move.l  pt_next,a0
        lea     (a0,d0.l*4),a0
        move.l  4(a2),d1
        subq.l  #1,d1
        move.l  d0,d2
.link:  addq.l  #1,d2
        move.l  d2,(a0)+
        subq.l  #1,d1
        bne.s   .link
        move.l  d0,(a0)
        lea     20(a2),a2
        addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .links
        ; the holes' own
        bsr     .first
        move.l  d6,d5
.hole:  fmove.l #0,fp6
        fmove.d 8(a2),fp0
        fcmp.x  fp6,fp0
        fbge    .on
        move.l  (a2),d0
        move.l  pt_x,a0
        move.l  4(a0,d0.l*8),d1
        move.l  (a0,d0.l*8),d0                  ; D0, D1 its first point
        move.l  a2,a4
        move.l  d0,-(sp)
        bsr     .first
        move.l  (sp)+,d0
        move.l  d6,d4
        fmove.l #0,fp5                          ; (the smallest yet)
.around:
        fmove.d 8(a2),fp0
        fcmp.x  fp6,fp0
        fble    .no
        fcmp.x  fp6,fp5
        fbeq    .try
        fcmp.x  fp5,fp0
        fbge    .no
.try:   bsr     ct_inside
        beq.s   .no
        fmove.d 8(a2),fp5
        move.l  d4,16(a4)
.no:    lea     20(a2),a2
        addq.l  #1,d4
        cmp.l   d7,d4
        blo.s   .around
        move.l  a4,a2
.on:    lea     20(a2),a2
        addq.l  #1,d5
        cmp.l   d7,d5
        blo     .hole
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
.first: move.l  d6,d0
        mulu.l  #20,d0
        move.l  ct_at,a2
        add.l   d0,a2
        rts

; Is the point D0, D1 inside the outline A2? → Z clear if it is
ct_inside:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  (a2),d3
        move.l  pt_x,a0
        lea     (a0,d3.l*8),a0
        move.l  4(a2),d3
        lea     -8(a0,d3.l*8),a1
        moveq   #0,d4
.each:  move.l  4(a0),d2                        ; a side over its height …
        cmp.l   d1,d2
        sgt     d2
        ext.w   d2
        move.w  d2,-(sp)
        move.l  4(a1),d2
        cmp.l   d1,d2
        sgt     d2
        ext.w   d2
        cmp.w   (sp)+,d2
        beq.s   .next
        fmove.l (a1),fp0                        ; … and to the right of it
        fsub.l  (a0),fp0
        move.l  d1,d2
        sub.l   4(a0),d2
        fmul.l  d2,fp0
        move.l  4(a1),d2
        sub.l   4(a0),d2
        fdiv.l  d2,fp0
        fadd.l  (a0),fp0
        fmove.l d0,fp1
        fcmp.x  fp1,fp0
        fble    .next
        eor.w   #1,d4
.next:  move.l  a0,a1
        addq.l  #8,a0
        subq.l  #1,d3
        bne.s   .each
        tst.w   d4
        movem.l (sp)+,d0-d4/a0-a1               ; (the flags kept)
        rts

; ── An outline with depth ────────────────────────────────────────────────────

; Every outline there is given the depth D0: its points in front, the same behind, its sides, and both ends cut in
; faces
gn_deep:
        movem.l d0-d7/a0-a4,-(sp)
        tst.w   gn_full
        bne     .done
        fmove.l d0,fp3
        fmul.d  half,fp3
        move.l  pt_n,d5                         ; D5 their points
        beq     .done
        moveq   #1,d6
        fneg.x  fp3,fp2
.side:  move.l  pt_x,a0
        move.l  d5,d4
.point: fmove.l (a0)+,fp0
        fmove.l (a0)+,fp1
        bsr     gn_point
        subq.l  #1,d4
        bne.s   .point
        fmove.x fp3,fp2
        dbf     d6,.side
        move.l  pt_next,a0                      ; the sides
        moveq   #0,d4
.edge:  move.l  d4,d0                           ; front i, behind i, behind j; front i, behind j, front j
        move.l  d4,d1
        add.l   d5,d1
        move.l  (a0)+,d2
        add.l   d5,d2
        moveq   #6,d3
        bsr     gn_face
        move.l  d2,d1
        sub.l   d5,d2
        moveq   #3,d3
        bsr     gn_face
        addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .edge
        moveq   #0,d4                           ; the ends: each outline that is no hole, with its own
        move.l  ct_at,a2
.end:   fmove.l #0,fp0
        fmove.d 8(a2),fp1
        fcmp.x  fp0,fp1
        fble    .hole
        bsr     cut_up
.hole:  lea     20(a2),a2
        addq.l  #1,d4
        cmp.l   ct_n,d4
        blo.s   .end
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Outline A2 (number D4), its holes joined to it by a way in and out, cut in three-cornered faces, for the front
; and (turned about) for behind. nd_…: the corners left, each its point and the ones before and after it
cut_up: movem.l d0-d7/a0-a6,-(sp)
        clr.l   nd_n
        move.l  (a2),d0
        move.l  4(a2),d1
        bsr     nd_ring                         ; → D2 its first corner
        bmi     .out
        move.l  d2,d7                           ; D7 a corner of what is left
        move.l  ct_at,a3
        moveq   #0,d5
.holes: cmp.l   16(a3),d4
        bne.s   .none
        fmove.l #0,fp0
        fmove.d 8(a3),fp1
        fcmp.x  fp0,fp1
        fbge    .none
        move.l  (a3),d0
        move.l  4(a3),d1
        bsr     nd_ring
        bmi     .out
        bsr     nd_join                         ; the hole at D2 made part of the one at D7
.none:  lea     20(a3),a3
        addq.l  #1,d5
        cmp.l   ct_n,d5
        blo.s   .holes
        ; ears, one after another
        move.l  d7,d0                           ; D5 how many corners there are
        moveq   #0,d5
        lea     nd,a0
.count: addq.l  #1,d5
        move.w  4(a0,d0.l*8),d0
        cmp.l   d7,d0
        bne.s   .count
        move.l  d5,d6                           ; D6 so many tried before one is taken anyway
.ear:   cmp.l   #3,d5
        blo     .out
        bsr     nd_ear                          ; is D7 one? → D0 1 yes, 0 no, −1 nothing at all there (in line:
        tst.l   d0                              ;   it goes with a face beside it, later)
        bgt.s   .cut
        subq.l  #1,d6
        bpl.s   .round
        tst.l   d0                              ; (an outline that crosses itself: as good as it gets)
        bmi.s   .drop
        bra.s   .cut
.round:
        moveq   #0,d0
        move.w  4(a0,d7.l*8),d0
        move.l  d0,d7
        bra.s   .ear
.cut:   bsr     nd_faces
.drop:  moveq   #0,d0                           ; the corner gone
        move.w  2(a0,d7.l*8),d0
        moveq   #0,d1
        move.w  4(a0,d7.l*8),d1
        move.w  d1,4(a0,d0.l*8)
        move.w  d0,2(a0,d1.l*8)
        move.l  d1,d7
        cmp.l   #3,d5
        beq.s   .out
        moveq   #0,d0                           ; (go on a little further round: rounder pieces)
        move.w  4(a0,d7.l*8),d0
        move.l  d0,d7
        subq.l  #1,d5
        move.l  d5,d6
        bra.s   .ear
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts

; D1 corners for the points from D0 on, one after another in a ring → D2 the first; N set: no room
nd_ring:
        movem.l d0-d1/d3-d5/a0,-(sp)
        move.l  nd_n,d2
        move.l  d2,d3
        add.l   d1,d3
        cmp.l   #ND_MAX-2,d3
        bhs.s   .full
        move.l  d3,nd_n
        subq.l  #1,d3                           ; D3 the last
        lea     nd,a0
        lea     (a0,d2.l*8),a0
        move.l  d2,d4
.each:  move.w  d0,(a0)+
        move.l  d4,d5
        subq.l  #1,d5
        cmp.l   d2,d4
        bne.s   .before
        move.l  d3,d5
.before:
        move.w  d5,(a0)+
        move.l  d4,d5
        addq.l  #1,d5
        cmp.l   d3,d4
        bne.s   .after
        move.l  d2,d5
.after: move.w  d5,(a0)+
        clr.w   (a0)+
        addq.l  #1,d0
        addq.l  #1,d4
        subq.l  #1,d1
        bne.s   .each
        movem.l (sp)+,d0-d1/d3-d5/a0
        tst.l   d2
        rts
.full:  move.w  #1,gn_full
        movem.l (sp)+,d0-d1/d3-d5/a0
        moveq   #-1,d2
        rts

; Corner D0's point → A1
nd_point:
        move.l  d0,-(sp)
        lea     nd,a1
        move.w  (a1,d0.l*8),d0
        and.l   #$FFFF,d0
        move.l  pt_x,a1
        lea     (a1,d0.l*8),a1
        move.l  (sp)+,d0
        rts

; Which way it turns from the point A1 by A4 to A5 → FP0: more than 0 to the left
turns:  fmove.l (a4),fp0
        fsub.l  (a1),fp0
        fmove.l 4(a5),fp1
        fsub.l  4(a1),fp1
        fmul.x  fp1,fp0
        fmove.l 4(a4),fp1
        fsub.l  4(a1),fp1
        fmove.l (a5),fp2
        fsub.l  (a1),fp2
        fmul.x  fp2,fp1
        fsub.x  fp1,fp0
        rts

; Is corner D7 an ear: does it turn left, with no other corner in the face its neighbours make with it?
; → D0 1, 0, −1 (it does not turn at all)
nd_ear: movem.l d1-d3/a0-a6,-(sp)
        lea     nd,a0
        moveq   #0,d2
        move.w  2(a0,d7.l*8),d2                 ; D2 the one before, D3 the one after
        moveq   #0,d3
        move.w  4(a0,d7.l*8),d3
        move.l  d2,d0
        bsr     nd_point
        move.l  a1,a2                           ; A2, A3, A6 the face
        move.l  d7,d0
        bsr     nd_point
        move.l  a1,a3
        move.l  d3,d0
        bsr     nd_point
        move.l  a1,a6
        move.l  a2,a1
        move.l  a3,a4
        move.l  a6,a5
        bsr     turns
        fmove.l #0,fp6
        fcmp.x  fp6,fp0
        fbeq    .line
        fblt    .no
        move.l  d3,d1                           ; every other corner
.other: moveq   #0,d0
        move.w  4(a0,d1.l*8),d0
        move.l  d0,d1
        cmp.l   d2,d1
        beq.s   .yes
        bsr     nd_point
        move.l  a1,a5
        move.l  (a5),d0                         ; (in the same place as one of the three: a way to a hole)
        cmp.l   (a2),d0
        bne.s   .n1
        move.l  4(a5),d0
        cmp.l   4(a2),d0
        beq.s   .other
.n1:    move.l  (a5),d0
        cmp.l   (a3),d0
        bne.s   .n2
        move.l  4(a5),d0
        cmp.l   4(a3),d0
        beq.s   .other
.n2:    move.l  (a5),d0
        cmp.l   (a6),d0
        bne.s   .n3
        move.l  4(a5),d0
        cmp.l   4(a6),d0
        beq.s   .other
.n3:    move.l  a2,a1
        move.l  a3,a4
        bsr     turns
        fcmp.x  fp6,fp0
        fblt    .other
        move.l  a3,a1
        move.l  a6,a4
        bsr     turns
        fcmp.x  fp6,fp0
        fblt    .other
        move.l  a6,a1
        move.l  a2,a4
        bsr     turns
        fcmp.x  fp6,fp0
        fblt    .other
.no:    moveq   #0,d0
        bra.s   .done
.yes:   moveq   #1,d0
        bra.s   .done
.line:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a6
        rts

; Corner D7 and its neighbours: a face in front, and one behind. Its sides are lines where they are the outline's
nd_faces:
        movem.l d0-d6/a0-a1,-(sp)
        lea     nd,a0
        moveq   #0,d0
        move.w  2(a0,d7.l*8),d0
        move.w  (a0,d0.l*8),d4                  ; D4, D5, D6 their points
        and.l   #$FFFF,d4
        moveq   #0,d5
        move.w  (a0,d7.l*8),d5
        moveq   #0,d0
        move.w  4(a0,d7.l*8),d0
        moveq   #0,d6
        move.w  (a0,d0.l*8),d6
        move.l  pt_next,a1
        moveq   #0,d3
        cmp.l   (a1,d4.l*4),d5
        bne.s   .s1
        addq.l  #4,d3
.s1:    cmp.l   (a1,d5.l*4),d6
        bne.s   .s2
        addq.l  #2,d3
.s2:    cmp.l   (a1,d6.l*4),d4
        bne.s   .s3
        addq.l  #1,d3
.s3:    move.l  d4,d0
        move.l  d5,d1
        move.l  d6,d2
        bsr     gn_face
        move.l  d3,d0                           ; behind: the last two changed over, and their sides
        and.l   #2,d3
        btst    #0,d0
        beq.s   .b1
        addq.l  #4,d3
.b1:    btst    #2,d0
        beq.s   .b2
        addq.l  #1,d3
.b2:    move.l  pt_n,d0
        move.l  d6,d1
        add.l   d0,d1
        move.l  d5,d2
        add.l   d0,d2
        add.l   d4,d0
        bsr     gn_face
        movem.l (sp)+,d0-d6/a0-a1
        rts

; The hole whose ring has corner D2 joined to the one D7 is in: from its rightmost point to the nearest corner
; that nothing is between
nd_join:
        movem.l d0-d6/a0-a6,-(sp)
        lea     nd,a0
        move.l  d2,d1                           ; its rightmost → D3
        move.l  d2,d3
        move.l  d2,d0
        bsr     nd_point
        move.l  a1,a2
.right: moveq   #0,d0
        move.w  4(a0,d1.l*8),d0
        move.l  d0,d1
        cmp.l   d2,d1
        beq.s   .found
        bsr     nd_point
        move.l  (a1),d0
        cmp.l   (a2),d0
        ble.s   .right
        move.l  a1,a2                           ; A2 its point
        move.l  d1,d3
        bra.s   .right
.found: fmove.l #0,fp5                          ; those nearer than this have been tried
.next:  moveq   #-1,d4                          ; D4 the nearest that has not
        move.l  d7,d1
.near:  move.l  d1,d0
        bsr     nd_point
        fmove.l (a1),fp0
        fsub.l  (a2),fp0
        fmul.x  fp0,fp0
        fmove.l 4(a1),fp1
        fsub.l  4(a2),fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.x  fp5,fp0
        fble    .tried
        tst.l   d4
        bmi.s   .better
        fcmp.x  fp6,fp0
        fbge    .tried
.better:
        fmove.x fp0,fp6
        move.l  d1,d4
.tried: moveq   #0,d0
        move.w  4(a0,d1.l*8),d0
        move.l  d0,d1
        cmp.l   d7,d1
        bne.s   .near
        tst.l   d4
        bmi.s   .any
        fmove.x fp6,fp5
        ; every corner in that place: one that sees it?
        move.l  d4,d0
        bsr     nd_point
        move.l  a1,a3                           ; A3 the place
        move.l  d7,d1
.same:  move.l  d1,d0
        bsr     nd_point
        move.l  (a1),d0
        cmp.l   (a3),d0
        bne.s   .other
        move.l  4(a1),d0
        cmp.l   4(a3),d0
        bne.s   .other
        bsr     nd_sees                         ; D1 the point A2?
        bne.s   .join
.other: moveq   #0,d0
        move.w  4(a0,d1.l*8),d0
        move.l  d0,d1
        cmp.l   d7,d1
        bne.s   .same
        bra     .next
.any:   move.l  d7,d1                           ; (none: the outlines cross; any)
.join:  ; … D1 → D3 … round the hole … D3' → D1' → …
        move.l  nd_n,d4                         ; D4, D5 the two again
        move.l  d4,d5
        addq.l  #1,d5
        addq.l  #2,nd_n
        move.w  (a0,d3.l*8),(a0,d4.l*8)
        move.w  (a0,d1.l*8),(a0,d5.l*8)
        moveq   #0,d0
        move.w  2(a0,d3.l*8),d0                 ; the hole's last before D3 goes to D3'
        move.w  d4,4(a0,d0.l*8)
        move.w  d0,2(a0,d4.l*8)
        move.w  d5,4(a0,d4.l*8)
        move.w  d4,2(a0,d5.l*8)
        moveq   #0,d0
        move.w  4(a0,d1.l*8),d0                 ; D1' goes on where D1 did
        move.w  d0,4(a0,d5.l*8)
        move.w  d5,2(a0,d0.l*8)
        move.w  d3,4(a0,d1.l*8)
        move.w  d1,2(a0,d3.l*8)
        movem.l (sp)+,d0-d6/a0-a6
        rts

; Does corner D1 see the point A2 (of the hole with corner D3): is it on the inner side there, and no side of
; either ring between? → Z clear if it does
nd_sees:
        movem.l d0-d6/a1/a3-a6,-(sp)
        move.l  d1,d0
        bsr     nd_point
        move.l  a1,a3                           ; A3 its place
        moveq   #0,d0
        move.w  2(a0,d1.l*8),d0
        bsr     nd_point
        move.l  a1,a6                           ; A6 the one before
        moveq   #0,d0
        move.w  4(a0,d1.l*8),d0
        bsr     nd_point
        move.l  a1,a5                           ; A5 the one after
        fmove.l #0,fp6
        move.l  a5,-(sp)
        move.l  a6,a1                           ; does it turn left there?
        move.l  a3,a4
        bsr     turns
        fmove.x fp0,fp7
        move.l  a3,a1                           ; left of the way on …
        move.l  a5,a4
        move.l  a2,a5
        bsr     turns
        fmove.x fp0,fp3
        move.l  a6,a1                           ; … and of the way there
        move.l  a3,a4
        bsr     turns
        move.l  (sp)+,a5
        fcmp.x  fp6,fp7
        fblt    .reflex
        fcmp.x  fp6,fp3
        fble    .no
        fcmp.x  fp6,fp0
        fble    .no
        bra.s   .sides
.reflex:                                        ; (a corner inwards: one of them is enough)
        fcmp.x  fp6,fp3
        fbgt    .sides
        fcmp.x  fp6,fp0
        fble    .no
.sides: move.l  d7,d4                           ; both rings' sides
        bsr.s   .ring
        bne.s   .no
        move.l  d3,d4
        bsr.s   .ring
        bne.s   .no
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d0-d6/a1/a3-a6            ; (the flags kept)
        rts
; Does a side of the ring from D4 cross the way from A3 to A2? → Z clear if one does
.ring:  move.l  d4,d5
.side:  move.l  d5,d0
        bsr     nd_point
        move.l  a1,a6                           ; A6 to A4
        moveq   #0,d0
        move.w  4(a0,d5.l*8),d0
        move.l  d0,d5
        bsr     nd_point
        move.l  a1,-(sp)
        move.l  a3,a1                           ; its ends on either side of the way …
        move.l  a2,a4
        move.l  a6,a5
        bsr     turns
        fmove.x fp0,fp3
        move.l  (sp),a5
        bsr     turns
        fmul.x  fp3,fp0
        fcmp.x  fp6,fp0
        fbge    .clear
        move.l  a6,a1                           ; … and the way's ends on either side of it
        move.l  (sp),a4
        move.l  a3,a5
        bsr     turns
        fmove.x fp0,fp3
        move.l  a2,a5
        bsr     turns
        fmul.x  fp3,fp0
        fcmp.x  fp6,fp0
        fbge    .clear
        addq.l  #4,sp
        moveq   #1,d0
        rts
.clear: addq.l  #4,sp
        cmp.l   d4,d5
        bne.s   .side
        moveq   #0,d0
        rts

; ── A profile spun ───────────────────────────────────────────────────────────

; The one outline there is, across from the line and along it, spun round it in D0 sides. D1 = 1 it is closed (a
; ring), 0 it has two ends, which are joined to the line
gn_spin:
        movem.l d0-d7/a0-a4,-(sp)
        tst.w   gn_full
        bne     .done
        move.l  d0,d6                           ; D6 the sides, D5 the points
        move.l  d1,d7
        fmove.l #0,fp7                          ; FP7 so many steps of a side round at first: four sides stand flat
        cmp.l   #4,d6
        bne.s   .corner
        fmove.d half,fp7
.corner:
        move.l  pt_n,d5
        cmp.l   #2,d5
        blo     .done
        move.l  pt_x,a2
        lea     ring_at,a3                      ; a point's ring: its first point's number, + $10000 if it is alone
        moveq   #0,d4
.ring:  move.l  gn_nv,d3
        cmp.l   #PT_MAX/8,d4
        bhs     .full
        fmove.l (a2)+,fp4                       ; FP4 how far from the line, FP5 along it
        fabs.x  fp4,fp4
        fmove.l (a2)+,fp5
        fmove.l #0,fp0
        fcmp.x  fp0,fp4
        fbeq    .pole
        move.l  d3,(a3)+
        moveq   #0,d2
.point: fmove.l d2,fp2
        fadd.x  fp7,fp2
        fmul.d  two_pi,fp2
        fdiv.l  d6,fp2
        fcos.x  fp2,fp0
        fmul.x  fp4,fp0
        fsin.x  fp2,fp2
        fmul.x  fp4,fp2
        fmove.x fp5,fp1
        bsr     gn_point
        addq.l  #1,d2
        cmp.l   d6,d2
        blo.s   .point
        bra.s   .rnext
.pole:  or.l    #$10000,d3
        move.l  d3,(a3)+
        fmove.x fp0,fp2
        fmove.x fp5,fp1
        bsr     gn_point
.rnext: addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .ring
        ; between each ring and the next
        lea     ring_at,a3
        moveq   #0,d4
.band:  move.l  (a3,d4.l*4),d0
        move.l  d4,d1
        addq.l  #1,d1
        cmp.l   d5,d1
        blo.s   .two
        tst.l   d7
        beq     .ends
        moveq   #0,d1
.two:   move.l  (a3,d1.l*4),d1
        bsr     .strip
        addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .band
        bra.s   .done
.ends:  move.l  (a3),d1                         ; its two ends: flat to the line, if they are not on it
        moveq   #0,d0
        bsr     .lid
        move.l  -4(a3,d5.l*4),d1
        moveq   #1,d0
        bsr     .lid
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
.full:  move.w  #1,gn_full
        bra.s   .done
; Faces between ring D0 and ring D1
.strip: movem.l d0-d5,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        btst    #16,d4
        beq.s   .low
        btst    #16,d5
        bne     .sdone                          ; (both on the line)
.low:   and.l   #$FFFF,d4
        and.l   #$FFFF,d5
        movem.l d0-d1,-(sp)
        moveq   #0,d2
.quad:  move.l  d2,d3                           ; D2 this side, D3 the next
        addq.l  #1,d3
        cmp.l   d6,d3
        blo.s   .wrap
        moveq   #0,d3
.wrap:  move.l  d2,-(sp)
        btst    #0,5(sp)                        ; (bit 16 of D0: the low ring is a point)
        bne.s   .lowpole
        btst    #0,9(sp)
        bne.s   .highpole
        move.l  d4,d0                           ; a0 a1 b1, a0 b1 b0
        add.l   d2,d0
        move.l  d4,d1
        add.l   d3,d1
        move.l  d5,d2
        add.l   d3,d2
        move.l  d3,-(sp)
        moveq   #6,d3
        bsr     gn_face
        move.l  (sp)+,d3
        move.l  d2,d1
        move.l  d5,d2
        add.l   (sp),d2
        move.l  d3,-(sp)
        moveq   #3,d3
        bsr     gn_face
        move.l  (sp)+,d3
        bra.s   .qnext
.lowpole:                                       ; a b1 b0
        move.l  d4,d0
        move.l  d5,d1
        add.l   d3,d1
        add.l   d5,d2
        moveq   #7,d3
        bsr     gn_face
        bra.s   .qnext
.highpole:                                      ; a0 a1 b
        move.l  d4,d0
        add.l   d2,d0
        move.l  d4,d1
        add.l   d3,d1
        move.l  d5,d2
        moveq   #7,d3
        bsr     gn_face
.qnext: move.l  (sp)+,d2
        addq.l  #1,d2
        cmp.l   d6,d2
        blo     .quad
        addq.l  #8,sp
.sdone: movem.l (sp)+,d0-d5
        rts
; The ring D1 closed flat: the first one (D0 = 0) or the last
.lid:   btst    #16,d1
        bne.s   .lpole
        movem.l d0-d5,-(sp)
        move.l  d0,d5
        move.l  d1,d4
        moveq   #1,d2                           ; from its first point
.fan:   move.l  d2,d3
        addq.l  #1,d3
        cmp.l   d6,d3
        bhs.s   .ldone
        move.l  d2,-(sp)
        move.l  d4,d0
        move.l  d4,d1
        add.l   d2,d1
        move.l  d4,d2
        add.l   d3,d2
        tst.l   d5                              ; (its sides are the rings' already)
        bne.s   .last
        exg     d1,d2
.last:  move.l  d3,-(sp)
        moveq   #0,d3
        bsr     gn_face
        move.l  (sp)+,d3
        move.l  (sp)+,d2
        addq.l  #1,d2
        bra.s   .fan
.ldone: movem.l (sp)+,d0-d5
.lpole: rts

; ── Ready ones ───────────────────────────────────────────────────────────────

; Shape D0 (0 a box …) made in the middle of what is seen
make_shape:
        move.l  d0,d6
        tst.w   untouched                       ; (the stone was only there to be looked at)
        beq.s   .mine
        bsr     new_doc
.mine:  bsr     stop_making
        move.w  #1,four
        bsr     gn_begin
        bne     redraw
        moveq   #P_FRONT,d7
        bsr     pane_axes
        lea     shapes,a4
        move.l  d6,d0
        lsl.l   #4,d0
        add.l   d0,a4                           ; its points.l, their kind.w, how many.w, its depth or sides.w,
        move.w  4(a4),d5                        ;   its name.l
        bsr     ct_begin
        cmp.w   #SH_ARC,d5
        beq.s   .arc
        move.l  (a4),a0
        move.w  6(a4),d4
        subq.w  #1,d4
.point: move.w  (a0)+,d0
        ext.l   d0
        move.w  (a0)+,d1
        ext.l   d1
        bsr     ct_point
        dbf     d4,.point
        bra.s   .made
.arc:   move.w  sides,d4                        ; part of a circle: across, its radius, from.w, how far.w
        ext.l   d4
        lsr.l   #1,d4
        cmp.w   #6,d4
        bhs.s   .fine
        moveq   #6,d4
.fine:  move.l  (a4),a0
        moveq   #0,d3
.apoint:
        fmove.l d3,fp0
        fmul.w  6(a0),fp0
        fdiv.l  d4,fp0
        fadd.w  4(a0),fp0
        fmul.l  #100,fp0
        fmul.d  c_radian,fp0
        fcos.x  fp0,fp1
        fsin.x  fp0,fp2
        fmul.w  2(a0),fp1
        fadd.w  (a0),fp1
        fmul.w  2(a0),fp2
        fmove.l fp1,d0
        fmove.l fp2,d1
        bsr     ct_point
        addq.l  #1,d3
        cmp.l   d4,d3
        bls.s   .apoint
.made:  cmp.w   #SH_DEEP,d5
        bne.s   .spun
        bsr     ct_end
        moveq   #0,d0
        bsr     ct_together
        moveq   #0,d0
        move.w  8(a4),d0
        bsr     gn_deep
        bra.s   .named
.spun:  move.w  8(a4),d0
        ext.l   d0
        bne.s   .sides
        move.w  sides,d0
        ext.l   d0
.sides: moveq   #0,d1
        move.w  14(a4),d1                       ; (closed?)
        beq.s   .open
        bsr     ct_end                          ; (its last point is its first)
.open:  bsr     gn_spin
.named: move.l  10(a4),a0
; Made as A0, and moved to the middle of what is seen
place_made:
        moveq   #1,d0
        bsr     gn_centre
        bsr     add_made
        move.w  #P_FRONT,active
        clr.w   big
        move.w  #1,four
        bra     redraw

; Its points moved by where the panes look, on the grid
gn_centre:
        movem.l d0-d3/a0-a1,-(sp)
        lea     wc,a1
        move.l  (a1)+,d0
        bsr     snap
        move.l  d0,d1
        move.l  (a1)+,d0
        bsr     snap
        move.l  d0,d2
        move.l  (a1)+,d0
        bsr     snap
        move.l  d0,d3
        move.l  gn_v,a0
        move.l  gn_nv,d0
        bra.s   .next
.each:  add.w   d1,(a0)+
        add.w   d2,(a0)+
        add.w   d3,(a0)+
.next:  subq.l  #1,d0
        bpl.s   .each
        movem.l (sp)+,d0-d3/a0-a1
        rts

; ── Letters ──────────────────────────────────────────────────────────────────

; ask_buf's letters, 10 high (a capital), 3 deep, standing up
make_letters:
        tst.w   untouched
        beq.s   .mine
        bsr     new_doc
.mine:  bsr     gn_begin
        bne     redraw
        moveq   #P_FRONT,d7
        bsr     pane_axes
        moveq   #0,d0
        move.w  font,d0
        bsr     read_font                       ; → A3 the font, 0 none
        cmp.l   #0,a3
        beq     .nofont
        clr.l   lt_pen
        lea     ask_buf,a4
.char:  bsr     utf8
        tst.l   d0
        beq.s   .end
        bsr     find_letter                     ; → A2 it, Z set if it is not there
        beq.s   .char
        move.l  ct_n,d5
        move.l  a3,a0
        add.l   4(a2),a0
        addq.l  #8,a0                           ; (past its box)
        bsr     letter_outlines
        move.l  d5,d0
        bsr     ct_together
        moveq   #0,d0
        move.w  2(a2),d0
        add.l   d0,lt_pen
        bra.s   .char
.end:   tst.l   ct_n
        beq     refused                         ; (only spaces)
        move.l  lt_pen,d0                       ; its middle in the middle
        bsr     .across
        asr.l   #1,d0
        move.l  pt_x,a0
        move.l  pt_n,d1
.each:  sub.l   d0,(a0)+
        sub.l   #500,(a0)+
        subq.l  #1,d1
        bne.s   .each
        move.l  #300,d0
        bsr     gn_deep
        lea     ask_buf,a0
        bra     place_made
.across:                                        ; (thousandths of its size in hundredths: 1000 for 716)
        muls.l  #1000,d0
        divs.l  #716,d0
        rts
.nofont:
        move.l  #txt_nofont,msg
        bsr     beep
        bra     redraw

; The letter's outlines from A0: 1 a new one there, 2 a line, 3 a curve by a point to another, else the end
letter_outlines:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7                           ; D7 one is begun
.next:  move.w  (a0)+,d0
        cmp.w   #1,d0
        beq.s   .move
        cmp.w   #2,d0
        beq.s   .line
        cmp.w   #3,d0
        beq.s   .curve
        tst.w   d7
        beq.s   .done
        bsr     ct_end
.done:  movem.l (sp)+,d0-d7/a0
        rts
.move:  tst.w   d7
        beq.s   .new
        bsr     ct_end
.new:   moveq   #1,d7
        bsr     ct_begin
.line:  bsr     .point
        move.l  d0,d5                           ; D5, D6 where it is
        move.l  d1,d6
        bsr     ct_point
        bra.s   .next
.curve: bsr     .point
        move.l  d0,cv_x
        move.l  d1,cv_y
        bsr     .point
        move.l  d0,cv_ex
        move.l  d1,cv_ey
        movem.l d5-d6,cv_sx
        moveq   #3,d2
        bsr     curve_points
        move.l  cv_ex,d5
        move.l  cv_ey,d6
        bra.s   .next
.point: move.w  (a0)+,d0
        ext.l   d0
        add.l   lt_pen,d0
        muls.l  #1000,d0
        divs.l  #716,d0
        move.w  (a0)+,d1
        ext.l   d1
        muls.l  #1000,d1
        divs.l  #716,d1
        rts

; The curve from cv_sx, cv_sy towards cv_x, cv_y to cv_ex, cv_ey in D2 lines, its first point not given
curve_points:
        movem.l d0-d3,-(sp)
        moveq   #1,d3
.step:  fmove.l d3,fp2
        fdiv.l  d2,fp2                          ; FP2 t, FP3 1 − t
        fmove.l #1,fp3
        fsub.x  fp2,fp3
        fmove.x fp3,fp4                         ; (1 − t)², 2t(1 − t), t²
        fmul.x  fp3,fp4
        fmove.x fp2,fp5
        fmul.x  fp3,fp5
        fadd.x  fp5,fp5
        fmul.x  fp2,fp2
        fmove.l cv_sx,fp0
        fmul.x  fp4,fp0
        fmove.l cv_x,fp1
        fmul.x  fp5,fp1
        fadd.x  fp1,fp0
        fmove.l cv_ex,fp1
        fmul.x  fp2,fp1
        fadd.x  fp1,fp0
        fmove.l fp0,d0
        fmul.l  cv_sy,fp4
        fmul.l  cv_y,fp5
        fmul.l  cv_ey,fp2
        fadd.x  fp5,fp4
        fadd.x  fp2,fp4
        fmove.l fp4,d1
        bsr     ct_point
        addq.l  #1,d3
        cmp.l   d2,d3
        bls     .step
        movem.l (sp)+,d0-d3
        rts

; The code of the letter at A4 → D0, A4 after it (0 at the end)
utf8:   moveq   #0,d0
        move.b  (a4)+,d0
        cmp.b   #$C0,d0
        blo.s   .done
        and.w   #$1F,d0
        lsl.w   #6,d0
        move.b  (a4),d1
        beq.s   .done
        addq.l  #1,a4
        and.w   #$3F,d1
        or.w    d1,d0
.done:  rts

; The letter D0 of the font A3 → A2 its eight bytes: its code.w, how wide it is.w, where its outlines are.l;
; Z set: the font has not got it
find_letter:
        movem.l d1-d2,-(sp)
        move.w  14(a3),d1
        lea     16(a3),a2
        moveq   #0,d2
        bra.s   .next
.each:  move.w  (a2),d2
        cmp.l   d2,d0
        beq.s   .found
        addq.l  #8,a2
.next:  dbf     d1,.each
        moveq   #0,d1
        bra.s   .done
.found: moveq   #1,d1
.done:  movem.l (sp)+,d1-d2                     ; (the flags kept)
        rts

; The fonts of /system/fonts → n_fonts, their files' names without .n68o (font_names), and as the menu calls
; them (font_labels): sans_bold is Sans Bold
list_fonts:
        movem.l d0-d7/a0-a4,-(sp)
        clr.w   n_fonts
        moveq   #0,d7
.entry: cmp.w   #FONTS_MAX,n_fonts
        bhs     .done
        move.l  #fonts_folder,HOST+HOST_ARG0
        move.l  d7,HOST+HOST_ARG1
        move.l  #dir_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d7
        tst.l   dir_ent
        bmi.s   .entry
        lea     dir_ent+8,a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #6,a1                           ; A1 where its .n68o would be
        move.l  a1,d0
        sub.l   a0,d0
        ble.s   .entry
        cmp.l   #FONT_NAME-1,d0
        bhi.s   .entry
        lea     txt_n68o,a2
        move.l  a1,a3
.ext:   move.b  (a2)+,d1
        beq.s   .one
        move.b  (a3)+,d2
        or.b    #$20,d2
        cmp.b   d1,d2
        beq.s   .ext
        bra.s   .entry
.one:   clr.b   (a1)
        moveq   #0,d0
        move.w  n_fonts,d0
        mulu.w  #FONT_NAME,d0
        lea     font_names,a1
        add.l   d0,a1
        lea     font_labels,a3
        add.l   d0,a3
        moveq   #1,d3                           ; (a word begins)
.copy:  move.b  (a0)+,d1
        move.b  d1,(a1)+
        beq.s   .ended
        cmp.b   #'_',d1
        bne.s   .letter
        moveq   #' ',d1
.letter:
        tst.b   d3
        beq.s   .small
        cmp.b   #'a',d1
        blo.s   .small
        cmp.b   #'z',d1
        bhi.s   .small
        sub.b   #32,d1
.small: moveq   #0,d3
        cmp.b   #' ',d1
        bne.s   .put
        moveq   #1,d3
.put:   move.b  d1,(a3)+
        bra.s   .copy
.ended: clr.b   (a3)
        addq.w  #1,n_fonts
        bra     .entry
.done:  lea     menu_fonts+4,a1                 ; the menu's items
        moveq   #0,d0
        lea     font_labels,a0
.item:  cmp.w   n_fonts,d0
        bhs.s   .made
        move.w  d0,d1
        add.w   #M_FONT,d1
        move.w  d1,(a1)+
        move.l  a0,(a1)+
        lea     FONT_NAME(a0),a0
        addq.w  #1,d0
        bra.s   .item
.made:  tst.w   d0
        bne.s   .some
        move.w  #M_FONT,(a1)+
        move.l  #txt_nofont,(a1)+
.some:  move.w  #-1,(a1)
        lea     txt_sans_bold,a2                ; Sans Bold to begin with, if it is there
        moveq   #0,d0
        lea     font_names,a0
.look:  cmp.w   n_fonts,d0
        bhs.s   .out
        move.l  a0,a1
        move.l  a2,a3
.same:  move.b  (a1)+,d1
        cmp.b   (a3)+,d1
        bne.s   .other
        tst.b   d1
        bne.s   .same
        move.w  d0,font
        bra.s   .out
.other: lea     FONT_NAME(a0),a0
        addq.w  #1,d0
        bra.s   .look
.out:   movem.l (sp)+,d0-d7/a0-a4
        rts

; Font D0's file → A3, 0 if it cannot be read (the one read last is kept)
read_font:
        movem.l d0-d4/a0-a2,-(sp)
        move.l  font_mem,a3
        cmp.l   #0,a3
        beq.s   .new
        cmp.w   font_read,d0
        beq     .done
        bra.s   .read
.new:   move.l  d0,d4
        move.l  #FONT_MAX,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,font_mem
        move.l  d0,a3
        beq.s   .done
        move.l  d4,d0
.read:  move.w  d0,font_read
        lea     line2,a1                        ; /system/fonts/name.n68o
        lea     fonts_folder,a0
        bsr     append
        move.b  #'/',(a1)+
        mulu.w  #FONT_NAME,d0
        lea     font_names,a0
        add.l   d0,a0
        bsr     append
        lea     txt_n68o,a0
        bsr     append
        lea     line2,a0
        move.l  a3,a1
        move.l  #FONT_MAX,d1
        rom     ROM_LOAD
        cmp.l   #24,d0
        blt.s   .bad
        cmp.l   #"N68O",(a3)
        bne.s   .bad
        moveq   #0,d4                           ; (its table inside it)
        move.w  14(a3),d4
        lsl.l   #3,d4
        add.l   #16,d4
        cmp.l   d0,d4
        bls.s   .done
.bad:   move.w  #-1,font_read
        sub.l   a3,a3
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; ── Drawn with the mouse ─────────────────────────────────────────────────────

; D0 = MK_…: a profile to spin or an outline to give depth is drawn in one of the three flat views
start_making:
        move.w  d0,d6
        tst.w   untouched
        beq.s   .mine
        bsr     new_doc
.mine:  bsr     gn_begin
        bne     redraw
        moveq   #0,d0
        bsr     choose_all
        move.w  d6,making
        clr.w   mk_n
        clr.w   mk_closed
        move.w  #P_FRONT,mk_pane
        move.w  #1,four
        clr.l   msg
        bsr     ticks
        bra     redraw

; Not after all: the objects as they are
stop_making:
        tst.w   making
        beq.s   .not
        clr.w   making
        clr.w   asking
        bsr     show_doc
.not:   rts

; Pressed at at_x, at_y in pane D7 (a flat one), D3 those held: the next point; with Shift a round one, which
; the line only bends towards. The first again, or twice in one place: that was all
mk_press:
        move.w  mk_n,d4
        bne.s   .same
        move.w  d7,mk_pane
.same:  cmp.w   mk_pane,d7
        bne     nothing
        cmp.w   #MK_MAX,d4
        bhs     nothing
        bsr     pane_axes
        bsr     mk_pointer                      ; → D0, D1 the point
        cmp.w   #3,d4
        blo.s   .open
        lea     mk_pts,a0
        movem.l d0-d1,-(sp)
        move.l  (a0),d0
        bsr     u_px
        sub.l   at_x,d0
        bsr     .near
        bne.s   .far
        move.l  4(a0),d0
        bsr     v_px
        sub.l   at_y,d0
        bsr     .near
.far:   movem.l (sp)+,d0-d1
        bne.s   .open
        move.w  #1,mk_closed
        bra     making_done
.open:  tst.w   d4
        beq.s   .add
        move.l  d4,d2
        mulu.w  #12,d2
        lea     mk_pts-12,a0
        add.l   d2,a0
        cmp.l   (a0),d0
        bne.s   .add
        cmp.l   4(a0),d1
        beq     making_done
.add:   move.l  d4,d2
        mulu.w  #12,d2
        lea     mk_pts,a0
        add.l   d2,a0
        move.l  d0,(a0)+
        move.l  d1,(a0)+
        move.l  d3,d2
        and.l   #MOD_SHIFT,d2
        move.l  d2,(a0)
        addq.w  #1,mk_n
        bsr     mk_show
        bra     redraw
.near:  tst.l   d0                              ; → Z set if D0 is almost nothing
        bpl.s   .plus
        neg.l   d0
.plus:  cmp.l   #MK_NEAR,d0
        bgt.s   .no
        cmp.w   d0,d0
.no:    rts

; Where the pointer is, on the grid → D0, D1
mk_pointer:
        move.l  at_y,d0
        bsr     px_v
        bsr     snap
        move.l  d0,d1
        move.l  at_x,d0
        bsr     px_u
        bra     snap

mk_back:
        tst.w   mk_n
        beq     nothing
        subq.w  #1,mk_n
        clr.w   mk_closed
        bsr     mk_show
        bra     redraw

; No more points: spun, or asked how deep
making_done:
        cmp.w   #2,mk_n
        blo     nothing
        cmp.w   #MK_DEPTH,making
        bne.s   finish_making
        cmp.w   #3,mk_n
        blo     nothing
        lea     line,a1
        move.l  depth,d0
        bsr     put_hundredths
        clr.b   (a1)
        lea     line,a0
        moveq   #ASK_DEPTH,d0
        bsr     ask
        bra     redraw
finish_making:
        bsr     mk_make
        bne.s   .not
        lea     txt_n_spun,a0
        cmp.w   #MK_SPIN,making
        beq.s   .named
        lea     txt_n_deep,a0
.named: move.w  mk_pane,active
        clr.w   making
        moveq   #1,d0
        bsr     add_made
        beq     redraw
        bsr     show_doc                        ; (it could not be: as it was)
        bra     redraw
.not:   bsr     beep
        bra     redraw

; What it would be, shown with the others
mk_show:
        movem.l d0/a0,-(sp)
        cmp.w   #2,mk_n
        blo.s   .none
        cmp.w   #MK_SPIN,making
        beq.s   .try
        cmp.w   #3,mk_n
        blo.s   .none
.try:   bsr     mk_make
        bne.s   .none
        lea     txt_n_spun,a0
        moveq   #0,d0
        bsr     add_made
        beq.s   .done
.none:  bsr     show_doc
.done:  movem.l (sp)+,d0/a0
        rts

; The points pressed made to an object → Z set if there is one
mk_make:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     gn_begin
        bne     .no
        moveq   #0,d7
        move.w  mk_pane,d7
        bsr     pane_axes
        moveq   #0,d6                           ; D6 its last point is joined to the first
        cmp.w   #MK_DEPTH,making
        beq.s   .round
        tst.w   mk_closed
        beq.s   .open
.round: moveq   #1,d6
.open:  bsr     ct_begin
        bsr     mk_line
        cmp.w   #MK_DEPTH,making
        beq.s   .deep
        tst.w   d6
        beq.s   .spin
        bsr     ct_end
.spin:  moveq   #0,d0
        move.w  sides,d0
        move.l  d6,d1
        bsr     gn_spin
        bra.s   .made
.deep:  bsr     ct_end
        moveq   #0,d0
        bsr     ct_together
        move.l  depth,d0
        bsr     gn_deep
.made:  tst.w   gn_full
        bne.s   .no
        tst.l   gn_nf
        beq.s   .no
        movem.l (sp)+,d0-d7/a0-a3
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d7/a0-a3
        move.w  #0,ccr
        rts

; The points pressed as an outline's points, the round ones as curves: a curve goes from half way before one to
; half way after it. D6 = 1 the last is followed by the first
mk_line:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d5
        move.w  mk_n,d5
        moveq   #0,d4
.each:  bsr     .at                             ; → A0 point D4
        tst.l   8(a0)
        bne.s   .round
.sharp: move.l  (a0),d0
        move.l  4(a0),d1
        bsr     ct_point
        bra.s   .next
.round: tst.w   d6                              ; (at an end of an open one: a sharp one)
        bne.s   .bend
        tst.l   d4
        beq.s   .sharp
        move.l  d5,d0
        subq.l  #1,d0
        cmp.l   d4,d0
        beq.s   .sharp
.bend:  move.l  (a0),cv_x
        move.l  4(a0),cv_y
        move.l  d4,-(sp)
        subq.l  #1,d4
        bpl.s   .before
        add.l   d5,d4
.before:
        bsr     .at
        bsr     .way
        movem.l d0-d1,cv_sx
        bsr     ct_point
        move.l  (sp),d4
        addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .after
        moveq   #0,d4
.after: bsr     .at
        bsr     .way
        movem.l d0-d1,cv_ex
        moveq   #MK_CURVE,d2
        bsr     curve_points
        move.l  (sp)+,d4
.next:  addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .each
        movem.l (sp)+,d0-d7/a0-a3
        rts
.at:    move.l  d4,d0
        mulu.l  #12,d0
        lea     mk_pts,a0
        add.l   d0,a0
        rts
; Where the curve meets the one A0 → D0, D1: half way to a round one, a sharp one itself
.way:   move.l  (a0),d0
        move.l  4(a0),d1
        tst.l   8(a0)
        beq.s   .itself
        tst.w   d6
        bne.s   .half
        tst.l   d4
        beq.s   .itself
        move.l  d5,d2
        subq.l  #1,d2
        cmp.l   d4,d2
        beq.s   .itself
.half:  add.l   cv_x,d0
        asr.l   #1,d0
        add.l   cv_y,d1
        asr.l   #1,d1
.itself:
        rts

; Drawn in its pane, over what is there: the line it is spun round, the points, and on to the pointer
mk_draw:
        movem.l d0-d7/a0-a3,-(sp)
        cmp.w   #MK_SPIN,making
        bne.s   .points
        moveq   #0,d0
        bsr     u_px
        move.l  d0,d1
        moveq   #0,d2
        moveq   #1,d3
        move.l  pn_h,d4
        move.w  #C_AXIS,d5
        bsr     pane_fill
.points:
        move.w  ms_look,-(sp)
        move.l  ms_lift,-(sp)
        move.w  #MS_WIRE,ms_look
        move.l  #$7FFFFFFF,ms_lift
        tst.w   mk_n
        beq     .pointer
        clr.l   pt_n                            ; the line as it bends
        clr.l   ct_n
        clr.w   gn_full
        moveq   #0,d6
        move.w  mk_closed,d6
        bsr     ct_begin
        bsr     mk_line
        move.l  pt_x,a2
        move.l  pt_n,d7
        subq.l  #1,d7
        ble.s   .spots
.line:  movem.l (a2),d0-d3
        move.w  #MS_MARK,d5
        bsr     pane_line
        cmp.w   #MK_SPIN,making                 ; … and its other half
        bne.s   .one
        movem.l (a2),d0-d3
        neg.l   d0
        neg.l   d2
        move.w  #MS_MARKDIM,d5
        bsr     pane_line
.one:   addq.l  #8,a2
        subq.l  #1,d7
        bne.s   .line
.spots: tst.w   asking
        bne.s   .marks
        tst.w   mk_closed
        bne.s   .marks
        move.w  active,d0                       ; on to the pointer
        cmp.w   mk_pane,d0
        bne.s   .marks
        bsr     mk_pointer
        move.l  d0,d2
        move.l  d1,d3
        moveq   #0,d0
        move.w  mk_n,d0
        mulu.w  #12,d0
        lea     mk_pts-12,a0
        add.l   d0,a0
        move.l  (a0),d0
        move.l  4(a0),d1
        move.w  #C_LIGHT,d5
        bsr     pane_line
.marks: lea     mk_pts,a2
        move.w  mk_n,d7
        subq.w  #1,d7
.mark:  move.l  (a2),d0
        bsr     u_px
        move.l  d0,d1
        subq.l  #2,d1
        move.l  4(a2),d0
        bsr     v_px
        move.l  d0,d2
        subq.l  #2,d2
        moveq   #5,d3
        moveq   #5,d4
        move.w  #C_LIGHT,d5
        tst.l   8(a2)
        beq.s   .sharp
        move.w  #MS_MARK,d5
.sharp: bsr     pane_fill
        lea     12(a2),a2
        dbf     d7,.mark
.pointer:
        tst.w   mk_n                            ; the first point, where it would be
        bne.s   .drawn
        bsr     mk_pointer
        move.l  d1,d2
        bsr     u_px
        move.l  d0,d1
        subq.l  #1,d1
        move.l  d2,d0
        bsr     v_px
        move.l  d0,d2
        subq.l  #1,d2
        moveq   #3,d3
        moveq   #3,d4
        move.w  #C_LIGHT,d5
        bsr     pane_fill
.drawn: move.l  (sp)+,ms_lift
        move.w  (sp)+,ms_look
        movem.l (sp)+,d0-d7/a0-a3
        rts
