; draft_cut.i — Draft: the tools that begin with a line already drawn. Trim takes away the part of it
; between those that cross it, or with Shift makes it longer to the next one it meets; Parallel draws
; another beside it; Radius and Angle are measures of a circle, and of two lines.
;
;   picking     Z clear: the tool takes the line under the pointer now, not a place
;   more_place  the tool's next press; more_over: what is shown of it before that
;   walk_radius, walk_angle   A5 = an item: its lines, as draft_lines.i's walk gives them
;
; A line, an arc or a circle is reckoned with as a curve (CU_…): a place on it is how far along it
; that is, in hundredths of a millimetre from its beginning.

CU_KIND         equ     0                       ; L  0 a line, 1 an arc, 2 a circle
CU_LEN          equ     8                       ; D  how long it is
CU_SX           equ     16                      ; D  where it begins and ends
CU_SY           equ     24
CU_EX           equ     32
CU_EY           equ     40
CU_X            equ     48                      ; D  a line: its way, as long as 1; else its centre,
CU_Y            equ     56
CU_R            equ     64                      ; D  its radius,
CU_A0           equ     72                      ;    the angle it begins at,
CU_WAY          equ     80                      ;    1 against the clock or −1 with it,
CU_ROUND        equ     88                      ;    and how long all of its circle is
CU_SIZE         equ     96

AT_LINES        equ     1                       ; at_lines, what item_at finds: lines that may be changed,
AT_SHOWN        equ     2                       ; … that are shown, …
AT_ROUND        equ     3                       ; … circles and arcs, …
AT_STRAIGHT     equ     4                       ; … lines and rectangles (0: all that may be chosen)

; ── Curves ───────────────────────────────────────────────────────────────────

; Item A0 (of a rectangle its side D0, 0 to 3) as the curve A1 → Z set if it is one
curve_of:
        movem.l d0-d4/a0,-(sp)
        clr.l   CU_KIND(a1)
        move.l  d0,d4
        cmp.b   #T_ARC,IT_TYPE(a0)
        beq     .arc
        bhi     .no
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq     .circle
        movem.l IT_X1(a0),d0-d3
        cmp.b   #T_RECT,IT_TYPE(a0)
        bne.s   .line
        tst.l   d4                              ; round it: along, up, back, down
        bne.s   .second
        move.l  d1,d3
        bra.s   .line
.second:
        cmp.l   #2,d4
        beq.s   .third
        bhi.s   .fourth
        move.l  d2,d0
        bra.s   .line
.third: exg     d0,d2
        move.l  d3,d1
        bra.s   .line
.fourth:
        exg     d1,d3
        move.l  d0,d2
.line:  fmove.l d0,fp0
        fmove.d fp0,CU_SX(a1)
        fmove.l d1,fp1
        fmove.d fp1,CU_SY(a1)
        fmove.l d2,fp2
        fmove.d fp2,CU_EX(a1)
        fmove.l d3,fp3
        fmove.d fp3,CU_EY(a1)
        fsub.x  fp0,fp2
        fsub.x  fp1,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fmove.x fp3,fp5
        fmul.x  fp5,fp5
        fadd.x  fp5,fp4
        fsqrt.x fp4,fp4
        fcmp.d  one,fp4
        fblt    .no
        fmove.d fp4,CU_LEN(a1)
        fdiv.x  fp4,fp2
        fmove.d fp2,CU_X(a1)
        fdiv.x  fp4,fp3
        fmove.d fp3,CU_Y(a1)
        bra     .yes
.arc:   bsr     arc_of
        beq.s   .bent
        movem.l IT_X1(a0),d0-d3                 ; (its three points in a line)
        bra     .line
.bent:  move.l  #1,CU_KIND(a1)
        fmove.d aw_cx,fp0
        fmove.d fp0,CU_X(a1)
        fmove.d aw_cy,fp0
        fmove.d fp0,CU_Y(a1)
        fmove.d aw_r,fp0
        fmove.d fp0,CU_R(a1)
        fmove.d ar_a0,fp0
        fmove.d fp0,CU_A0(a1)
        fmove.d one,fp1
        fmove.d ar_span,fp0
        ftst.x  fp0
        fbge    .against
        fneg.x  fp0,fp0
        fneg.x  fp1,fp1
.against:
        fmove.d fp1,CU_WAY(a1)
        fmul.d  aw_r,fp0
        fmove.d fp0,CU_LEN(a1)
        fmove.l IT_X1(a0),fp0
        fmove.d fp0,CU_SX(a1)
        fmove.l IT_Y1(a0),fp0
        fmove.d fp0,CU_SY(a1)
        fmove.l IT_X2(a0),fp0
        fmove.d fp0,CU_EX(a1)
        fmove.l IT_Y2(a0),fp0
        fmove.d fp0,CU_EY(a1)
        bra.s   .whole
.circle:
        move.l  #2,CU_KIND(a1)
        fmove.l IT_X1(a0),fp0
        fmove.d fp0,CU_X(a1)
        fmove.l IT_X2(a0),fp1
        fmove.d fp1,CU_R(a1)
        fadd.x  fp1,fp0
        fmove.d fp0,CU_SX(a1)
        fmove.d fp0,CU_EX(a1)
        fmove.l IT_Y1(a0),fp0
        fmove.d fp0,CU_Y(a1)
        fmove.d fp0,CU_SY(a1)
        fmove.d fp0,CU_EY(a1)
        fmove.d zero,fp0
        fmove.d fp0,CU_A0(a1)
        fmove.d one,fp0
        fmove.d fp0,CU_WAY(a1)
        fmul.d  two_pi,fp1
        fmove.d fp1,CU_LEN(a1)
.whole: fmove.d CU_R(a1),fp1
        fmul.d  two_pi,fp1
        fmove.d fp1,CU_ROUND(a1)
.yes:   movem.l (sp)+,d0-d4/a0
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d4/a0
        move.w  #0,ccr
        rts

; How far along curve A1 the place FP0, FP1 is (or the one nearest it on its line, which goes on
; before and after it, or on its circle, 0 to CU_ROUND) → FP0
curve_along:
        tst.l   CU_KIND(a1)
        bne.s   .round
        fsub.d  CU_SX(a1),fp0
        fsub.d  CU_SY(a1),fp1
        fmul.d  CU_X(a1),fp0
        fmul.d  CU_Y(a1),fp1
        fadd.x  fp1,fp0
        rts
.round: fmove.x fp0,fp4
        fsub.d  CU_X(a1),fp4
        fmove.x fp1,fp0
        fsub.d  CU_Y(a1),fp0
        fmove.x fp4,fp1
        bsr     atan2
        fsub.d  CU_A0(a1),fp0
        fmul.d  CU_WAY(a1),fp0
.low:   ftst.x  fp0
        fbge    .high
        fadd.d  two_pi,fp0
        bra.s   .low
.high:  fcmp.d  two_pi,fp0
        fblt    .in
        fsub.d  two_pi,fp0
        bra.s   .high
.in:    fmul.d  CU_R(a1),fp0
        rts

; The place FP0 along curve A1 → FP0, FP1
curve_place:
        tst.l   CU_KIND(a1)
        bne.s   .round
        fmove.x fp0,fp1
        fmul.d  CU_X(a1),fp0
        fadd.d  CU_SX(a1),fp0
        fmul.d  CU_Y(a1),fp1
        fadd.d  CU_SY(a1),fp1
        rts
.round: fdiv.d  CU_R(a1),fp0
        fmul.d  CU_WAY(a1),fp0
        fadd.d  CU_A0(a1),fp0
        fsin.x  fp0,fp1
        fcos.x  fp0,fp2
        fmove.x fp2,fp0
        fmul.d  CU_R(a1),fp0
        fadd.d  CU_X(a1),fp0
        fmul.d  CU_R(a1),fp1
        fadd.d  CU_Y(a1),fp1
        rts

; FP0 no further than curve A1's own ends
curve_within:
        ftst.x  fp0
        fbge    .begun
        fmove.d zero,fp0
.begun: fcmp.d  CU_LEN(a1),fp0
        fble    .in
        tst.l   CU_KIND(a1)
        beq.s   .end
        fmove.d CU_LEN(a1),fp1                  ; (an arc: to the end that is nearer round its circle)
        fadd.d  CU_ROUND(a1),fp1
        fmul.d  half,fp1
        fcmp.x  fp1,fp0
        fble    .end
        fmove.d zero,fp0
        rts
.end:   fmove.d CU_LEN(a1),fp0
.in:    rts

; Which side of rectangle A0 the pointer is nearest → D0 (0 if A0 is something else)
side_at:
        movem.l d1-d3/a1,-(sp)
        moveq   #0,d3
        cmp.b   #T_RECT,IT_TYPE(a0)
        bne.s   .done
        fmove.d c_huge,fp0
        fmove.d fp0,cu_best
        moveq   #0,d1
        lea     cu_it,a1
.side:  move.l  d1,d0
        bsr     curve_of
        bne.s   .next
        fmove.l raw_x,fp0
        fmove.l raw_y,fp1
        bsr     curve_along
        bsr     curve_within
        bsr     curve_place
        fsub.l  raw_x,fp0
        fmul.x  fp0,fp0
        fsub.l  raw_y,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.d  cu_best,fp0
        fbge    .next
        fmove.d fp0,cu_best
        move.l  d1,d3
.next:  addq.l  #1,d1
        cmp.l   #4,d1
        blo.s   .side
.done:  move.l  d3,d0
        movem.l (sp)+,d1-d3/a1
        rts

; Where the lines the curves A2 and A3 are parts of meet → FP0, FP1, Z set; Z clear if they do not
lines_meet:
        fmove.d CU_X(a2),fp2
        fmul.d  CU_Y(a3),fp2
        fmove.d CU_Y(a2),fp3
        fmul.d  CU_X(a3),fp3
        fsub.x  fp3,fp2                         ; the one's way × the other's: 0 side by side
        fabs.x  fp2,fp3
        fcmp.d  c_parallel,fp3
        fble    .no
        fmove.d CU_SX(a3),fp0                   ; from the one's beginning to the other's
        fsub.d  CU_SX(a2),fp0
        fmul.d  CU_Y(a3),fp0
        fmove.d CU_SY(a3),fp1
        fsub.d  CU_SY(a2),fp1
        fmul.d  CU_X(a3),fp1
        fsub.x  fp1,fp0
        fdiv.x  fp2,fp0
        fmove.x fp0,fp1
        fmul.d  CU_X(a2),fp0
        fadd.d  CU_SX(a2),fp0
        fmul.d  CU_Y(a2),fp1
        fadd.d  CU_SY(a2),fp1
        fabs.x  fp0,fp2                         ; (kilometres away: no)
        fcmp.d  c_far,fp2
        fbgt    .no
        fabs.x  fp1,fp2
        fcmp.d  c_far,fp2
        fbgt    .no
        cmp.w   d0,d0
        rts
.no:    move.w  #0,ccr
        rts

; ── Where others meet it ─────────────────────────────────────────────────────

; Every place where another item that is shown meets the line or the circle that cu_it is a part of,
; given to cut_at
cut_each:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  cmp.l   cu_item,a0
        beq.s   .not
        bsr     shown
        beq.s   .not
        moveq   #0,d7
        cmp.b   #T_RECT,IT_TYPE(a0)
        bne.s   .side
        moveq   #3,d7
.side:  move.l  d7,d0
        lea     cu_other,a1
        bsr     curve_of
        bne.s   .none
        bsr.s   cut_meet
.none:  dbf     d7,.side
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        movem.l (sp)+,d0-d7/a0-a4
        rts

cut_meet:
        lea     cu_it,a2
        lea     cu_other,a3
        tst.l   CU_KIND(a2)
        bne.s   .round
        tst.l   CU_KIND(a3)
        bne.s   .foot
        bsr     lines_meet
        beq     cut_at
        rts
.round: tst.l   CU_KIND(a3)
        bne     .circles
        exg     a2,a3
        ; the line A2 and the circle A3: the place on the line nearest its centre, and as far to each
        ; side of that as the circle goes
.foot:  fmove.d CU_X(a3),fp0
        fsub.d  CU_SX(a2),fp0
        fmul.d  CU_X(a2),fp0
        fmove.d CU_Y(a3),fp1
        fsub.d  CU_SY(a2),fp1
        fmul.d  CU_Y(a2),fp1
        fadd.x  fp1,fp0
        fmove.x fp0,fp1
        fmul.d  CU_X(a2),fp0
        fadd.d  CU_SX(a2),fp0
        fmove.d fp0,mt_x
        fmul.d  CU_Y(a2),fp1
        fadd.d  CU_SY(a2),fp1
        fmove.d fp1,mt_y
        fsub.d  CU_X(a3),fp0
        fmul.x  fp0,fp0
        fsub.d  CU_Y(a3),fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0                         ; FP0 how far from the centre, squared
        fsqrt.x fp0,fp1
        fsub.d  CU_R(a3),fp1
        fabs.x  fp1,fp2
        fcmp.d  c_touch,fp2                     ; it only touches it
        fble    .once
        ftst.x  fp1
        fbgt    .none
        fmove.d CU_R(a3),fp1
        fmul.x  fp1,fp1
        fsub.x  fp0,fp1
        fsqrt.x fp1,fp1
        fmove.x fp1,fp2
        fmul.d  CU_X(a2),fp1
        fmove.d fp1,mt_dx
        fmul.d  CU_Y(a2),fp2
        fmove.d fp2,mt_dy
.both:  fmove.d mt_x,fp0
        fadd.d  mt_dx,fp0
        fmove.d mt_y,fp1
        fadd.d  mt_dy,fp1
        bsr     cut_at
        fmove.d mt_x,fp0
        fsub.d  mt_dx,fp0
        fmove.d mt_y,fp1
        fsub.d  mt_dy,fp1
        bra     cut_at
.once:  fmove.d mt_x,fp0
        fmove.d mt_y,fp1
        bra     cut_at
.none:  rts
.circles:
        fmove.d CU_X(a3),fp0                    ; FP0, FP1 from the one centre to the other, FP2 how far
        fsub.d  CU_X(a2),fp0
        fmove.d CU_Y(a3),fp1
        fsub.d  CU_Y(a2),fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.d  one,fp2                         ; (the same centre)
        fblt    .none
        fdiv.x  fp2,fp0
        fdiv.x  fp2,fp1
        fmove.d CU_R(a2),fp3                    ; FP3 how far along that where they meet
        fmove.x fp3,fp4
        fadd.d  CU_R(a3),fp4
        fsub.x  fp2,fp4
        fabs.x  fp4,fp5
        fcmp.d  c_touch,fp5                     ; one beside the other, touching it
        fble    .touch
        ftst.x  fp4
        fblt    .none
        fmove.x fp3,fp4
        fsub.d  CU_R(a3),fp4
        fabs.x  fp4,fp5
        fsub.x  fp2,fp5
        fabs.x  fp5,fp6
        fcmp.d  c_touch,fp6                     ; one inside the other, touching it
        fbgt    .apart
        ftst.x  fp4
        fbge    .touch
        fneg.x  fp3,fp3
        bra.s   .touch
.apart: ftst.x  fp5
        fbgt    .none
        fmove.x fp3,fp4                         ; (D² + r² − s²) / 2D
        fmul.x  fp4,fp4
        fmove.x fp4,fp6                         ; (FP6 = r²)
        fmove.x fp2,fp5
        fmul.x  fp5,fp5
        fadd.x  fp5,fp4
        fmove.d CU_R(a3),fp5
        fmul.x  fp5,fp5
        fsub.x  fp5,fp4
        fadd.x  fp2,fp2
        fdiv.x  fp2,fp4
        fmove.x fp4,fp3
        fmul.x  fp4,fp4                         ; and to each side √(r² − that²)
        fsub.x  fp4,fp6
        ftst.x  fp6
        fblt    .none
        fsqrt.x fp6,fp6
        fmove.x fp6,fp5
        fmul.x  fp1,fp5
        fneg.x  fp5,fp5
        fmove.d fp5,mt_dx
        fmul.x  fp0,fp6
        fmove.d fp6,mt_dy
        bsr.s   .there
        bra     .both
.touch: bsr.s   .there
        bra     .once
.there: fmul.x  fp3,fp0
        fadd.d  CU_X(a2),fp0
        fmove.d fp0,mt_x
        fmul.x  fp3,fp1
        fadd.d  CU_Y(a2),fp1
        fmove.d fp1,mt_y
        rts

; The place FP0, FP1, where cu_other's line or circle meets cu_it's: if it is on cu_other itself, is it
; the nearest yet to the pointer's place cu_u, before (cu_lo) or after it (cu_hi)? With cu_longer: the
; nearest past the end cu_end. An end of cu_other as near as a rounding away is the place itself, so
; that lines cut by each other end in the same point
cut_at: fmove.d fp0,cu_px
        fmove.d fp1,cu_py
        lea     cu_other,a1
        cmp.l   #2,CU_KIND(a1)
        beq     .on
        bsr     curve_along
        tst.l   CU_KIND(a1)
        beq.s   .along
        fmove.d CU_ROUND(a1),fp1                ; (just before an arc's beginning)
        fsub.d  c_meet,fp1
        fcmp.x  fp1,fp0
        fblt    .along
        fsub.d  CU_ROUND(a1),fp0
.along: fabs.x  fp0,fp1
        fcmp.d  c_meet,fp1
        fbgt    .notfirst
        fmove.d CU_SX(a1),fp0
        fmove.d fp0,cu_px
        fmove.d CU_SY(a1),fp0
        fmove.d fp0,cu_py
        bra.s   .on
.notfirst:
        ftst.x  fp0
        fblt    .out
        fsub.d  CU_LEN(a1),fp0
        fabs.x  fp0,fp1
        fcmp.d  c_meet,fp1
        fbgt    .notlast
        fmove.d CU_EX(a1),fp0
        fmove.d fp0,cu_px
        fmove.d CU_EY(a1),fp0
        fmove.d fp0,cu_py
        bra.s   .on
.notlast:
        ftst.x  fp0
        fbgt    .out
.on:    lea     cu_it,a1
        fmove.d cu_px,fp0
        fmove.d cu_py,fp1
        bsr     curve_along
        tst.w   cu_longer
        bne     .longer
        cmp.l   #2,CU_KIND(a1)
        beq     .circle
        fcmp.d  c_meet,fp0                      ; (at an end of its own: not a cut)
        fble    .out
        fmove.d CU_LEN(a1),fp1
        fsub.d  c_meet,fp1
        fcmp.x  fp1,fp0
        fbge    .out
        fcmp.d  cu_u,fp0
        fbgt    .after
.before:
        fcmp.d  cu_lo,fp0
        fble    .out
        fmove.d fp0,cu_lo
        fmove.d cu_px,fp0
        fmove.d fp0,cu_lx
        fmove.d cu_py,fp0
        fmove.d fp0,cu_ly
        move.w  #1,cu_lo_cut
.out:   rts
.after: fcmp.d  cu_hi,fp0
        fbge    .out
        fmove.d fp0,cu_hi
        fmove.d cu_px,fp0
        fmove.d fp0,cu_hx
        fmove.d cu_py,fp0
        fmove.d fp0,cu_hy
        move.w  #1,cu_hi_cut
        rts
.circle:
        fmove.d fp0,cu_at                       ; on a circle each is both before it and after it
        fcmp.d  cu_u,fp0
        fble    .back
        fsub.d  CU_ROUND(a1),fp0
.back:  bsr     .before
        fmove.d cu_at,fp0
        fcmp.d  cu_u,fp0
        fbgt    .after
        fadd.d  CU_ROUND(a1),fp0
        bra.s   .after
.longer:
        fmove.d CU_LEN(a1),fp1
        fadd.d  c_meet,fp1
        tst.l   CU_KIND(a1)
        bne.s   .round
        tst.w   cu_end
        beq.s   .front
        fcmp.x  fp1,fp0
        fbgt    .after
        rts
.front: fadd.d  c_meet,fp0
        ftst.x  fp0
        fbge    .out
        fsub.d  c_meet,fp0
        bra     .before
.round: fcmp.x  fp1,fp0                         ; round what is left of an arc's circle
        fble    .out
        fmove.d CU_ROUND(a1),fp1
        fsub.d  c_meet,fp1
        fcmp.x  fp1,fp0
        fbge    .out
        tst.w   cu_end
        bne     .after
        fsub.d  CU_ROUND(a1),fp0
        bra     .before

; ── Trim ─────────────────────────────────────────────────────────────────────

; What a press here would do → cu_does: 0 nothing (cu_why says why), 1 take away the part of cu_item
; from cu_lo to cu_hi, 2 (Shift) make it so much longer. cu_lo_cut, cu_hi_cut: 0 is its own end there
trim_find:
        movem.l d0-d7/a0-a3,-(sp)
        clr.l   cu_does
        move.l  #txt_noline,cu_why
        move.w  #AT_LINES,at_lines
        bsr     item_at
        beq     .none
        move.l  a0,cu_item
        bsr     side_at
        move.l  d0,cu_side
        lea     cu_it,a1
        bsr     curve_of
        bne     .none
        fmove.l raw_x,fp0
        fmove.l raw_y,fp1
        bsr     curve_along
        bsr     curve_within
        fmove.d fp0,cu_u
        clr.w   cu_lo_cut
        clr.w   cu_hi_cut
        clr.w   cu_longer
        fmove.d zero,fp0                        ; as if nothing crossed it: from end to end
        fmove.d fp0,cu_lo
        fmove.d CU_LEN(a1),fp0
        fmove.d fp0,cu_hi
        fmove.d CU_SX(a1),fp0
        fmove.d fp0,cu_lx
        fmove.d CU_SY(a1),fp0
        fmove.d fp0,cu_ly
        fmove.d CU_EX(a1),fp0
        fmove.d fp0,cu_hx
        fmove.d CU_EY(a1),fp0
        fmove.d fp0,cu_hy
        btst    #0,INP+INP_MODS+1
        bne     .longer
        cmp.l   #2,CU_KIND(a1)
        bne.s   .cut
        fmove.d c_huge,fp0
        fmove.d fp0,cu_hi
        fneg.x  fp0,fp0
        fmove.d fp0,cu_lo
.cut:   bsr     cut_each
        move.l  #1,cu_does
        cmp.l   #2,cu_it+CU_KIND                ; a circle crossed in one place only: all of it
        bne     .done
        tst.w   cu_lo_cut
        beq     .done
        fmove.d cu_hi,fp0
        fsub.d  cu_lo,fp0
        fadd.d  c_meet,fp0
        fcmp.d  cu_it+CU_ROUND,fp0
        fblt    .done
        clr.w   cu_lo_cut
        clr.w   cu_hi_cut
        bra     .done
.longer:
        move.l  #txt_notlonger,cu_why
        cmp.l   #2,CU_KIND(a1)
        beq     .none
        cmp.b   #T_RECT,IT_TYPE(a0)
        beq     .none
        move.l  #txt_nomeet,cu_why
        move.w  #1,cu_longer
        clr.w   cu_end                          ; the end the pointer is nearer
        fmove.d cu_u,fp0
        fadd.x  fp0,fp0
        fcmp.d  CU_LEN(a1),fp0
        fblt    .first
        move.w  #1,cu_end
        fmove.d c_huge,fp0
        fmove.d fp0,cu_hi
        bsr     cut_each
        tst.w   cu_hi_cut
        beq     .none
        lea     cu_it,a1
        fmove.d CU_LEN(a1),fp0                  ; (what is new: from its end)
        fmove.d fp0,cu_lo
        fmove.d CU_EX(a1),fp0
        fmove.d fp0,cu_lx
        fmove.d CU_EY(a1),fp0
        fmove.d fp0,cu_ly
        bra.s   .grown
.first: fmove.d c_huge,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,cu_lo
        bsr     cut_each
        tst.w   cu_lo_cut
        beq.s   .none
        lea     cu_it,a1
        fmove.d zero,fp0
        fmove.d fp0,cu_hi
        fmove.d CU_SX(a1),fp0
        fmove.d fp0,cu_hx
        fmove.d CU_SY(a1),fp0
        fmove.d fp0,cu_hy
.grown: move.l  #2,cu_does
.done:
.none:  clr.w   at_lines
        movem.l (sp)+,d0-d7/a0-a3
        rts

; Item A0, which is as the one cu_it is, made the part of it from FP0 = cu_f to cu_t along it, its ends
; at D0, D1 and D2, D3
piece:  movem.l d0-d7/a0-a1,-(sp)
        movem.l d0-d3,IT_X1(a0)
        tst.l   cu_it+CU_KIND
        bne.s   .round
        move.b  #T_LINE,IT_TYPE(a0)
        clr.l   IT_X3(a0)
        clr.l   IT_Y3(a0)
        bra     .done
.round: move.b  #T_ARC,IT_TYPE(a0)
        fmove.d c_huge,fp0
        fmove.d fp0,cu_best
        moveq   #0,d7
        bsr     .through                        ; an arc goes through a point near its middle: of a few
        move.l  d0,d4                           ;   there the one whose rounding changes its circle least
        move.l  d1,d5
        moveq   #-16,d7
.try:   bsr.s   .through
        movem.l d0-d1,IT_X3(a0)
        bsr     arc_of
        bne.s   .next
        lea     cu_it,a1
        fmove.d aw_r,fp0
        fsub.d  CU_R(a1),fp0
        fabs.x  fp0,fp0
        fmove.d aw_cx,fp1
        fsub.d  CU_X(a1),fp1
        fabs.x  fp1,fp1
        fadd.x  fp1,fp0
        fmove.d aw_cy,fp1
        fsub.d  CU_Y(a1),fp1
        fabs.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.d  cu_best,fp0
        fbge    .next
        fmove.d fp0,cu_best
        move.l  d0,d4
        move.l  d1,d5
.next:  addq.l  #1,d7
        cmp.l   #16,d7
        ble.s   .try
        movem.l d4-d5,IT_X3(a0)
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
; The place D7 (−16 to 16) 66ths of it from its middle → D0, D1
.through:
        fmove.l d7,fp1
        fdiv.d  c_tries,fp1
        fadd.d  half,fp1
        fmove.d cu_t,fp0
        fsub.d  cu_f,fp0
        fmul.x  fp1,fp0
        fadd.d  cu_f,fp0
        lea     cu_it,a1
        bsr     curve_place
        fmove.l fp0,d0
        fmove.l fp1,d1
        rts

; The part's two ends as they are kept: cu_lo → D0, D1, cu_hi → D2, D3
lo_there:
        fmove.d cu_lx,fp0
        fmove.l fp0,d0
        fmove.d cu_ly,fp0
        fmove.l fp0,d1
        rts
hi_there:
        fmove.d cu_hx,fp0
        fmove.l fp0,d2
        fmove.d cu_hy,fp0
        fmove.l fp0,d3
        rts

; ghost: the part trim_find found → Z clear if it found one
trim_ghost:
        movem.l d0-d3/a0-a2,-(sp)
        bsr     trim_find
        tst.l   cu_does
        beq.s   .none
        move.l  cu_item,a0
        lea     ghost,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        lea     ghost,a0
        clr.w   IT_CHOSEN(a0)
        cmp.l   #2,cu_it+CU_KIND                ; (a circle that nothing cuts: as it is)
        bne.s   .part
        tst.w   cu_lo_cut
        beq.s   .some
.part:  fmove.d cu_lo,fp0
        fmove.d fp0,cu_f
        fmove.d cu_hi,fp0
        fmove.d fp0,cu_t
        bsr     lo_there
        bsr     hi_there
        bsr     piece
.some:  movem.l (sp)+,d0-d3/a0-a2
        move.w  #0,ccr
        rts
.none:  movem.l (sp)+,d0-d3/a0-a2
        cmp.w   d0,d0
        rts

; Pressed with Trim
cut_here:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     trim_find
        tst.l   cu_does
        beq     .nothing
        move.l  count,d0
        addq.l  #4,d0
        cmp.l   #ITEMS_MAX,d0
        bhi     .full
        move.l  cu_item,a2
        bsr     unhatch
        cmp.l   #2,cu_does
        beq     .longer
        cmp.b   #T_RECT,IT_TYPE(a2)             ; a rectangle: its other sides lines of their own
        bne.s   .shape
        moveq   #3,d7
.side:  cmp.l   cu_side,d7
        beq.s   .sided
        move.l  d7,d0
        move.l  a2,a0
        lea     cu_other,a1
        bsr     curve_of
        bne.s   .sided
        move.l  a1,a3
        bsr     item_after
        move.l  a1,a0
        bsr     .as_line
.sided: dbf     d7,.side
.shape: cmp.l   #2,cu_it+CU_KIND
        beq     .circle
        tst.w   cu_hi_cut
        beq     .nolast
        tst.w   cu_lo_cut
        beq.s   .last
        bsr     item_after                      ; what is after the part: one more
        move.l  a1,a0
        bra.s   .put
.last:  move.l  a2,a0
.put:   fmove.d cu_hi,fp0
        fmove.d fp0,cu_f
        fmove.d cu_it+CU_LEN,fp0
        fmove.d fp0,cu_t
        bsr     hi_there
        move.l  d2,d0
        move.l  d3,d1
        fmove.d cu_it+CU_EX,fp0
        fmove.l fp0,d2
        fmove.d cu_it+CU_EY,fp0
        fmove.l fp0,d3
        bsr     piece
        tst.w   cu_lo_cut
        beq     .done
.first: fmove.d zero,fp0                        ; … and before it
        fmove.d fp0,cu_f
        fmove.d cu_lo,fp0
        fmove.d fp0,cu_t
        bsr     lo_there
        move.l  d0,d2
        move.l  d1,d3
        fmove.d cu_it+CU_SX,fp0
        fmove.l fp0,d0
        fmove.d cu_it+CU_SY,fp0
        fmove.l fp0,d1
        move.l  a2,a0
        bsr     piece
        bra     .done
.nolast:
        tst.w   cu_lo_cut
        bne.s   .first
.gone:  move.l  a2,a0                           ; nothing crosses it: all of it
        lea     IT_SIZE(a2),a1
        subq.l  #1,count
        move.l  count,d0
        lsl.l   #5,d0
        add.l   items,d0
.down:  cmp.l   d0,a0
        bhs     .done
        move.l  (a1)+,(a0)+
        bra.s   .down
.circle:
        tst.w   cu_lo_cut
        beq.s   .gone
        fmove.d cu_hi,fp0                       ; the rest of a circle: an arc, on round it
        fmove.d fp0,cu_f
        fmove.d cu_lo,fp0
        fadd.d  cu_it+CU_ROUND,fp0
        fmove.d fp0,cu_t
        bsr     lo_there
        bsr     hi_there
        exg     d0,d2
        exg     d1,d3
        move.l  a2,a0
        bsr     piece
        bra     .done
.longer:
        move.l  a2,a0
        tst.w   cu_end
        beq.s   .front
        clr.w   cu_lo_cut
        fmove.d cu_hi,fp0                       ; from its beginning to there
        fmove.d fp0,cu_lo
        fmove.d cu_hx,fp0
        fmove.d fp0,cu_lx
        fmove.d cu_hy,fp0
        fmove.d fp0,cu_ly
        bra     .first
.front: fmove.d cu_lo,fp0                       ; from there to its end
        fmove.d fp0,cu_hi
        fmove.d cu_lx,fp0
        fmove.d fp0,cu_hx
        fmove.d cu_ly,fp0
        fmove.d fp0,cu_hy
        clr.w   cu_lo_cut
        bra     .put
.done:  jsr     changed
        bra.s   .out
.full:  move.l  #txt_full,msg
        bra.s   .beep
.nothing:
        move.l  cu_why,msg
.beep:  bsr     beep
.out:   movem.l (sp)+,d0-d7/a0-a3
        rts
; Item A0 a line as the curve A3
.as_line:
        fmove.d CU_SX(a3),fp0
        fmove.l fp0,d0
        fmove.d CU_SY(a3),fp0
        fmove.l fp0,d1
        fmove.d CU_EX(a3),fp0
        fmove.l fp0,d2
        fmove.d CU_EY(a3),fp0
        fmove.l fp0,d3
        movem.l d0-d3,IT_X1(a0)
        clr.l   IT_X3(a0)
        clr.l   IT_Y3(a0)
        move.b  #T_LINE,IT_TYPE(a0)
        rts

; The hatched part item A2 goes round is open now: no longer hatched
unhatch:
        movem.l d0-d1/a0,-(sp)
        tst.b   IT_PATTERN(a2)
        beq.s   .done
        move.b  IT_HATCH(a2),d1
        move.l  items,a0
        move.l  count,d0
        bra.s   .next
.item:  cmp.b   IT_HATCH(a0),d1
        bne.s   .not
        clr.b   IT_HATCH(a0)
        clr.b   IT_PATTERN(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d0
        bpl.s   .item
.done:  movem.l (sp)+,d0-d1/a0
        rts

; ── A line under the pointer taken ───────────────────────────────────────────

; Is it a line the tool takes now, not a place? → Z clear
picking:
        cmp.w   #T_PART,tool
        bhs.s   .no
        cmp.w   #T_ARROW,tool
        beq.s   .no
        cmp.w   #T_TRIM,tool
        beq.s   .yes
        cmp.w   #T_TEXT,tool
        bls.s   .no
        cmp.w   #T_ANGLE,tool                   ; (an angle's two lines)
        beq.s   .two
        tst.w   n
        beq.s   .yes
.no:    cmp.w   d0,d0
        rts
.two:   cmp.w   #2,n
        beq.s   .no
.yes:   move.w  #0,ccr
        rts

; The item under the pointer the tool can take → pick_it a copy of it (of a rectangle, for an angle,
; the side there), Z clear; Z set if there is none
pick:   movem.l d0-d3/a0-a3,-(sp)
        move.w  #AT_SHOWN,at_lines
        cmp.w   #T_PARALLEL,tool
        beq.s   .kind
        move.w  #AT_ROUND,at_lines
        cmp.w   #T_RADIUS,tool
        beq.s   .kind
        move.w  #AT_STRAIGHT,at_lines
.kind:  bsr     item_at
        beq.s   .none
        bsr     side_at
        lea     cu_it,a1
        bsr     curve_of
        bne.s   .none
        lea     pick_it,a2
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a2)+
        dbf     d0,.copy
        cmp.w   #T_ANGLE,tool
        bne.s   .taken
        fmove.d cu_it+CU_SX,fp0
        fmove.l fp0,d0
        fmove.d cu_it+CU_SY,fp0
        fmove.l fp0,d1
        fmove.d cu_it+CU_EX,fp0
        fmove.l fp0,d2
        fmove.d cu_it+CU_EY,fp0
        fmove.l fp0,d3
        lea     pick_it,a2
        movem.l d0-d3,IT_X1(a2)
        move.b  #T_LINE,IT_TYPE(a2)
.taken: clr.w   at_lines
        movem.l (sp)+,d0-d3/a0-a3
        move.w  #0,ccr
        rts
.none:  clr.w   at_lines
        movem.l (sp)+,d0-d3/a0-a3
        cmp.w   d0,d0
        rts

; One of these tools pressed, or let go, at the pointer's place
more_place:
        cmp.w   #T_PART,tool
        beq     place_part
        bhi     keep_part
        movem.l d0-d7/a0-a3,-(sp)
        cmp.w   #T_TRIM,tool
        bne.s   .takes
        bsr     cut_here
        bra     .done
.takes: bsr     picking
        beq.s   .place
        bsr     pick
        beq.s   .noline
        lea     pk_a,a1
        tst.w   n
        beq.s   .keep
        lea     pk_b,a1
.keep:  lea     pick_it,a0
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        cmp.w   #1,n                            ; the second of an angle: does it meet the first?
        bne.s   .one
        bsr     angle_lines
        bne.s   .never
.one:   addq.w  #1,n
        bra.s   .done
.noline:
        move.l  #txt_noline,msg
        cmp.w   #T_RADIUS,tool
        bne.s   .beep
        move.l  #txt_noround2,msg
        bra.s   .beep
.never: move.l  #txt_never,msg
.beep:  bsr     beep
        bra.s   .done
.place: bsr     more_ghost
        beq.s   .beep
        move.l  pl_apart,pl_last
        lea     ghost,a0
        bsr     add_item
        clr.w   n
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Shown over the drawing: what the tool would take, what it has, and what comes of it
more_over:
        cmp.w   #T_PART,tool
        beq     part_over
        bhi     .none
        movem.l d0-d7/a0-a4,-(sp)
        tst.w   inside
        beq.s   .held
        cmp.w   #T_TRIM,tool
        bne.s   .takes
        bsr     trim_ghost
        beq     .done
        lea     ghost,a0
        lea     ramp_mark,a1                    ; what goes in the signs' colour, what comes in blue
        cmp.l   #1,cu_does
        beq.s   .part
        lea     ramp_ghost,a1
.part:  bsr     draw_as
        bra     .done
.takes: bsr     picking
        beq.s   .held
        bsr     pick
        beq.s   .held
        lea     pick_it,a0
        lea     ramp_accent,a1
        bsr     draw_as
.held:  cmp.w   #T_TRIM,tool
        beq.s   .done
        tst.w   n
        beq.s   .done
        lea     pk_a,a0
        lea     ramp_accent,a1
        bsr     draw_as
        cmp.w   #2,n
        bne.s   .ghost
        lea     pk_b,a0
        lea     ramp_accent,a1
        bsr     draw_as
.ghost: bsr     more_ghost
        beq.s   .done
        lea     ghost,a0
        lea     ramp_ghost,a1
        bsr     draw_as
        bsr     tell
.done:  movem.l (sp)+,d0-d7/a0-a4
.none:  rts

; ghost: what a press at the pointer's place would make → Z clear if there is something
more_ghost:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     picking
        bne.s   .none
        lea     ghost,a0
        move.b  tool+1,IT_TYPE(a0)
        move.b  #S_THIN,IT_STYLE(a0)
        clr.w   IT_CHOSEN(a0)
        clr.l   IT_LAYER(a0)
        move.b  cur_layer+1,IT_LAYER(a0)
        cmp.w   #T_RADIUS,tool
        beq.s   .radius
        cmp.w   #T_ANGLE,tool
        beq.s   .angle
        bsr     beside
        bne.s   .none
        bra.s   .some
.radius:
        bsr     radius_ghost
        bne.s   .none
        bra.s   .some
.angle: bsr     angle_ghost
        bne.s   .none
.some:  movem.l (sp)+,d0-d7/a0-a3
        move.w  #0,ccr
        rts
.none:  movem.l (sp)+,d0-d7/a0-a3
        cmp.w   d0,d0
        rts

; ── Parallel ─────────────────────────────────────────────────────────────────

; ghost (A0) beside pk_a, through the pointer's place, or pl_by from it on the pointer's side; as that
; one is, on its layer if that is not locked → Z set if there is one; pl_apart how far from it
beside: move.l  a0,a3
        lea     pk_a,a2
        move.l  a2,a0
        move.l  a3,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        clr.w   IT_CHOSEN(a3)
        clr.b   IT_HATCH(a3)
        clr.b   IT_PATTERN(a3)
        clr.b   IT_GROUP(a3)
        move.l  a3,a0
        bsr     layer_flags_of
        btst    #1,d0
        beq.s   .free
        move.b  cur_layer+1,IT_LAYER(a3)
.free:  cmp.b   #T_RECT,IT_TYPE(a3)
        beq     .rect
        moveq   #0,d0
        lea     cu_it,a1
        bsr     curve_of
        bne     .no
        fmove.l cur_x,fp0
        fmove.l cur_y,fp1
        tst.l   CU_KIND(a1)
        bne.s   .round
        fsub.d  CU_SX(a1),fp0                   ; to the left of its way: over 0
        fmul.d  CU_Y(a1),fp0
        fsub.d  CU_SY(a1),fp1
        fmul.d  CU_X(a1),fp1
        fsub.x  fp0,fp1
        fmove.x fp1,fp0
        bsr     .far
        bne     .no
        fmove.x fp0,fp1
        fmul.d  CU_Y(a1),fp0
        fneg.x  fp0,fp0
        fmul.d  CU_X(a1),fp1
        fmove.x fp0,fp2
        fadd.d  CU_SX(a1),fp2
        fmove.l fp2,d0
        fmove.x fp1,fp2
        fadd.d  CU_SY(a1),fp2
        fmove.l fp2,d1
        fadd.d  CU_EX(a1),fp0
        fmove.l fp0,d2
        fadd.d  CU_EY(a1),fp1
        fmove.l fp1,d3
        movem.l d0-d3,IT_X1(a3)
        bra     .yes
.round: fsub.d  CU_X(a1),fp0                    ; outside it: over 0
        fmul.x  fp0,fp0
        fsub.d  CU_Y(a1),fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fsub.d  CU_R(a1),fp0
        bsr     .far
        bne     .no
        fadd.d  CU_R(a1),fp0
        fcmp.d  one,fp0
        fblt    .no
        cmp.l   #2,CU_KIND(a1)
        bne.s   .arc
        fmove.l fp0,d0
        move.l  d0,IT_X2(a3)
        bra     .yes
.arc:   fmove.x fp0,fp1                         ; as much of the other circle
        fdiv.d  CU_R(a1),fp1
        fmove.d fp0,CU_R(a1)
        fmove.x fp1,fp0
        fmul.d  CU_LEN(a1),fp0
        fmove.d fp0,CU_LEN(a1)
        fmove.d fp0,cu_t
        fmul.d  CU_ROUND(a1),fp1
        fmove.d fp1,CU_ROUND(a1)
        bsr     curve_place
        fmove.l fp0,d2
        fmove.l fp1,d3
        fmove.d zero,fp0
        fmove.d fp0,cu_f
        bsr     curve_place
        fmove.l fp0,d0
        fmove.l fp1,d1
        move.l  a3,a0
        bsr     piece
        bra     .yes
.rect:  movem.l IT_X1(a3),d0-d3                 ; its left, bottom, right and top
        cmp.l   d0,d2
        bge.s   .xs
        exg     d0,d2
.xs:    cmp.l   d1,d3
        bge.s   .ys
        exg     d1,d3
.ys:    move.l  d0,d4                           ; D4 how far outside it (under 0 inside), by the side
        sub.l   cur_x,d4                        ;   that is nearest
        move.l  cur_x,d5
        sub.l   d2,d5
        cmp.l   d4,d5
        ble.s   .side2
        move.l  d5,d4
.side2: move.l  d1,d5
        sub.l   cur_y,d5
        cmp.l   d4,d5
        ble.s   .side3
        move.l  d5,d4
.side3: move.l  cur_y,d5
        sub.l   d3,d5
        cmp.l   d4,d5
        ble.s   .side4
        move.l  d5,d4
.side4: fmove.l d4,fp0
        bsr.s   .far
        bne.s   .no
        fmove.l fp0,d4
        sub.l   d4,d0
        sub.l   d4,d1
        add.l   d4,d2
        add.l   d4,d3
        cmp.l   d0,d2
        ble.s   .no
        cmp.l   d1,d3
        ble.s   .no
        movem.l d0-d3,IT_X1(a3)
.yes:   cmp.w   d0,d0
        rts
.no:    move.w  #0,ccr
        rts
; FP0 how far beside it the pointer is, or pl_by on that side → Z set if that is anything, pl_apart
.far:   move.l  pl_by,d5
        beq.s   .pointed
        fmove.l d5,fp1
        ftst.x  fp0
        fbge    .outside
        fneg.x  fp1,fp1
.outside:
        fmove.x fp1,fp0
.pointed:
        fabs.x  fp0,fp1
        fmove.l fp1,d5
        move.l  d5,pl_apart
        tst.l   d5
        seq     d5
        tst.b   d5
        rts

; Return with Parallel: as far from it as is typed, or as the last one was
enter_beside:
        cmp.w   #1,n
        bne     .not
        move.l  pl_last,d0
        lea     typed,a0
        tst.b   (a0)
        beq.s   .last
        bsr     read_number
        bne.s   .bad
        tst.b   (a0)
        bne.s   .bad
.last:  tst.l   d0
        ble.s   .bad
        clr.b   typed
        move.l  d0,pl_by
        bsr     more_place
        clr.l   pl_by
        jmp     redraw
.not:   clr.w   n
        clr.b   typed
        jmp     redraw
.bad:   clr.b   typed
        jmp     nothing

; ── A radius, a diameter ─────────────────────────────────────────────────────

; Item A0 → D0 the radius it measures, D1 = 1 if it says the diameter: its second point is to the right
; of the centre for a radius, and over it for a diameter
radius_of:
        move.l  IT_X2(a0),d0
        sub.l   IT_X1(a0),d0
        bpl.s   .xok
        neg.l   d0
.xok:   move.l  IT_Y2(a0),d1
        sub.l   IT_Y1(a0),d1
        bpl.s   .yok
        neg.l   d1
.yok:   cmp.l   d0,d1
        bhi.s   .across
        moveq   #0,d1
        rts
.across:
        move.l  d1,d0
        moveq   #1,d1
        rts

; It turned or mirrored with others (A2, if it is one and chosen): its second point beside its centre as
; before. radius_keep before, radius_back after
radius_keep:
        cmp.b   #T_RADIUS,IT_TYPE(a2)
        bne.s   .not
        move.l  IT_X2(a2),rd_keep
        move.l  IT_Y2(a2),rd_keep+4
        move.l  d0,-(sp)
        move.l  IT_X1(a2),d0
        sub.l   d0,rd_keep
        move.l  IT_Y1(a2),d0
        sub.l   d0,rd_keep+4
        move.l  (sp)+,d0
.not:   rts
radius_back:
        cmp.b   #T_RADIUS,IT_TYPE(a2)
        bne.s   .not
        tst.w   IT_CHOSEN(a2)
        beq.s   .not
        move.l  d0,-(sp)
        move.l  rd_keep,d0
        add.l   IT_X1(a2),d0
        move.l  d0,IT_X2(a2)
        move.l  rd_keep+4,d0
        add.l   IT_Y1(a2),d0
        move.l  d0,IT_Y2(a2)
        move.l  (sp)+,d0
.not:   rts

; ghost (A0): what pk_a's circle measures, its number at the pointer's place: a circle its diameter, an
; arc its radius, and with Shift the other way about → Z set if there is one
radius_ghost:
        move.l  a0,a3
        lea     pk_a,a0
        moveq   #0,d0
        lea     cu_it,a1
        bsr     curve_of
        bne.s   .no
        fmove.d CU_X(a1),fp0
        fmove.l fp0,d0
        fmove.d CU_Y(a1),fp0
        fmove.l fp0,d1
        movem.l d0-d1,IT_X1(a3)
        fmove.d CU_R(a1),fp0
        fmove.l fp0,d2
        move.l  CU_KIND(a1),d3                  ; (1 an arc, 2 a circle)
        beq.s   .no
        btst    #0,INP+INP_MODS+1
        beq.s   .as
        eor.w   #3,d3
.as:    cmp.w   #2,d3
        beq.s   .across
        add.l   d2,d0
        bra.s   .put
.across:
        add.l   d2,d1
.put:   movem.l d0-d1,IT_X2(a3)
        move.l  cur_x,IT_X3(a3)
        move.l  cur_y,IT_Y3(a3)
        cmp.w   d0,d0
        rts
.no:    move.w  #0,ccr
        rts

; What radius A0 says after A1: R 25, Ø 50
radius_text:
        movem.l d0-d1/a0,-(sp)
        bsr     radius_of
        tst.l   d1
        beq.s   .half
        add.l   d0,d0
        lea     txt_across,a0
        bsr     append
        bra.s   .put
.half:  move.b  #'R',(a1)+
        move.b  #' ',(a1)+
.put:   bsr     put_mm
        clr.b   (a1)
        movem.l (sp)+,d0-d1/a0
        rts

; Radius A5: from its number to the circle, or right across it, with an arrow where it meets it
walk_radius:
        move.l  a5,a0
        bsr     radius_of
        move.l  d1,d7                           ; D7 = 1 a diameter
        tst.l   d0
        beq     .out
        fmove.l d0,fp0
        fmul.d  v_scale,fp0
        fmove.d fp0,dm_len                      ; (dm_len the radius on the screen)
        move.l  IT_X1(a5),d0
        bsr     to_sx
        fmove.d fp0,dm
        move.l  IT_Y1(a5),d0
        bsr     to_sy
        fmove.d fp0,dm+8
        move.l  IT_X3(a5),d0
        bsr     to_sx
        fmove.d fp0,dm+32
        move.l  IT_Y3(a5),d0
        bsr     to_sy
        fmove.d fp0,dm+40
        fmove.d dm+32,fp0
        fsub.d  dm,fp0
        fmove.d dm+40,fp1
        fsub.d  dm+8,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        moveq   #0,d6                           ; D6 = 1: the number is outside it
        fcmp.d  dm_len,fp2
        fble    .inside
        moveq   #1,d6
.inside:
        bsr     unit
        fmove.d fp0,dm_dx
        fmove.d fp1,dm_dy
        bsr     arrow_size
        clr.w   dm_outside
        fmul.d  dm_len,fp0                      ; dm_a where it meets the circle, dm_b across from it
        fmul.d  dm_len,fp1
        fmove.d dm,fp2
        fadd.x  fp0,fp2
        fmove.d fp2,dm_a
        fmove.d dm+8,fp2
        fadd.x  fp1,fp2
        fmove.d fp2,dm_a+8
        fmove.d dm,fp2
        fsub.x  fp0,fp2
        fmove.d fp2,dm_b
        fmove.d dm+8,fp2
        fsub.x  fp1,fp2
        fmove.d fp2,dm_b+8
        lea     ln,a3
        lea     dm_b,a2                         ; from across, from the centre, or from the circle …
        tst.l   d7
        bne.s   .from
        lea     dm,a2
        tst.l   d6
        beq.s   .from
        lea     dm_a,a2
.from:  bsr     .copy
        lea     dm_a,a2                         ; … to the circle, or to the number outside it
        tst.l   d6
        beq.s   .to
        lea     dm+32,a2
.to:    bsr     .copy
        move.l  em_to,a1
        jsr     (a1)
        tst.w   em_draw
        beq     .out
        move.l  st_half,-(sp)
        move.l  st_half+4,-(sp)
        lea     dm_a,a2
        moveq   #-1,d0                          ; (its body inside, but a radius' from outside)
        tst.l   d7
        bne.s   .body
        tst.l   d6
        beq.s   .body
        moveq   #1,d0
.body:  bsr     dim_arrow
        tst.l   d7
        beq.s   .one
        lea     dm_b,a2
        moveq   #1,d0
        bsr     dim_arrow
.one:   move.l  (sp)+,st_half+4
        move.l  (sp)+,st_half
        move.l  a5,a0
        lea     dm_text,a1
        bsr     radius_text
        fmove.d dm+32,fp0
        fmove.l fp0,d1
        fmove.d dm+40,fp0
        fmove.l fp0,d2
        lea     dm_text,a0
        bsr     number
.out:   rts
.copy:  move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
        rts

; ── An angle ─────────────────────────────────────────────────────────────────

; Where the lines of pk_a and pk_b meet → an_x, an_y, and their ways an_a, an_b; Z clear if they do not
angle_lines:
        movem.l d0-d1/a0-a3,-(sp)
        moveq   #0,d0
        lea     pk_a,a0
        lea     cu_it,a1
        bsr     curve_of
        bne.s   .no
        lea     pk_b,a0
        lea     cu_other,a1
        bsr     curve_of
        bne.s   .no
        lea     cu_it,a2
        lea     cu_other,a3
        bsr     lines_meet
        bne.s   .no
        fmove.l fp0,d0
        move.l  d0,an_x
        fmove.l fp1,d0
        move.l  d0,an_y
        fmove.d CU_X(a2),fp0
        fmove.d fp0,an_a
        fmove.d CU_Y(a2),fp0
        fmove.d fp0,an_a+8
        fmove.d CU_X(a3),fp0
        fmove.d fp0,an_b
        fmove.d CU_Y(a3),fp0
        fmove.d fp0,an_b+8
        movem.l (sp)+,d0-d1/a0-a3
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d1/a0-a3
        move.w  #0,ccr
        rts

; ghost (A0): the angle between the two lines on the side the pointer is, its arc through the pointer's
; place → Z set if there is one
angle_ghost:
        bsr     angle_lines
        bne     .no
        fmove.l cur_x,fp4                       ; FP4, FP5 from where they meet to the pointer
        fsub.l  an_x,fp4
        fmove.l cur_y,fp5
        fsub.l  an_y,fp5
        fmove.d an_a,fp6                        ; FP6 = a × b
        fmul.d  an_b+8,fp6
        fmove.d an_a+8,fp0
        fmul.d  an_b,fp0
        fsub.x  fp0,fp6
        fmove.x fp4,fp0                         ; as far along a: (w × b) / (a × b)
        fmul.d  an_b+8,fp0
        fmove.x fp5,fp1
        fmul.d  an_b,fp1
        fsub.x  fp1,fp0
        fmul.x  fp6,fp0
        fmove.d an_a,fp2                        ; … and along b: (a × w) / (a × b)
        fmul.x  fp5,fp2
        fmove.d an_a+8,fp1
        fmul.x  fp4,fp1
        fsub.x  fp1,fp2
        fmul.x  fp6,fp2
        ftst.x  fp0
        fbge    .along
        fmove.d an_a,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,an_a
        fmove.d an_a+8,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,an_a+8
.along: ftst.x  fp2
        fbge    .up
        fmove.d an_b,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,an_b
        fmove.d an_b+8,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,an_b+8
.up:    fmul.x  fp4,fp4
        fmul.x  fp5,fp5
        fadd.x  fp5,fp4
        fsqrt.x fp4,fp4
        fcmp.d  c_least,fp4
        fblt    .no
        fmove.d fp4,an_r
        bsr.s   angle_put
        cmp.w   d0,d0
        rts
.no:    move.w  #0,ccr
        rts

; Angle A0 made: an_x, an_y where its lines meet, an_a, an_b their ways, an_r how large its arc is, or
; so nearly that the two points rounded to hundredths of a millimetre have its angle as well as can be
angle_put:
        movem.l d0-d7/a1,-(sp)
        move.l  an_x,IT_X1(a0)
        move.l  an_y,IT_Y1(a0)
        fmove.d c_huge,fp0
        fmove.d fp0,cu_best
        moveq   #-16,d7
.try:   fmove.l d7,fp6                          ; two in a hundred more or less
        fdiv.d  c_eight100,fp6
        fadd.d  one,fp6
        fmul.d  an_r,fp6
        lea     an_a,a1
        bsr.s   .leg
        move.l  d0,d2
        move.l  d1,d3
        fmove.x fp0,fp7
        lea     an_b,a1
        bsr.s   .leg
        fsub.x  fp0,fp7
        fabs.x  fp7,fp7
        fcmp.d  cu_best,fp7
        fbge    .next
        fmove.d fp7,cu_best
        movem.l d0-d1,IT_X3(a0)
        movem.l d2-d3,IT_X2(a0)
.next:  addq.l  #1,d7
        cmp.l   #16,d7
        ble.s   .try
        movem.l (sp)+,d0-d7/a1
        rts
; The way A1 so far as FP6 → D0, D1 there, FP0 how far beside it the rounding put it
.leg:   fmove.d (a1),fp0
        fmul.x  fp6,fp0
        fadd.l  an_x,fp0
        fmove.l fp0,d0
        fmove.d 8(a1),fp1
        fmul.x  fp6,fp1
        fadd.l  an_y,fp1
        fmove.l fp1,d1
        fmove.l d1,fp0
        fsub.l  an_y,fp0
        fmul.d  (a1),fp0
        fmove.l d0,fp1
        fsub.l  an_x,fp1
        fmul.d  8(a1),fp1
        fsub.x  fp1,fp0
        rts

; Angle A0's arc's middle → D1, D2; and put through D1, D2: larger or smaller
angle_middle:
        movem.l d0/a0,-(sp)
        bsr     angle_ways
        fmove.d an_a,fp0
        fadd.d  an_b,fp0
        fmove.d an_a+8,fp1
        fadd.d  an_b+8,fp1
        bsr     unit
        fmul.d  an_r,fp0
        fadd.l  an_x,fp0
        fmove.l fp0,d1
        fmul.d  an_r,fp1
        fadd.l  an_y,fp1
        fmove.l fp1,d2
        movem.l (sp)+,d0/a0
        rts
angle_through:
        movem.l d0-d2/a0,-(sp)
        bsr.s   angle_ways
        fmove.l d1,fp0
        fsub.l  an_x,fp0
        fmul.x  fp0,fp0
        fmove.l d2,fp1
        fsub.l  an_y,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fcmp.d  c_least,fp0
        fblt    .small
        fmove.d fp0,an_r
        bsr     angle_put
.small: movem.l (sp)+,d0-d2/a0
        rts
; Angle A0 → an_x, an_y, an_a, an_b, an_r
angle_ways:
        move.l  IT_X1(a0),an_x
        move.l  IT_Y1(a0),an_y
        fmove.l IT_X3(a0),fp0
        fsub.l  IT_X1(a0),fp0
        fmove.l IT_Y3(a0),fp1
        fsub.l  IT_Y1(a0),fp1
        bsr     unit
        fmove.d fp0,an_b
        fmove.d fp1,an_b+8
        fmove.l IT_X2(a0),fp0
        fsub.l  IT_X1(a0),fp0
        fmove.l IT_Y2(a0),fp1
        fsub.l  IT_Y1(a0),fp1
        fmove.x fp0,fp4
        fmul.x  fp4,fp4
        fmove.x fp1,fp5
        fmul.x  fp5,fp5
        fadd.x  fp5,fp4
        fsqrt.x fp4,fp4
        fmove.d fp4,an_r
        bsr     unit
        fmove.d fp0,an_a
        fmove.d fp1,an_a+8
        rts

; From its first line to its other, the shorter way round → FP0 in radians (against the clock over 0)
angle_span:
        fmove.d an_a,fp0
        fmul.d  an_b+8,fp0
        fmove.d an_a+8,fp1
        fmul.d  an_b,fp1
        fsub.x  fp1,fp0
        fmove.d an_a,fp1
        fmul.d  an_b,fp1
        fmove.d an_a+8,fp2
        fmul.d  an_b+8,fp2
        fadd.x  fp2,fp1
        bra     atan2

; What angle A0 says after A1, to a tenth: 45°
angle_text:
        movem.l d0/a0,-(sp)
        bsr     angle_ways
        bsr.s   angle_span
        fabs.x  fp0,fp0
        fmul.d  c_degrees,fp0
        fmove.l fp0,d0
        mulu.l  #10,d0
        bsr     put_hundredths
        lea     txt_degree,a0
        bsr     append
        clr.b   (a1)
        movem.l (sp)+,d0/a0
        rts

; Angle A5: an arc from line to line with its arrows, a thin line along each to a little past it, and
; its number in the middle, or outside if there is no room
walk_angle:
        move.l  a5,a0
        bsr     angle_ways
        fmove.d an_r,fp0
        fmul.d  v_scale,fp0
        fmove.d fp0,ar_r
        fcmp.d  three,fp0                       ; (a speck)
        fblt    .out
        move.l  IT_X1(a5),d0
        bsr     to_sx
        fmove.d fp0,ar_cx
        move.l  IT_Y1(a5),d0
        bsr     to_sy
        fmove.d fp0,ar_cy
        fmove.d an_a,fp1
        fmove.d an_a+8,fp0
        bsr     atan2
        fmove.d fp0,ar_a0
        bsr     angle_span
        fmove.d fp0,ar_span
        bsr     arrow_size
        clr.w   dm_outside
        lea     an_a,a2
        bsr     .leg
        lea     an_b,a2
        bsr     .leg
        bsr     walk_arc
        tst.w   em_draw
        beq     .out
        move.l  st_half,-(sp)
        move.l  st_half+4,-(sp)
        fmove.d dm_arrow,fp0                    ; how far round an arrow goes, inwards, or outwards if it
        fdiv.d  ar_r,fp0                        ;   is too narrow for two
        fmove.d ar_span,fp1
        fabs.x  fp1,fp2
        fmove.x fp0,fp3
        fmul.d  c_short,fp3
        fcmp.x  fp3,fp2
        fbge    .room
        fneg.x  fp0,fp0
.room:  ftst.x  fp1
        fbge    .turn
        fneg.x  fp0,fp0
.turn:  fmove.d fp0,an_turn
        fmove.d ar_a0,fp0
        bsr     .tip
        fmove.d an_turn,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,an_turn
        fmove.d ar_a0,fp0
        fadd.d  ar_span,fp0
        bsr     .tip
        move.l  (sp)+,st_half+4
        move.l  (sp)+,st_half
        move.l  a5,a0
        lea     dm_text,a1
        bsr     angle_text
        fmove.d ar_span,fp0                     ; room for its number? A dozen millimetres, 40 pixels
        fabs.x  fp0,fp0
        fmul.d  ar_r,fp0
        fmove.d v_ppm,fp1
        fmul.d  c_dozen,fp1
        fcmp.d  c_forty,fp1
        fbge    .needs
        fmove.d c_forty,fp1
.needs: fmove.d ar_r,fp2
        fcmp.x  fp1,fp0
        fbge    .within
        fmul.d  c_third,fp1                     ; (else past its arc)
        fadd.x  fp1,fp2
.within:
        fmove.d fp2,an_r
        fmove.d ar_span,fp0
        fmul.d  half,fp0
        fadd.d  ar_a0,fp0
        fcos.x  fp0,fp1
        fmul.d  an_r,fp1
        fadd.d  ar_cx,fp1
        fmove.l fp1,d1
        fsin.x  fp0,fp1
        fmul.d  an_r,fp1
        fneg.x  fp1,fp1
        fadd.d  ar_cy,fp1
        fmove.l fp1,d2
        lea     dm_text,a0
        bsr     number
.out:   rts
; A line the way A2 from where they meet to two arrows' thirds past the arc
.leg:   fmove.d dm_arrow,fp2
        fmul.d  c_third,fp2
        fadd.x  fp2,fp2
        fadd.d  ar_r,fp2
        fmove.d ar_cx,fp0
        fmove.d fp0,ln
        fmove.d ar_cy,fp1
        fmove.d fp1,ln+8
        fmove.d (a2),fp3
        fmul.x  fp2,fp3
        fadd.x  fp3,fp0
        fmove.d fp0,ln+16
        fmul.d  8(a2),fp2
        fsub.x  fp2,fp1
        fmove.d fp1,ln+24
        move.l  em_to,a1
        jmp     (a1)
; An arrow with its tip on the arc at the angle FP0, its body along it as far as an_turn
.tip:   lea     dm_a,a2
        bsr.s   .round
        fadd.d  an_turn,fp0
        lea     dm_b,a2
        bsr.s   .round
        fmove.d dm_b,fp0
        fsub.d  dm_a,fp0
        fmove.d dm_b+8,fp1
        fsub.d  dm_a+8,fp1
        bsr     unit
        fmove.d fp0,dm_dx
        fmove.d fp1,dm_dy
        lea     dm_a,a2
        moveq   #1,d0
        bra     dim_arrow
.round: fcos.x  fp0,fp1
        fmul.d  ar_r,fp1
        fadd.d  ar_cx,fp1
        fmove.d fp1,(a2)
        fsin.x  fp0,fp1
        fmul.d  ar_r,fp1
        fneg.x  fp1,fp1
        fadd.d  ar_cy,fp1
        fmove.d fp1,8(a2)
        rts
