; draft_lines.i — what Draft draws with: lines of any width, their edges smoothed, solid or dashed;
; circles, arcs and measures made of them.
;
;   target     A0 = pixels, D1 = bytes a line, D2 = height: where it draws; clip_l, clip_r, clip_t,
;              clip_b the part it may (right and bottom not included)
;   walk       A0 = an item: its lines, one after another in ln (x0, y0, x1, y1, doubles, in pixels of
;              the window), given to the routine em_to: stroke draws them, others measure them
;   style_of   A0 = an item: st_ramp, st_half and st_dash as it is drawn
;
; A place on the drawing is in hundredths of a millimetre, x to the right and y up from the sheet's
; bottom left; on the screen it is v_ox + x · v_scale, v_oy − y · v_scale. The FPU's registers are
; anyone's: what is to last is in memory.

; ── Where it draws ───────────────────────────────────────────────────────────

target: movem.l d0-d2/a0-a1,-(sp)
        lea     rows,a1
        cmp.l   #ROWS_MAX,d2
        ble.s   .fits
        move.l  #ROWS_MAX,d2
.fits:  move.l  a0,d0
        bra.s   .next
.row:   move.l  d0,(a1)+
        add.l   d1,d0
.next:  subq.l  #1,d2
        bpl.s   .row
        movem.l (sp)+,d0-d2/a0-a1
        rts

; How dark each of NovaOS's colours is, against the white of paper: of two lines that meet on a
; pixel the darker one's is kept, so that a corner has no light dot. (The colours before the cube: 0)
make_dark:
        lea     dark,a0
        moveq   #76-1,d0
.none:  clr.b   (a0)+
        dbf     d0,.none
        moveq   #0,d1
.red:   moveq   #0,d2
.green: moveq   #0,d3
.blue:  move.w  #147,d0
        move.w  d1,d4
        mulu.w  #9,d4
        sub.w   d4,d0
        move.w  d2,d4
        mulu.w  #18,d4
        sub.w   d4,d0
        sub.w   d3,d0
        sub.w   d3,d0
        sub.w   d3,d0
        move.b  d0,(a0)+
        addq.w  #1,d3
        cmp.w   #5,d3
        blo.s   .blue
        addq.w  #1,d2
        cmp.w   #6,d2
        blo.s   .green
        addq.w  #1,d1
        cmp.w   #6,d1
        blo.s   .red
        rts

; ── A line ───────────────────────────────────────────────────────────────────

; ln drawn, st_half pixels to each side of it, in st_ramp's colours (17, by how much of a pixel is
; covered; 0 leaves it). st_over = 0: over what is lighter only. Along x or y, whichever is longer,
; a pixel's middle at a time: two lines that follow each other share no column
seg:    tst.w   recording                       ; (a picture is being made of it: draft_picture.i)
        beq.s   .drawn
        jmp     rec_seg
.drawn:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #0,d6                           ; D6 the way along in a point (0 x, 8 y), D7 aside
        moveq   #8,d7
        fmove.d ln+16,fp0
        fsub.d  ln,fp0
        fmove.d ln+24,fp1
        fsub.d  ln+8,fp1
        fabs.x  fp0,fp2
        fabs.x  fp1,fp3
        fcmp.x  fp3,fp2
        fbge    .along
        exg     d6,d7
        fmove.x fp0,fp4
        fmove.x fp1,fp0
        fmove.x fp4,fp1
        fmove.x fp3,fp2
.along: fcmp.d  tiny,fp2
        fble    .out
        fdiv.x  fp0,fp1                         ; FP1 aside for each along
        lea     ln,a0
        lea     ln+16,a1
        ftst.x  fp0
        fbge    .right
        exg     a0,a1
.right: fmove.x fp1,fp4                         ; FP4 half its height in a column
        fmul.x  fp4,fp4
        fadd.d  one,fp4
        fsqrt.x fp4,fp4
        fmul.d  st_half,fp4
        lea     clip_l,a2
        fmove.d (a0,d6.l),fp2                   ; D0 its first column, D1 its last
        fmove.l fp2,d0
        cmp.l   (a2,d6.l),d0
        bge.s   .from
        move.l  (a2,d6.l),d0
.from:  fmove.d (a1,d6.l),fp3
        fmove.l fp3,d1
        cmp.l   4(a2,d6.l),d1
        ble.s   .to
        move.l  4(a2,d6.l),d1
.to:    subq.l  #1,d1
        cmp.l   d0,d1
        blt     .out
        fmove.l d0,fp3                          ; FP3 its middle in the first, FP5 in the last
        fadd.d  half,fp3
        fsub.d  (a0,d6.l),fp3
        fmul.x  fp1,fp3
        fadd.d  (a0,d7.l),fp3
        move.l  d1,d2
        sub.l   d0,d2
        fmove.l d2,fp5
        fmul.x  fp1,fp5
        fadd.x  fp3,fp5
        fmove.l fp3,d2                          ; beside the clip all along: nothing
        fmove.l fp5,d3
        fmove.l fp4,d4
        addq.l  #2,d4
        move.l  d2,d5
        add.l   d4,d5
        cmp.l   (a2,d7.l),d5
        bge.s   .notabove
        move.l  d3,d5
        add.l   d4,d5
        cmp.l   (a2,d7.l),d5
        blt     .out
.notabove:
        sub.l   d4,d2
        sub.l   d4,d3
        cmp.l   4(a2,d7.l),d2
        blt.s   .seen
        cmp.l   4(a2,d7.l),d3
        bge     .out
.seen:  fsub.x  fp4,fp3                         ; in 65536ths: D4 its upper edge, D5 for each column,
        fmul.d  c65536,fp3                      ; D6 its height
        fmove.l fp3,d4
        fmul.d  c65536,fp1
        fmove.l fp1,d5
        fadd.x  fp4,fp4
        fmul.d  c65536,fp4
        move.l  d6,d2
        fmove.l fp4,d6
        move.l  d1,d7
        sub.l   d0,d7
        move.l  d0,a0                           ; A0 the column
        move.l  st_ramp,a2
        lea     rows,a3
        sub.l   a4,a4
        tst.w   st_over
        bne.s   .over
        lea     dark,a4
.over:  tst.l   d2
        bne     .down

.col:   move.l  d4,d3                           ; its rows here: D2 the first, D1 the last
        add.l   d6,d3
        move.l  d4,d2
        swap    d2
        ext.l   d2
        move.l  d3,d1
        swap    d1
        ext.l   d1
        cmp.l   d1,d2
        bne.s   .more
        move.l  d6,d0
        bsr.s   .put
        bra.s   .next
.more:  moveq   #0,d0
        move.w  d4,d0
        neg.l   d0
        add.l   #65536,d0
        bsr.s   .put
.whole: addq.l  #1,d2
        cmp.l   d1,d2
        bge.s   .last
        move.l  #65536,d0
        bsr.s   .put
        bra.s   .whole
.last:  moveq   #0,d0
        move.w  d3,d0
        bsr.s   .put
.next:  add.l   d5,d4
        addq.l  #1,a0
        dbf     d7,.col
        bra     .out
; Pixel A0, row D2, D0 65536ths of it covered
.put:   cmp.l   clip_t,d2
        blt.s   .no
        cmp.l   clip_b,d2
        bge.s   .no
        add.l   #2048,d0
        lsr.l   #8,d0
        lsr.l   #4,d0
        move.b  (a2,d0.l),d0
        beq.s   .no
        move.l  (a3,d2.l*4),a1
        add.l   a0,a1
.dot:   move.l  d1,a5
        move.l  a4,d1
        beq.s   .write
        moveq   #0,d1
        move.b  (a1),d1
        move.b  (a4,d1.l),d1
        cmp.b   (a4,d0.l),d1
        bhs.s   .keep
.write: move.b  d0,(a1)
.keep:  move.l  a5,d1
.no:    rts

; Steeper: the same, a row at a time (A0), D2 its pixels
.down:  move.l  (a3,a0.l*4),a6
.row:   move.l  d4,d3
        add.l   d6,d3
        move.l  d4,d2
        swap    d2
        ext.l   d2
        move.l  d3,d1
        swap    d1
        ext.l   d1
        cmp.l   d1,d2
        bne.s   .more2
        move.l  d6,d0
        bsr.s   .put2
        bra.s   .next2
.more2: moveq   #0,d0
        move.w  d4,d0
        neg.l   d0
        add.l   #65536,d0
        bsr.s   .put2
.whole2:
        addq.l  #1,d2
        cmp.l   d1,d2
        bge.s   .last2
        move.l  #65536,d0
        bsr.s   .put2
        bra.s   .whole2
.last2: moveq   #0,d0
        move.w  d3,d0
        bsr.s   .put2
.next2: add.l   d5,d4
        addq.l  #1,a0
        subq.l  #1,d7
        bpl.s   .down
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts
.put2:  cmp.l   clip_l,d2
        blt.s   .no
        cmp.l   clip_r,d2
        bge.s   .no
        add.l   #2048,d0
        lsr.l   #8,d0
        lsr.l   #4,d0
        move.b  (a2,d0.l),d0
        beq.s   .no
        lea     (a6,d2.l),a1
        bra     .dot

; ln drawn as st_dash says: 0 solid, or four lengths in millimetres of paper, a line and a gap by
; turns; it goes on where the last one stopped (dash_start: from the beginning)
stroke: tst.l   st_dash
        beq     seg
        movem.l d0-d3/a0,-(sp)
        lea     ln,a0
        move.l  (a0)+,dl                        ; (its ends kept: ln is each dash's)
        move.l  (a0)+,dl+4
        move.l  (a0)+,dl+8
        move.l  (a0)+,dl+12
        fmove.d ln+16,fp0
        fsub.d  ln,fp0
        fmove.d ln+24,fp1
        fsub.d  ln+8,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.d  tiny,fp2
        fble    .done
        fmove.d fp2,dl_len
        fdiv.x  fp2,fp0
        fmove.d fp0,dl_ux
        fdiv.x  fp2,fp1
        fmove.d fp1,dl_uy
        fmove.d zero,fp3
        fmove.d fp3,dl_at
.piece: fmove.d dl_len,fp0                      ; the next: what is left of the dash, or of the line
        fsub.d  dl_at,fp0
        fcmp.d  tiny,fp0
        fble    .done
        moveq   #0,d0
        fcmp.d  st_left,fp0
        fble    .rest
        fmove.d st_left,fp0
        moveq   #1,d0
.rest:  fmove.d dl_at,fp1
        fmove.x fp1,fp2
        fadd.x  fp0,fp2
        fmove.d fp2,dl_at
        fmove.d st_left,fp3
        fsub.x  fp0,fp3
        fmove.d fp3,st_left
        btst    #0,st_i+1                       ; (a gap)
        bne.s   .gap
        fmove.x fp1,fp0
        fmul.d  dl_ux,fp0
        fadd.d  dl,fp0
        fmove.d fp0,ln
        fmul.d  dl_uy,fp1
        fadd.d  dl+8,fp1
        fmove.d fp1,ln+8
        fmove.x fp2,fp0
        fmul.d  dl_ux,fp0
        fadd.d  dl,fp0
        fmove.d fp0,ln+16
        fmul.d  dl_uy,fp2
        fadd.d  dl+8,fp2
        fmove.d fp2,ln+24
        bsr     seg
.gap:   tst.l   d0
        beq     .piece
        move.w  st_i,d1
        addq.w  #1,d1
        and.w   #3,d1
        move.w  d1,st_i
        bsr.s   dash_len
        bra     .piece
.done:  movem.l (sp)+,d0-d3/a0
        rts

; st_left: the length of dash st_i, in pixels
dash_start:
        clr.w   st_i
dash_len:
        movem.l d1/a0,-(sp)
        move.l  st_dash,d1
        beq.s   .solid
        move.l  d1,a0
        moveq   #0,d1
        move.w  st_i,d1
        fmove.d (a0,d1.l*8),fp0
        fmul.d  st_unit,fp0
        fmove.d fp0,st_left
.solid: movem.l (sp)+,d1/a0
        rts

; ── Items ────────────────────────────────────────────────────────────────────

; Item A0's lines given to em_to (what it does with D0–D7, A0–A6 is its own business: kept)
walk:   movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a5
        moveq   #0,d0
        move.b  IT_TYPE(a5),d0
        cmp.w   #T_LINE,d0
        beq.s   .line
        cmp.w   #T_RECT,d0
        beq.s   .rect
        cmp.w   #T_CIRCLE,d0
        beq     .circle
        cmp.w   #T_ARC,d0
        beq     .arc
        cmp.w   #T_TEXT,d0
        beq.s   .text
        cmp.w   #T_RADIUS,d0
        beq.s   .radius
        cmp.w   #T_ANGLE,d0
        beq.s   .angle
        cmp.w   #T_ARROW,d0
        beq.s   .arrow
        cmp.w   #T_DIM,d0
        bne.s   .done
        bsr     walk_dim
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.text:  bsr     walk_text
        bra.s   .done
.radius:
        bsr     walk_radius
        bra.s   .done
.angle: bsr     walk_angle
        bra.s   .done
.arrow: jsr     walk_arrow
        bra.s   .done
.line:  movem.l IT_X1(a5),d0-d3
        bsr     world_line
        bra.s   .done
.rect:  movem.l IT_X1(a5),d4-d7                 ; round it, so that dashes go on over a corner
        move.l  d4,d0
        move.l  d5,d1
        move.l  d6,d2
        move.l  d5,d3
        bsr     world_line
        move.l  d6,d0
        move.l  d5,d1
        move.l  d6,d2
        move.l  d7,d3
        bsr     world_line
        move.l  d6,d0
        move.l  d7,d1
        move.l  d4,d2
        move.l  d7,d3
        bsr     world_line
        move.l  d4,d0
        move.l  d7,d1
        move.l  d4,d2
        move.l  d5,d3
        bsr     world_line
        bra.s   .done
.circle:
        move.l  IT_X1(a5),d0
        bsr     to_sx
        fmove.d fp0,ar_cx
        move.l  IT_Y1(a5),d0
        bsr     to_sy
        fmove.d fp0,ar_cy
        fmove.l IT_X2(a5),fp0
        fmul.d  v_scale,fp0
        fmove.d fp0,ar_r
        fmove.d zero,fp0
        fmove.d fp0,ar_a0
        fmove.d two_pi,fp0
        fmove.d fp0,ar_span
        bsr     walk_arc
        bra     .done
.arc:   move.l  a5,a0
        bsr     arc_of
        bne.s   .flat
        bsr     walk_arc
        bra     .done
.flat:  movem.l IT_X1(a5),d0-d3                 ; (its three points in a line)
        bsr     world_line
        bra     .done

; ln from D0, D1 to D2, D3 on the drawing, given to em_to
world_line:
        movem.l d0/a1,-(sp)
        bsr.s   to_sx
        fmove.d fp0,ln
        move.l  d1,d0
        bsr.s   to_sy
        fmove.d fp0,ln+8
        move.l  d2,d0
        bsr.s   to_sx
        fmove.d fp0,ln+16
        move.l  d3,d0
        bsr.s   to_sy
        fmove.d fp0,ln+24
        move.l  em_to,a1
        jsr     (a1)
        movem.l (sp)+,d0/a1
        rts

; D0 on the drawing → FP0 on the screen, along and down
to_sx:  fmove.l d0,fp0
        fmul.d  v_scale,fp0
        fadd.d  v_ox,fp0
        rts
to_sy:  fmove.l d0,fp0
        fmul.d  v_scale,fp0
        fneg.x  fp0,fp0
        fadd.d  v_oy,fp0
        rts

; Arc A0 (its ends and a point it goes through) → ar_cx, ar_cy, ar_r on the screen, ar_a0 its first
; end's angle and ar_span how far round it goes (against the clock > 0), aw_cx, aw_cy, aw_r on the
; drawing; Z clear if the three are in a line
arc_of: movem.l d0/a0,-(sp)
        fmove.l IT_X1(a0),fp0                   ; u = the first end − the point through, v = the other
        fsub.l  IT_X3(a0),fp0
        fmove.l IT_Y1(a0),fp1
        fsub.l  IT_Y3(a0),fp1
        fmove.l IT_X2(a0),fp2
        fsub.l  IT_X3(a0),fp2
        fmove.l IT_Y2(a0),fp3
        fsub.l  IT_Y3(a0),fp3
        fmove.x fp0,fp4                         ; FP4 = u × v: which way it goes, and 0 in a line
        fmul.x  fp3,fp4
        fmove.x fp1,fp5
        fmul.x  fp2,fp5
        fsub.x  fp5,fp4
        fmove.d fp4,ar_way
        fabs.x  fp4,fp5
        fcmp.d  one,fp5
        fblt    .line
        fmove.x fp0,fp5                         ; |u|² and |v|²
        fmul.x  fp5,fp5
        fmove.x fp1,fp6
        fmul.x  fp6,fp6
        fadd.x  fp6,fp5
        fmove.x fp2,fp6
        fmul.x  fp6,fp6
        fmove.x fp3,fp7
        fmul.x  fp7,fp7
        fadd.x  fp7,fp6
        fmul.x  fp5,fp3                         ; the middle from the point through:
        fmul.x  fp6,fp1                         ;   (v.y |u|² − u.y |v|²) / 2w,
        fsub.x  fp1,fp3                         ;   (u.x |v|² − v.x |u|²) / 2w
        fmul.x  fp6,fp0
        fmul.x  fp5,fp2
        fsub.x  fp2,fp0
        fadd.x  fp4,fp4
        fdiv.x  fp4,fp3
        fdiv.x  fp4,fp0
        fmove.x fp3,fp1
        fmul.x  fp1,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fadd.x  fp2,fp1
        fsqrt.x fp1,fp1
        fcmp.d  c_flat,fp1                      ; (so large a circle is a line)
        fbgt    .line
        fmove.d fp1,aw_r
        fadd.l  IT_X3(a0),fp3
        fmove.d fp3,aw_cx
        fadd.l  IT_Y3(a0),fp0
        fmove.d fp0,aw_cy
        fmul.d  v_scale,fp1
        fmove.d fp1,ar_r
        fmul.d  v_scale,fp3
        fadd.d  v_ox,fp3
        fmove.d fp3,ar_cx
        fmul.d  v_scale,fp0
        fneg.x  fp0,fp0
        fadd.d  v_oy,fp0
        fmove.d fp0,ar_cy
        fmove.l IT_X1(a0),fp1                   ; its ends' angles
        fsub.d  aw_cx,fp1
        fmove.l IT_Y1(a0),fp0
        fsub.d  aw_cy,fp0
        bsr.s   atan2
        fmove.d fp0,ar_a0
        fmove.l IT_X2(a0),fp1
        fsub.d  aw_cx,fp1
        fmove.l IT_Y2(a0),fp0
        fsub.d  aw_cy,fp0
        bsr.s   atan2
        fsub.d  ar_a0,fp0
        fmove.d ar_way,fp1                      ; from the first by the point through: against the clock
        fblt    .against                        ; if u × v < 0
        ftst.x  fp0
        fble    .spanned
        fsub.d  two_pi,fp0
        bra.s   .spanned
.against:
        ftst.x  fp0
        fbge    .spanned
        fadd.d  two_pi,fp0
.spanned:
        fmove.d fp0,ar_span
        movem.l (sp)+,d0/a0
        cmp.w   d0,d0
        rts
.line:  movem.l (sp)+,d0/a0
        move.w  #0,ccr
        rts

; The angle of x = FP1, y = FP0 → FP0, −π to π (FP2, FP3 used)
atan2:  fabs.x  fp1,fp2
        fcmp.d  tiny,fp2
        fbge    .slope
        ftst.x  fp0                             ; straight up, or down
        fbge    .up
        fmove.d half_pi,fp0
        fneg.x  fp0,fp0
        rts
.up:    fmove.d half_pi,fp0
        rts
.slope: fmove.x fp0,fp3
        fdiv.x  fp1,fp0
        fatan.x fp0,fp0
        ftst.x  fp1
        fbge    .done
        ftst.x  fp3
        fbge    .left
        fsub.d  pi,fp0
        rts
.left:  fadd.d  pi,fp0
.done:  rts

; ar_…'s arc in lines so short that it is nowhere more than a tenth of a pixel from round
walk_arc:
        cmp.w   #3,recording                    ; (for a DXF: as an arc)
        bne.s   .drawn
        jmp     dw_arced
.drawn:
        movem.l d0-d1/a1,-(sp)
        fmove.d ar_r,fp0
        fcmp.d  half,fp0
        fblt    .out
        fmove.d c_round,fp1                     ; an angle of √(0.8 / r) each
        fdiv.x  fp0,fp1
        fsqrt.x fp1,fp1
        fmove.d ar_span,fp0
        fabs.x  fp0,fp0
        fdiv.x  fp1,fp0
        fmove.l fp0,d1
        addq.l  #4,d1
        cmp.l   #1500,d1
        ble.s   .many
        move.l  #1500,d1
.many:  fmove.d ar_span,fp0
        fmove.l d1,fp1
        fdiv.x  fp1,fp0
        fcos.x  fp0,fp1
        fmove.d fp1,ar_cd
        fsin.x  fp0,fp1
        fmove.d fp1,ar_sd
        fmove.d ar_a0,fp0
        fcos.x  fp0,fp1
        fmul.d  ar_r,fp1
        fmove.d fp1,ar_c
        fsin.x  fp0,fp2
        fmul.d  ar_r,fp2
        fmove.d fp2,ar_s
.each:  fmove.d ar_c,fp1
        fmove.d ar_s,fp2
        fmove.x fp1,fp3
        fadd.d  ar_cx,fp3
        fmove.d fp3,ln
        fmove.d ar_cy,fp3
        fsub.x  fp2,fp3
        fmove.d fp3,ln+8
        fmove.x fp1,fp3                         ; turned on
        fmul.d  ar_cd,fp3
        fmove.x fp2,fp4
        fmul.d  ar_sd,fp4
        fsub.x  fp4,fp3
        fmul.d  ar_cd,fp2
        fmul.d  ar_sd,fp1
        fadd.x  fp1,fp2
        fmove.d fp3,ar_c
        fmove.d fp2,ar_s
        fadd.d  ar_cx,fp3
        fmove.d fp3,ln+16
        fmove.d ar_cy,fp3
        fsub.x  fp2,fp3
        fmove.d fp3,ln+24
        move.l  em_to,a1
        jsr     (a1)
        subq.l  #1,d1
        bne     .each
.out:   movem.l (sp)+,d0-d1/a1
        rts

; ── Measures ─────────────────────────────────────────────────────────────────

; Which way measure A0 goes → D0 = 0 along x, 1 along y, 2 from its one point to the other: by where
; its line is. Above or under the two points it is along x, beside them along y, else straight between
dim_way:
        movem.l d1-d6,-(sp)
        movem.l IT_X1(a0),d1-d6                 ; x1 y1 x2 y2 x3 y3
        cmp.l   d1,d3
        beq.s   .yok
        cmp.l   d2,d4
        beq.s   .xok
        bgt.s   .up                             ; (D2 the lower, D4 the upper; D1 the left, D3 the right)
        exg     d2,d4
.up:    cmp.l   d1,d3
        bgt.s   .right
        exg     d1,d3
.right: cmp.l   d1,d5
        blt.s   .beside
        cmp.l   d3,d5
        bgt.s   .beside
        cmp.l   d2,d6                           ; over or under them, or between them
        blt.s   .xok
        cmp.l   d4,d6
        bgt.s   .xok
        bra.s   .straight
.beside:
        cmp.l   d2,d6
        blt.s   .straight
        cmp.l   d4,d6
        ble.s   .yok
.straight:
        moveq   #2,d0
        bra.s   .done
.xok:   moveq   #0,d0
        bra.s   .done
.yok:   moveq   #1,d0
.done:  movem.l (sp)+,d1-d6
        rts

; What measure A0 says → D0 in hundredths of a millimetre
dim_value:
        movem.l d1-d4,-(sp)
        bsr     dim_way
        movem.l IT_X1(a0),d1-d4
        sub.l   d1,d3
        sub.l   d2,d4
        tst.l   d0
        beq.s   .xok
        cmp.l   #1,d0
        beq.s   .yok
        fmove.l d3,fp0
        fmul.x  fp0,fp0
        fmove.l d4,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d0
        bra.s   .done
.yok:   move.l  d4,d3
.xok:   move.l  d3,d0
        bpl.s   .done
        neg.l   d0
.done:  movem.l (sp)+,d1-d4
        rts

; Measure A5: a line from each point to a little past the measure's own, that with its arrows, and
; (drawn: em_draw) its number in a gap in the middle
walk_dim:
        move.l  a5,a0
        lea     dm,a2                           ; its three points on the screen
        lea     IT_X1(a5),a3
        moveq   #3-1,d7
.point: move.l  (a3)+,d0
        bsr     to_sx
        fmove.d fp0,(a2)+
        move.l  (a3)+,d0
        bsr     to_sy
        fmove.d fp0,(a2)+
        dbf     d7,.point
        bsr     dim_way                         ; its direction (FP0, FP1)
        fmove.d one,fp0
        fmove.d zero,fp1
        tst.l   d0
        beq.s   .way
        fmove.d zero,fp0
        fmove.d one,fp1
        cmp.l   #1,d0
        beq.s   .way
        fmove.d dm+16,fp0
        fsub.d  dm,fp0
        fmove.d dm+24,fp1
        fsub.d  dm+8,fp1
        bsr     unit
.way:   fmove.d fp0,dm_dx
        fmove.d fp1,dm_dy
        ; a paper millimetre and a half free at the point, two past the line; arrows of three
        fmove.d v_ppm,fp2
        fmul.d  c_gap,fp2
        fcmp.d  two,fp2
        fbge    .gapped
        fmove.d two,fp2
.gapped:
        fmove.d fp2,dm_gap
        bsr     arrow_size
        lea     dm,a2                           ; each point's own line, and where it meets the measure's
        lea     dm_a,a3
        bsr     .leg
        lea     dm+16,a2
        lea     dm_b,a3
        bsr     .leg
        fmove.d dm_b,fp0                        ; from the one arrow to the other
        fsub.d  dm_a,fp0
        fmove.d dm_b+8,fp1
        fsub.d  dm_a+8,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fmove.d fp2,dm_len
        fcmp.d  three,fp2                       ; (a speck: nothing)
        fblt    .out
        bsr     unit
        fmove.d fp0,dm_dx
        fmove.d fp1,dm_dy
        clr.w   dm_outside                      ; too short for its arrows: they are outside it
        fmove.d dm_arrow,fp0
        fmul.d  c_short,fp0
        fcmp.d  dm_len,fp0
        fble    .inside
        move.w  #1,dm_outside
.inside:
        lea     dm_a,a2                         ; its line, a little longer then
        lea     ln,a3
        moveq   #-1,d0
        bsr     .end
        lea     dm_b,a2
        moveq   #1,d0
        bsr     .end
        move.l  em_to,a1
        jsr     (a1)
        tst.w   em_draw
        beq     .out
        move.l  st_half,-(sp)
        move.l  st_half+4,-(sp)
        lea     dm_a,a2
        moveq   #1,d0
        bsr     dim_arrow
        lea     dm_b,a2
        moveq   #-1,d0
        bsr     dim_arrow
        move.l  (sp)+,st_half+4
        move.l  (sp)+,st_half
        move.l  a5,a0
        bsr     dim_value
        lea     dm_text,a1
        bsr     put_mm
        clr.b   (a1)
        fmove.d dm_a,fp0
        fadd.d  dm_b,fp0
        fmul.d  half,fp0
        fmove.l fp0,d1
        fmove.d dm_a+8,fp0
        fadd.d  dm_b+8,fp0
        fmul.d  half,fp0
        fmove.l fp0,d2
        lea     dm_text,a0
        bsr     number
.out:   rts

; The line from the point A2 to the measure's, and past it; where they meet in A3
.leg:   fmove.d dm+32,fp0                       ; how far aside the measure is from it: (p3 − p) · n
        fsub.d  (a2),fp0
        fmul.d  dm_dy,fp0
        fneg.x  fp0,fp0
        fmove.d dm+40,fp1
        fsub.d  8(a2),fp1
        fmul.d  dm_dx,fp1
        fadd.x  fp1,fp0
        fmove.d dm_dy,fp1                       ; n = (−dy, dx)
        fneg.x  fp1,fp1
        fmove.d dm_dx,fp2
        fmove.x fp0,fp3
        fmul.x  fp1,fp3
        fadd.d  (a2),fp3
        fmove.d fp3,(a3)
        fmove.x fp0,fp3
        fmul.x  fp2,fp3
        fadd.d  8(a2),fp3
        fmove.d fp3,8(a3)
        fabs.x  fp0,fp3
        fcmp.d  dm_gap,fp3
        fble    .near
        ftst.x  fp0                             ; (n towards it)
        fbge    .towards
        fneg.x  fp1,fp1
        fneg.x  fp2,fp2
.towards:
        fmove.d dm_gap,fp3
        fmove.x fp3,fp4
        fmul.x  fp1,fp4
        fadd.d  (a2),fp4
        fmove.d fp4,ln
        fmove.x fp3,fp4
        fmul.x  fp2,fp4
        fadd.d  8(a2),fp4
        fmove.d fp4,ln+8
        fmul.x  fp3,fp1
        fadd.d  (a3),fp1
        fmove.d fp1,ln+16
        fmul.x  fp3,fp2
        fadd.d  8(a3),fp2
        fmove.d fp2,ln+24
        move.l  em_to,a1
        jsr     (a1)
.near:  rts

; The end A2 of the measure's line into A3 (+): two arrows further out that way (D0 −1 or 1) if they
; are outside
.end:   fmove.d (a2),fp0
        fmove.d 8(a2),fp1
        tst.w   dm_outside
        beq.s   .there
        fmove.d dm_arrow,fp2
        fadd.x  fp2,fp2
        fmul.l  d0,fp2
        fmove.x fp2,fp3
        fmul.d  dm_dx,fp3
        fadd.x  fp3,fp0
        fmul.d  dm_dy,fp2
        fadd.x  fp2,fp1
.there: fmove.d fp0,(a3)+
        fmove.d fp1,(a3)+
        rts

; How long an arrow is → dm_arrow: three millimetres of paper, but to be seen (FP2 used)
arrow_size:
        fmove.d v_ppm,fp2
        fmul.d  three,fp2
        fcmp.d  c_arrow,fp2
        fbge    .arrowed
        fmove.d c_arrow,fp2
.arrowed:
        fmove.d fp2,dm_arrow
        rts

; An arrow at A2, its body towards D0 (1 or −1) along the measure: lines from its tip, side by side
dim_arrow:
        tst.w   dm_outside
        beq.s   .body
        neg.l   d0
.body:  fmove.d dm_arrow,fp0
        fmul.l  d0,fp0
        fmove.x fp0,fp1
        fmul.d  dm_dx,fp1
        fadd.d  (a2),fp1
        fmove.d fp1,dm_tx
        fmul.d  dm_dy,fp0
        fadd.d  8(a2),fp0
        fmove.d fp0,dm_ty
        fmove.d c_thin,fp0
        fmove.d fp0,st_half
        fmove.d dm_arrow,fp0                    ; a sixth of its length to each side (dm_slim)
        fmul.d  dm_slim,fp0
        fmove.d fp0,dm_side
        cmp.w   #3,recording                    ; (for a DXF)
        bne.s   .drawn
        jmp     dw_headed
.drawn:
        fmove.l fp0,d1
        addq.l  #1,d1
        move.l  d1,d2
        neg.l   d2
.ray:   fmove.l d2,fp0
        fmove.l d1,fp1
        fdiv.x  fp1,fp0
        fmul.d  dm_side,fp0
        fmove.x fp0,fp1
        fmul.d  dm_dy,fp1
        fneg.x  fp1,fp1
        fadd.d  dm_tx,fp1
        fmove.d fp1,ln+16
        fmul.d  dm_dx,fp0
        fadd.d  dm_ty,fp0
        fmove.d fp0,ln+24
        move.l  (a2),ln
        move.l  4(a2),ln+4
        move.l  8(a2),ln+8
        move.l  12(a2),ln+12
        bsr     seg
        addq.l  #1,d2
        cmp.l   d1,d2
        ble.s   .ray
        rts

; FP0, FP1 as long as 1 (nothing: along x)
unit:   fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.d  tiny,fp2
        fbgt    .some
        fmove.d one,fp0
        fmove.d zero,fp1
        rts
.some:  fdiv.x  fp2,fp0
        fdiv.x  fp2,fp1
        rts

; The text A0 with its middle at D1, D2, on a ground of its own, in the ramp's darkest colour; near
; enough, and on paper, in letters as large as they are printed
number: cmp.w   #3,recording                    ; (for a DXF: draft_dxfout.i)
        bne.s   .drawn
        jmp     dw_number
.drawn: tst.w   printing
        bne.s   .large
        fmove.d v_ppm,fp0
        fcmp.d  c_near,fp0
        fblt    .small
.large: movem.l d0-d5,-(sp)
        move.l  d1,d5
        move.l  #350,d0
        bsr     word_width
        beq.s   .nofont
        movem.l d1-d2,-(sp)
        move.l  d1,d3                           ; its ground
        add.l   #4,d3
        fmove.d v_ppm,fp0
        fmul.d  c_ground,fp0
        fmove.l fp0,d4
        move.l  d3,d1
        lsr.l   #1,d1
        neg.l   d1
        add.l   d5,d1
        move.l  d4,d0
        lsr.l   #1,d0
        sub.l   d0,d2
        bsr     wipe
        movem.l (sp)+,d1-d2
        fmove.l d5,fp0
        fmove.l d2,fp1
        move.l  #350,d0
        bsr     word
.nofont:
        movem.l (sp)+,d0-d5
        rts
.small: cmp.l   #-1000,d1                       ; (so far away: not seen)
        blt.s   .away
        cmp.l   #-1000,d2
        blt.s   .away
        cmp.l   #4000,d1
        bgt.s   .away
        cmp.l   #4000,d2
        bgt.s   .away
        movem.l d0-d5/a0,-(sp)
        move.l  d1,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,d1
        move.l  d0,d3
        move.l  d0,d4
        lsr.l   #1,d4
        sub.l   d4,d1
        subq.l  #5,d2
        movem.l d1-d3,-(sp)
        subq.l  #2,d1
        subq.l  #1,d2
        addq.l  #4,d3
        moveq   #12,d4
        move.l  #C_PAPER,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d3
        move.l  st_ramp,a0
        moveq   #0,d3
        move.b  16(a0),d3
        lea     dm_text,a0
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d5/a0
.away:  rts

; ── How an item is drawn ─────────────────────────────────────────────────────

; Item A0's ramp, width and dashes; a millimetre of paper is v_ppm pixels, but dashes are seen
style_of:
        movem.l d0-d1/a1,-(sp)
        moveq   #0,d0
        move.b  IT_STYLE(a0),d0
        and.w   #3,d0
        moveq   #0,d1                           ; its layer's colour (a measure on the first: blue)
        move.b  IT_LAYER(a0),d1
        and.w   #LAYERS-1,d1
        cmp.b   #T_DIM,IT_TYPE(a0)
        beq.s   .measure
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bls.s   .layer
        cmp.b   #T_ARROW,IT_TYPE(a0)
        beq.s   .layer
.measure:
        moveq   #S_THIN,d0
        tst.w   d1
        bne.s   .layer
        moveq   #2,d1
.layer: lea     layer_ramps,a1
        tst.w   printing
        beq.s   .ramp
        lea     prn_ramps+17,a1
.ramp:  mulu.w  #17,d1
        add.l   d1,a1
        move.l  a1,st_ramp
.line:  lea     widths,a1                       ; half its width, but at least so many pixels
        fmove.d (a1,d0.l*8),fp0
        fmul.d  v_ppm,fp0
        lea     least,a1
        fcmp.d  (a1,d0.l*8),fp0
        fbge    .wide
        fmove.d (a1,d0.l*8),fp0
.wide:  fmove.d fp0,st_half
        lea     dashes,a1
        move.l  (a1,d0.l*4),st_dash
        fmove.d v_ppm,fp0
        fcmp.d  c_dash,fp0
        fbge    .seen
        fmove.d c_dash,fp0
.seen:  fmove.d fp0,st_unit
        bsr     dash_start
        movem.l (sp)+,d0-d1/a1
        rts

; Item A0 drawn (as it is, or with style_of's ramp changed after: draw_as A1 = the ramp)
draw_item:
        bsr     style_of
        move.l  #stroke,em_to
        move.w  #1,em_draw
        bsr     walk
        clr.w   em_draw
        rts
draw_as:
        bsr     style_of
        move.l  a1,st_ramp
        move.l  #stroke,em_to
        move.w  #1,em_draw
        move.w  #1,st_over
        bsr     walk
        clr.w   st_over
        clr.w   em_draw
        rts
