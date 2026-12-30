; draft_dxfout.i — Draft: the drawing for another CAD program, as a DXF.
;
;   menu_dxf   Save as DXF chosen: where asked
;   save_dxf   A0 = the file → Z set if it was written
;
; It is written as AutoCAD's release 12 had them (AC1009), which nearly every program reads: LINE, CIRCLE, ARC, a
; closed POLYLINE for a rectangle and a TEXT for each line of a text, in millimetres, on Draft's eight layers. A
; measure, a radius, an angle and an arrow are the lines, arcs, heads (SOLID) and numbers they are drawn with, a
; hatching its lines. What release 12 has no words for is said beside it, so that Draft has it again: XDATA of
; NOVA68, 1070 a line's kind (S_…), its hatching, that one's pattern, its group; 1070 100 a hatching's line.
;
; They are drawn as on paper, a pixel a hundredth of a millimetre there, and caught on the way (recording = 3, a
; hatching 4): lines by em_to and seg, arcs by walk_arc, heads by dim_arrow, numbers by number.

DW_MAX          equ     32768                   ; written so many bytes at a time
DW_LINES        equ     48                      ; one measure's lines and arcs, DP_SIZE each
DP_ARC          equ     0                       ; L  1 an arc
DP_A            equ     8                       ; D  a line's ends, in the drawing's pixels; an arc's centre,
DP_SIZE         equ     48                      ;    radius, angle at its beginning and how far round it goes
DW_PPM          equ     100

menu_dxf:
        tst.l   count
        bne.s   .some
        move.l  #txt_dxfnone,msg
        jsr     beep
        jmp     redraw
.some:  lea     keep,a0                         ; its own name, but for the ending
        tst.b   (a0)
        bne.s   .named
        lea     offered,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: lea     dx_told,a1
        move.l  a1,a2
        sub.l   a3,a3                           ; A3 its last point
.copy:  move.b  (a0)+,d0
        move.b  d0,(a1)+
        beq.s   .copied
        cmp.b   #'/',d0
        bne.s   .notfolder
        sub.l   a3,a3
.notfolder:
        cmp.b   #'.',d0
        bne.s   .copy
        lea     -1(a1),a3
        bra.s   .copy
.copied:
        cmp.l   #0,a3
        beq.s   .cut
        clr.b   (a3)
.cut:   move.l  a2,a0
        moveq   #FS_SAVE,d0
        moveq   #M_DXF,d1
        lea     dxf_kinds,a1
        lea     txt_t_dxf,a2
        jsr     fs_start
        jmp     redraw

save_dxf:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a3
        moveq   #1,d7
        move.l  #DW_MAX+16,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,dw_buf
        beq     .none
        move.l  a3,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .freed
        move.l  d0,dw_handle
        clr.l   dw_n
        clr.w   dw_bad
        bsr     dw_head
        jsr     keep_view2
        fmove.d zero,fp0
        fmove.d fp0,v_ox
        fmove.d fp0,v_oy
        fmove.l #DW_PPM,fp0
        fmove.d fp0,v_ppm
        moveq   #0,d0
        move.w  den,d0
        mulu.l  #UNIT,d0
        fdiv.l  d0,fp0
        fmove.d fp0,v_scale
        move.l  #-1000000000,d0
        move.l  d0,clip_l
        move.l  d0,clip_t
        neg.l   d0
        move.l  d0,clip_r
        move.l  d0,clip_b
        move.w  #4,recording
        jsr     draw_hatches
        move.w  #3,recording
        move.l  items,a5
        move.l  count,d6
        bra.s   .next
.item:  bsr     dw_item
        lea     IT_SIZE(a5),a5
.next:  subq.l  #1,d6
        bpl.s   .item
        clr.w   recording
        jsr     back_view2
        lea     dwt_end,a0
        bsr     dw_lines
        bsr     dw_flush
        move.l  dw_handle,d1
        rom     ROM_CLOSE
        moveq   #0,d7
        tst.l   d0
        bmi.s   .bad
        tst.w   dw_bad
        beq.s   .freed
.bad:   moveq   #1,d7
.freed: move.l  dw_buf,a0
        rom     ROM_MEMFREE
.none:  move.l  #txt_notsaved,msg
        tst.l   d7
        bne.s   .done
        move.l  #txt_dxfsaved,msg
.done:  tst.l   d7
        movem.l (sp)+,d0-d7/a0-a6               ; (the flags kept)
        rts

; ── Its beginning ────────────────────────────────────────────────────────────

dw_head:
        movem.l d0-d7/a0-a3,-(sp)
        lea     dwt_head,a0
        bsr     dw_lines
        moveq   #0,d0                           ; how far it goes, and the paper
        jsr     extents
        bne.s   .some
        clr.l   ex_l
        clr.l   ex_b
        jsr     sheet_size
        move.l  d0,ex_r
        move.l  d1,ex_t
.some:  lea     dwt_extmin,a0
        bsr     dw_lines
        movem.l ex_l,d1-d2
        moveq   #10,d0
        bsr     dw_place
        lea     dwt_extmax,a0
        bsr     dw_lines
        movem.l ex_l+8,d1-d2
        bsr     dw_place
        lea     dwt_limmin,a0
        bsr     dw_lines
        moveq   #0,d1
        moveq   #0,d2
        bsr     dw_flat
        lea     dwt_limmax,a0
        bsr     dw_lines
        jsr     sheet_size
        move.l  d1,d2
        move.l  d0,d1
        moveq   #10,d0
        bsr     dw_flat
        lea     dwt_ltscale,a0
        bsr     dw_lines
        moveq   #0,d1
        move.w  den,d1
        mulu.l  #UNIT,d1
        moveq   #40,d0
        bsr     dw_mm
        lea     dwt_tables,a0
        bsr     dw_lines
        moveq   #0,d3
.layer: lea     dwt_layer,a0
        bsr     dw_lines
        move.l  d3,d0                           ; its name: letters, digits, - and _ only
        jsr     layer_name
        lea     dw_names,a1
        move.l  d3,d0
        lsl.l   #5,d0
        add.l   d0,a1
        move.l  a1,a2
        move.l  a0,a4
.letter:
        jsr     utf8
        tst.l   d0
        beq.s   .named
        bsr     .plain
        move.b  d0,(a1)+
        bra.s   .letter
.named: clr.b   (a1)
        move.l  a2,a0
        moveq   #2,d0
        bsr     dw_pair
        lea     layer_flags,a0
        move.w  (a0,d3.l*2),d2
        moveq   #0,d1
        btst    #1,d2                           ; (locked)
        beq.s   .free
        moveq   #4,d1
.free:  moveq   #70,d0
        bsr     dw_int
        lea     dw_colours,a0
        moveq   #0,d1
        move.b  (a0,d3.l),d1
        btst    #0,d2                           ; (hidden: its colour below nothing)
        beq.s   .shown
        neg.l   d1
.shown: moveq   #62,d0
        bsr     dw_int
        moveq   #6,d0
        lea     dwt_solid,a0
        bsr     dw_pair
        addq.l  #1,d3
        cmp.l   #LAYERS,d3
        blo     .layer
        lea     dwt_styles,a0
        bsr     dw_lines
        movem.l (sp)+,d0-d7/a0-a3
        rts
; The letter of the code D0 as release 12 has them in names
.plain: cmp.l   #'0',d0
        blo.s   .dash
        cmp.l   #'9',d0
        bls.s   .is
        cmp.l   #'A',d0
        blo.s   .line
        cmp.l   #'Z',d0
        bls.s   .is
        cmp.l   #'a',d0
        blo.s   .line
        cmp.l   #'z',d0
        bls.s   .is
        cmp.l   #$C0,d0
        blo.s   .line
        cmp.l   #$FF,d0
        bhi.s   .line
        lea     dw_plain-$C0,a0
        move.b  (a0,d0.l),d0
.is:    rts
.dash:  cmp.l   #'-',d0
        beq.s   .is
        cmp.l   #'$',d0
        beq.s   .is
.line:  moveq   #'_',d0
        rts

; ── An item ──────────────────────────────────────────────────────────────────

dw_item:
        movem.l d0-d7/a0-a4,-(sp)
        clr.l   dw_nlines
        moveq   #0,d0
        move.b  IT_STYLE(a5),d0
        move.b  IT_TYPE(a5),d1
        cmp.b   #T_DIM,d1
        beq.s   .thin
        cmp.b   #T_RADIUS,d1
        beq.s   .thin
        cmp.b   #T_ANGLE,d1
        bne.s   .styled
.thin:  moveq   #S_THIN,d0
.styled:
        and.w   #3,d0
        move.w  d0,dw_style
        cmp.b   #T_LINE,d1
        beq.s   .line
        cmp.b   #T_RECT,d1
        beq.s   .rect
        cmp.b   #T_CIRCLE,d1
        beq     .circle
        cmp.b   #T_ARC,d1
        beq     .arc
        cmp.b   #T_TEXT,d1
        beq     .text
        move.l  a5,a0                           ; the rest as they are drawn
        jsr     style_of
        move.l  #dw_seg,em_to
        move.w  #1,em_draw
        jsr     walk
        clr.w   em_draw
        bsr     dw_drawn
        bra     .done
.line:  lea     dwk_line,a0
        bsr     dw_begin
        movem.l IT_X1(a5),d1-d2
        moveq   #10,d0
        bsr     dw_place
        movem.l IT_X2(a5),d1-d2
        moveq   #11,d0
        bsr     dw_place
        bsr     dw_marks
        bra     .done
.rect:  lea     dwk_polyline,a0
        bsr     dw_begin
        moveq   #66,d0
        moveq   #1,d1
        bsr     dw_int
        moveq   #10,d0
        moveq   #0,d1
        moveq   #0,d2
        bsr     dw_place
        moveq   #70,d0
        moveq   #1,d1
        bsr     dw_int
        bsr     dw_marks
        movem.l IT_X1(a5),d3-d6
        move.l  d3,d1
        move.l  d4,d2
        bsr.s   .corner
        move.l  d5,d1
        bsr.s   .corner
        move.l  d6,d2
        bsr.s   .corner
        move.l  d3,d1
        bsr.s   .corner
        lea     dwk_seqend,a0
        moveq   #0,d0
        bsr     dw_pair
        bsr     dw_layer
        bra     .done
.corner:
        lea     dwk_vertex,a0
        moveq   #0,d0
        bsr     dw_pair
        bsr     dw_layer
        moveq   #10,d0
        bra     dw_place
.circle:
        lea     dwk_circle,a0
        bsr     dw_begin
        movem.l IT_X1(a5),d1-d2
        moveq   #10,d0
        bsr     dw_place
        move.l  IT_X2(a5),d1
        moveq   #40,d0
        bsr     dw_mm
        bsr     dw_marks
        bra.s   .done
.arc:   move.l  a5,a0
        jsr     arc_of
        bne     .line                           ; (its three points in a line)
        fmove.d aw_cx,fp0
        fmove.d fp0,dw_cx
        fmove.d aw_cy,fp0
        fmove.d fp0,dw_cy
        fmove.d aw_r,fp0
        fmove.d fp0,dw_r
        fmove.d ar_a0,fp0
        fmove.d ar_span,fp1
        bsr     dw_arc
        bra.s   .done
.text:  bsr.s   dw_text
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Item A5, a text: a TEXT a line
dw_text:
        move.l  a5,a0
        jsr     text_at
        move.l  a0,a4                           ; A4 its letters
        moveq   #0,d3                           ; D3 its lines but one
.count: move.b  (a0)+,d0
        beq.s   .counted
        cmp.b   #10,d0
        bne.s   .count
        addq.l  #1,d3
        bra.s   .count
.counted:
        fmove.l IT_Y2(a5),fp0
        fdiv.d  c_radians,fp0
        fcos.x  fp0,fp1
        fmove.d fp1,tx_cos
        fsin.x  fp0,fp1
        fmove.d fp1,tx_sin
        fmove.l IT_X2(a5),fp0                   ; from line to line
        fmul.d  c_unit,fp0
        moveq   #0,d0
        move.w  den,d0
        fmul.l  d0,fp0
        fmove.d fp0,dw_size
        moveq   #0,d4                           ; D4 the line
.line:  tst.b   (a4)
        beq     .done
        cmp.b   #10,(a4)
        beq     .empty
        lea     dwk_text,a0
        moveq   #0,d0
        bsr     dw_pair
        bsr     dw_layer
        fmove.l d4,fp2                          ; how far under its place: in lines
        cmp.b   #S_MIDDLE,IT_STYLE(a5)
        bne.s   .down
        fmove.l d3,fp0
        fmul.d  half,fp0
        fsub.x  fp0,fp2
.down:  fmul.d  dw_leading,fp2
        fmul.d  dw_size,fp2
        fmove.x fp2,fp0
        fmul.d  tx_sin,fp0
        fadd.l  IT_X1(a5),fp0
        fmove.l fp0,d1
        fmul.d  tx_cos,fp2
        fneg.x  fp2,fp2
        fadd.l  IT_Y1(a5),fp2
        fmove.l fp2,d2
        moveq   #10,d0
        bsr     dw_place
        fmove.d c_capital,fp0
        fmul.d  dw_size,fp0
        fmul.d  dw_hundredth,fp0
        moveq   #40,d0
        bsr     dw_real
        move.l  a4,a0
        bsr     dw_letters
        fmove.l IT_Y2(a5),fp0
        fmul.d  dw_hundredth,fp0
        moveq   #50,d0
        bsr     dw_real
        btst    #1,IT_Y3+1(a5)
        beq.s   .upright
        lea     dwt_slant,a0
        bsr     dw_lines
.upright:
        moveq   #0,d0                           ; its style: Sans or Serif, light or bold
        cmp.w   #1,IT_Y3+2(a5)
        bne.s   .sans
        moveq   #2,d0
.sans:  btst    #0,IT_Y3+1(a5)
        beq.s   .light
        addq.l  #1,d0
.light: lea     dw_styles,a0
        move.l  (a0,d0.l*4),a0
        moveq   #7,d0
        bsr     dw_pair
        cmp.b   #S_MIDDLE,IT_STYLE(a5)
        bne.s   .empty
        bsr     dw_centred
.empty: tst.b   (a4)                            ; the next
        beq.s   .done
        cmp.b   #10,(a4)+
        bne.s   .empty
        addq.l  #1,d4
        bra     .line
.done:  rts
; Round the place D1, D2
dw_centred:
        moveq   #72,d0
        movem.l d1,-(sp)
        moveq   #1,d1
        bsr     dw_int
        movem.l (sp)+,d1
        moveq   #11,d0
        bsr     dw_place
        moveq   #73,d0
        moveq   #2,d1
        bra     dw_int

; ── Measures, arrows ─────────────────────────────────────────────────────────

; em_to, and seg's while recording is 3 or 4: the line ln
dw_seg: cmp.w   #4,recording
        beq.s   dw_hatched
        movem.l d0/a0-a1,-(sp)
        bsr     dw_more
        beq.s   .done
        lea     ln,a0
        lea     DP_A(a1),a1
        moveq   #8-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
.done:  movem.l (sp)+,d0/a0-a1
        rts
; One more of them → A1, all 0; Z set if there is no room
dw_more:
        movem.l d0/a0,-(sp)
        move.l  dw_nlines,d0
        cmp.l   #DW_LINES,d0
        bhs.s   .full
        addq.l  #1,dw_nlines
        mulu.w  #DP_SIZE,d0
        lea     dw_list,a1
        add.l   d0,a1
        move.l  a1,a0
        moveq   #(DP_SIZE/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        moveq   #1,d0
        bra.s   .done
.full:  moveq   #0,d0
.done:  movem.l (sp)+,d0/a0
        rts

; A hatching's line
dw_hatched:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d0
        lea     dwk_line,a0
        bsr     dw_pair
        jsr     rec_ink                         ; (its layer: by its ink)
        bsr     dw_layer_no
        fmove.d ln,fp0
        fmove.d ln+8,fp1
        moveq   #10,d0
        bsr     dw_seen
        fmove.d ln+16,fp0
        fmove.d ln+24,fp1
        moveq   #11,d0
        bsr     dw_seen
        lea     dwt_nova,a0
        bsr     dw_lines
        move.l  #1070,d0
        moveq   #DX_MARK,d1
        bsr     dw_int
        movem.l (sp)+,d0-d2/a0
        rts

; walk_arc's: ar_…'s arc
dw_arced:
        movem.l a1,-(sp)
        bsr     dw_more
        beq.s   .done
        move.l  #1,DP_ARC(a1)
        lea     DP_A(a1),a1
        fmove.d ar_cx,fp0
        fmove.d fp0,(a1)+
        fmove.d ar_cy,fp0
        fmove.d fp0,(a1)+
        fmove.d ar_r,fp0
        fmove.d fp0,(a1)+
        fmove.d ar_a0,fp0
        fmove.d fp0,(a1)+
        fmove.d ar_span,fp0
        fmove.d fp0,(a1)
.done:  movem.l (sp)+,a1
        rts

; dim_arrow's: a head from the tip A2 to dm_tx, dm_ty, dm_side to each side there
dw_headed:
        movem.l d0-d3/a0,-(sp)
        lea     dwk_solid,a0
        bsr     dw_begin
        fmove.d (a2),fp0
        fmove.d 8(a2),fp1
        moveq   #10,d0
        bsr     dw_seen
        fmove.d dm_side,fp2
        fmove.x fp2,fp3
        fmul.d  dm_dy,fp2
        fneg.x  fp2,fp2
        fmul.d  dm_dx,fp3
        fmove.d dm_tx,fp0
        fadd.x  fp2,fp0
        fmove.d dm_ty,fp1
        fadd.x  fp3,fp1
        moveq   #11,d0
        bsr     dw_seen
        moveq   #12,d3                          ; (a third corner, and the fourth where it is)
.last:  fmove.d dm_side,fp2
        fmove.x fp2,fp3
        fmul.d  dm_dy,fp2
        fmul.d  dm_dx,fp3
        fneg.x  fp3,fp3
        fmove.d dm_tx,fp0
        fadd.x  fp2,fp0
        fmove.d dm_ty,fp1
        fadd.x  fp3,fp1
        move.l  d3,d0
        bsr     dw_seen
        addq.l  #1,d3
        cmp.l   #13,d3
        bls.s   .last
        bsr     dw_marks
        movem.l (sp)+,d0-d3/a0
        rts

; number's: the text A0 round D1, D2; no line goes through it
dw_number:
        movem.l d0-d5/a0-a2,-(sp)
        move.l  a0,a2
        move.l  d1,d3
        move.l  d2,d4
        move.l  #350,d0
        jsr     word_width                      ; → D1
        lsr.l   #1,d1
        add.l   #60,d1
        move.l  d3,d0                           ; dw_l … dw_b: the room it needs
        sub.l   d1,d0
        fmove.l d0,fp0
        fmove.d fp0,dw_l
        add.l   d3,d1
        fmove.l d1,fp0
        fmove.d fp0,dw_r2
        move.l  d4,d0
        sub.l   #185,d0
        fmove.l d0,fp0
        fmove.d fp0,dw_t
        add.l   #370,d0
        fmove.l d0,fp0
        fmove.d fp0,dw_b
        bsr     dw_free
        lea     dwk_text,a0
        moveq   #0,d0
        bsr     dw_pair
        bsr     dw_layer
        fmove.l d3,fp0
        fmove.l d4,fp1
        bsr     dw_world                        ; → D1, D2
        moveq   #10,d0
        bsr     dw_place
        moveq   #0,d0
        move.w  den,d0
        fmove.d dw_high,fp0
        fmul.l  d0,fp0
        moveq   #40,d0
        bsr     dw_real
        move.l  a2,a0
        bsr     dw_letters
        moveq   #7,d0
        lea     dwt_sans,a0
        bsr     dw_pair
        bsr     dw_centred
        movem.l (sp)+,d0-d5/a0-a2
        rts

; The lines and arcs so far cut where they go through dw_l … dw_b
dw_free:
        movem.l d0-d3/a0-a2,-(sp)
        lea     dw_list,a2
        move.l  dw_nlines,d3                    ; (those there are now: the pieces come after them)
        bra     .next
.each:  tst.l   DP_ARC(a2)
        bne     .arc
        fmove.d zero,fp6                        ; FP6 to FP7 the part of it that is inside
        fmove.d one,fp7
        fmove.d DP_A(a2),fp0
        fmove.d DP_A+16(a2),fp1
        fmove.d dw_l,fp2
        fmove.d dw_r2,fp3
        bsr     .within
        beq     .not
        fmove.d DP_A+8(a2),fp0
        fmove.d DP_A+24(a2),fp1
        fmove.d dw_t,fp2
        fmove.d dw_b,fp3
        bsr     .within
        beq     .not
        fcmp.x  fp7,fp6
        fbge    .not
        fmove.d DP_A+16(a2),fp0                 ; FP0, FP1 its way
        fsub.d  DP_A(a2),fp0
        fmove.d DP_A+24(a2),fp1
        fsub.d  DP_A+8(a2),fp1
        fcmp.d  dw_whole,fp7
        fbge    .first
        bsr     dw_more                         ; what is after it, a line of its own
        beq.s   .first
        fmove.x fp0,fp2
        fmul.x  fp7,fp2
        fadd.d  DP_A(a2),fp2
        fmove.d fp2,DP_A(a1)
        fmove.x fp1,fp2
        fmul.x  fp7,fp2
        fadd.d  DP_A+8(a2),fp2
        fmove.d fp2,DP_A+8(a1)
        fmove.d DP_A+16(a2),fp2
        fmove.d fp2,DP_A+16(a1)
        fmove.d DP_A+24(a2),fp2
        fmove.d fp2,DP_A+24(a1)
.first: fmul.x  fp6,fp0                         ; and what is before it
        fadd.d  DP_A(a2),fp0
        fmove.d fp0,DP_A+16(a2)
        fmul.x  fp6,fp1
        fadd.d  DP_A+8(a2),fp1
        fmove.d fp1,DP_A+24(a2)
        bra     .not
; An arc: tried at 64 places of it
.arc:   moveq   #-1,d1                          ; D1 the first inside, D2 the last
        moveq   #-1,d2
        moveq   #0,d0
.place: fmove.l d0,fp0
        fmul.d  dx_64th,fp0
        fmul.d  DP_A+32(a2),fp0
        fadd.d  DP_A+24(a2),fp0
        fcos.x  fp0,fp1
        fmul.d  DP_A+16(a2),fp1
        fadd.d  DP_A(a2),fp1
        fsin.x  fp0,fp2
        fmul.d  DP_A+16(a2),fp2
        fneg.x  fp2,fp2
        fadd.d  DP_A+8(a2),fp2
        fcmp.d  dw_l,fp1
        fblt    .out
        fcmp.d  dw_r2,fp1
        fbgt    .out
        fcmp.d  dw_t,fp2
        fblt    .out
        fcmp.d  dw_b,fp2
        fbgt    .out
        move.l  d0,d2
        tst.l   d1
        bpl.s   .out
        move.l  d0,d1
.out:   addq.l  #1,d0
        cmp.l   #64,d0
        bls.s   .place
        tst.l   d1
        bmi     .not
        cmp.l   #64,d2
        bhs.s   .before
        bsr     dw_more                         ; what is after it
        beq.s   .before
        move.l  #1,DP_ARC(a1)
        move.l  DP_A(a2),DP_A(a1)
        move.l  DP_A+4(a2),DP_A+4(a1)
        move.l  DP_A+8(a2),DP_A+8(a1)
        move.l  DP_A+12(a2),DP_A+12(a1)
        move.l  DP_A+16(a2),DP_A+16(a1)
        move.l  DP_A+20(a2),DP_A+20(a1)
        fmove.l d2,fp0
        fmul.d  dx_64th,fp0
        fmul.d  DP_A+32(a2),fp0
        fmove.d DP_A+32(a2),fp1
        fsub.x  fp0,fp1
        fmove.d fp1,DP_A+32(a1)
        fadd.d  DP_A+24(a2),fp0
        fmove.d fp0,DP_A+24(a1)
.before:
        fmove.l d1,fp0
        fmul.d  dx_64th,fp0
        fmul.d  DP_A+32(a2),fp0
        fmove.d fp0,DP_A+32(a2)
.not:   lea     DP_SIZE(a2),a2
.next:  subq.l  #1,d3
        bpl     .each
        movem.l (sp)+,d0-d3/a0-a2
        rts
; FP6 to FP7 no more than the part of the way from FP0 to FP1 that is between FP2 and FP3 → Z set if none is
.within:
        fsub.x  fp0,fp1
        fabs.x  fp1,fp4
        fcmp.d  tiny,fp4
        fbgt    .some
        fcmp.x  fp2,fp0                         ; (it goes neither way: all of it, or nothing)
        fblt    .none
        fcmp.x  fp3,fp0
        fbgt    .none
        moveq   #1,d0
        rts
.some:  fsub.x  fp0,fp2
        fdiv.x  fp1,fp2
        fsub.x  fp0,fp3
        fdiv.x  fp1,fp3
        fcmp.x  fp3,fp2
        fble    .order
        fmove.x fp2,fp4
        fmove.x fp3,fp2
        fmove.x fp4,fp3
.order: fcmp.x  fp6,fp2
        fble    .low
        fmove.x fp2,fp6
.low:   fcmp.x  fp7,fp3
        fbge    .high
        fmove.x fp3,fp7
.high:  moveq   #1,d0
        rts
.none:  moveq   #0,d0
        rts

; The lines and arcs there are, written
dw_drawn:
        movem.l d0-d3/a0-a2,-(sp)
        lea     dw_list,a2
        move.l  dw_nlines,d3
        bra     .next
.each:  tst.l   DP_ARC(a2)
        bne.s   .arc
        fmove.d DP_A(a2),fp0
        fsub.d  DP_A+16(a2),fp0
        fabs.x  fp0,fp0
        fmove.d DP_A+8(a2),fp1
        fsub.d  DP_A+24(a2),fp1
        fabs.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.d  one,fp0                         ; (a speck of what was cut)
        fblt    .not
        lea     dwk_line,a0
        bsr     dw_begin
        fmove.d DP_A(a2),fp0
        fmove.d DP_A+8(a2),fp1
        moveq   #10,d0
        bsr     dw_seen
        fmove.d DP_A+16(a2),fp0
        fmove.d DP_A+24(a2),fp1
        moveq   #11,d0
        bsr     dw_seen
        bsr     dw_marks
        bra.s   .not
.arc:   fmove.d DP_A+32(a2),fp0
        fabs.x  fp0,fp0
        fcmp.d  c_parallel,fp0
        fblt    .not
        fmove.d DP_A(a2),fp0
        fdiv.d  v_scale,fp0
        fmove.d fp0,dw_cx
        fmove.d DP_A+8(a2),fp0
        fdiv.d  v_scale,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,dw_cy
        fmove.d DP_A+16(a2),fp0
        fdiv.d  v_scale,fp0
        fmove.d fp0,dw_r
        fmove.d DP_A+24(a2),fp0
        fmove.d DP_A+32(a2),fp1
        bsr.s   dw_arc
.not:   lea     DP_SIZE(a2),a2
.next:  subq.l  #1,d3
        bpl     .each
        movem.l (sp)+,d0-d3/a0-a2
        rts

; An arc round dw_cx, dw_cy, dw_r (hundredths of a millimetre on the drawing), from the angle FP0 on, FP1 round
dw_arc: fmove.x fp0,fp2                         ; always against the clock
        fadd.x  fp1,fp2
        ftst.x  fp1
        fbge    .against
        fmove.x fp0,fp1
        fmove.x fp2,fp0
        fmove.x fp1,fp2
.against:
        fmove.d fp0,dw_from
        fmove.d fp2,dw_to
        lea     dwk_arc,a0
        bsr     dw_begin
        moveq   #10,d0
        fmove.d dw_cx,fp0
        bsr.s   .length
        moveq   #20,d0
        fmove.d dw_cy,fp0
        bsr.s   .length
        moveq   #30,d0
        moveq   #0,d1
        bsr     dw_mm
        moveq   #40,d0
        fmove.d dw_r,fp0
        bsr.s   .length
        moveq   #50,d0
        fmove.d dw_from,fp0
        bsr.s   .angle
        moveq   #51,d0
        fmove.d dw_to,fp0
        bsr.s   .angle
        bra     dw_marks
.length:
        fmul.d  dw_hundredth,fp0
        bra     dw_real
.angle: ftst.x  fp0
        fbge    .low
        fadd.d  two_pi,fp0
        bra.s   .angle
.low:   fcmp.d  two_pi,fp0
        fblt    .in
        fsub.d  two_pi,fp0
        bra.s   .low
.in:    fdiv.d  dx_radian,fp0
        bra     dw_real

; ── What each begins and ends with ───────────────────────────────────────────

; A thing of the kind A0 for the item A5: its layer, its colour if that is another (a measure on the first layer:
; blue), and its line if that is dashed
dw_begin:
        movem.l d0-d1/a0,-(sp)
        moveq   #0,d0
        bsr     dw_pair
        bsr.s   dw_layer
        move.w  dw_style,d1
        lea     dwt_dashed,a0
        cmp.w   #S_DASHED,d1
        beq.s   .line
        lea     dwt_center,a0
        cmp.w   #S_CENTRE,d1
        bne.s   .done
.line:  moveq   #6,d0
        bsr     dw_pair
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Item A5's layer, and the colour (dw_layer_no: layer D0)
dw_layer:
        movem.l d0-d1/a0,-(sp)
        moveq   #0,d0
        move.b  IT_LAYER(a5),d0
        and.w   #LAYERS-1,d0
        bsr.s   dw_layer_no
        tst.w   d0
        bne.s   .done
        cmp.b   #T_TEXT,IT_TYPE(a5)
        beq.s   .done
        cmp.b   #T_DIM,IT_TYPE(a5)
        blo.s   .done
        cmp.b   #T_ARROW,IT_TYPE(a5)
        beq.s   .done
        moveq   #62,d0
        moveq   #5,d1
        bsr     dw_int
.done:  movem.l (sp)+,d0-d1/a0
        rts
dw_layer_no:
        movem.l d0/a0,-(sp)
        lea     dw_names,a0
        lsl.l   #5,d0
        add.l   d0,a0
        moveq   #8,d0
        bsr     dw_pair
        movem.l (sp)+,d0/a0
        rts

; What release 12 has no words for: a thin line, a hatching's edge, a group
dw_marks:
        movem.l d0-d2/a0,-(sp)
        cmp.w   #S_THIN,dw_style
        beq.s   .some
        tst.b   IT_PATTERN(a5)
        bne.s   .some
        tst.b   IT_GROUP(a5)
        beq.s   .done
.some:  lea     dwt_nova,a0
        bsr     dw_lines
        move.w  dw_style,d1
        bsr.s   .mark
        move.b  IT_HATCH(a5),d1
        bsr.s   .mark
        move.b  IT_PATTERN(a5),d1
        bsr.s   .mark
        move.b  IT_GROUP(a5),d1
        bsr.s   .mark
.done:  movem.l (sp)+,d0-d2/a0
        rts
.mark:  and.l   #$FF,d1
        move.l  #1070,d0
        bra     dw_int

; ── Pairs ────────────────────────────────────────────────────────────────────

; D0 the code; FP0, FP1 a place in the drawing's pixels
dw_seen:
        movem.l d1-d2,-(sp)
        bsr.s   dw_world
        bsr.s   dw_place
        movem.l (sp)+,d1-d2
        rts
; FP0, FP1 → D1, D2 in hundredths of a millimetre on the drawing
dw_world:
        fdiv.d  v_scale,fp0
        fmove.l fp0,d1
        fdiv.d  v_scale,fp1
        fneg.x  fp1,fp1
        fmove.l fp1,d2
        rts

; The place D1, D2 (hundredths of a millimetre), the codes D0, D0 + 10 and a height of 0, D0 + 20 (dw_flat: without)
dw_place:
        movem.l d0-d1,-(sp)
        bsr.s   dw_flat
        add.l   #20,d0
        moveq   #0,d1
        bsr.s   dw_mm
        movem.l (sp)+,d0-d1
        rts
dw_flat:
        movem.l d0-d1,-(sp)
        bsr.s   dw_mm
        add.l   #10,d0
        move.l  d2,d1
        bsr.s   dw_mm
        movem.l (sp)+,d0-d1
        rts

; D1 hundredths, the code D0
dw_mm:  movem.l d0-d2/a0-a1,-(sp)
        lea     dw_line,a1
        bsr     dw_code
        move.l  d1,d0
        bpl.s   .pos
        neg.l   d0
        move.b  #'-',(a1)+
.pos:   divul.l #100,d1:d0
        jsr     put_num
        move.b  #'.',(a1)+
        divu.w  #10,d1
        add.b   #'0',d1
        move.b  d1,(a1)+
        swap    d1
        add.b   #'0',d1
        move.b  d1,(a1)+
        bra.s   dw_ended

; The whole number D1, the code D0
dw_int: movem.l d0-d2/a0-a1,-(sp)
        lea     dw_line,a1
        bsr     dw_code
        move.l  d1,d0
        bpl.s   .pos
        neg.l   d0
        move.b  #'-',(a1)+
.pos:   jsr     put_num
dw_ended:
        move.b  #10,(a1)+
        clr.b   (a1)
        lea     dw_line,a0
        bsr     dw_lines
        movem.l (sp)+,d0-d2/a0-a1
        rts

; FP0 with six digits after the point, the code D0 (FP0, FP1 used)
dw_real:
        movem.l d0-d2/a0-a1,-(sp)
        lea     dw_line,a1
        bsr     dw_code
        ftst.x  fp0
        fbge    .pos
        fneg.x  fp0,fp0
        move.b  #'-',(a1)+
.pos:   fcmp.d  c_flat,fp0
        fble    .fits
        fmove.d c_flat,fp0
.fits:  fmove.l fp0,d0                          ; D0 what is before the point, D1 millionths after it
        fmove.l d0,fp1
        fcmp.x  fp0,fp1
        fble    .under
        subq.l  #1,d0
.under: fsub.l  d0,fp0
        fmul.d  dw_million,fp0
        fmove.l fp0,d1
        cmp.l   #1000000,d1
        blo.s   .less
        sub.l   #1000000,d1
        addq.l  #1,d0
.less:  jsr     put_num
        move.b  #'.',(a1)+
        moveq   #6-1,d2
.digit: mulu.l  #10,d1
        move.l  d1,d0
        divu.l  #1000000,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        and.l   #15,d0
        mulu.l  #1000000,d0
        sub.l   d0,d1
        dbf     d2,.digit
        bra     dw_ended

; The code D0 and a new line at A1
dw_code:
        jsr     put_num
        move.b  #10,(a1)+
        rts

; The text A0, the code D0
dw_pair:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,-(sp)
        lea     dw_line,a1
        bsr.s   dw_code
        clr.b   (a1)
        lea     dw_line,a0
        bsr.s   dw_lines
        move.l  (sp)+,a0
        bsr.s   dw_lines
        moveq   #10,d0
        bsr     dw_byte
        movem.l (sp)+,d0/a0-a1
        rts

; A text's letters (A0, up to its line's end) as 1: release 12's are Windows' of the time, others by their numbers
dw_letters:
        movem.l d0-d2/a0/a4,-(sp)
        move.l  a0,a4
        lea     dwt_one,a0
        bsr.s   dw_lines
.letter:
        cmp.b   #10,(a4)
        beq.s   .done
        jsr     utf8
        tst.l   d0
        beq.s   .done
        cmp.l   #$80,d0
        blo.s   .put
        cmp.l   #$A0,d0
        blo.s   .code
        cmp.l   #$100,d0
        blo.s   .put
.code:  move.l  d0,d1
        lea     dwt_code,a0
        bsr.s   dw_lines
        moveq   #4-1,d2
.hex:   rol.w   #4,d1
        move.b  d1,d0
        and.b   #15,d0
        add.b   #'0',d0
        cmp.b   #'9',d0
        bls.s   .digit
        addq.b  #7,d0
.digit: bsr.s   dw_byte
        dbf     d2,.hex
        bra.s   .letter
.put:   bsr.s   dw_byte
        bra.s   .letter
.done:  moveq   #10,d0
        bsr.s   dw_byte
        movem.l (sp)+,d0-d2/a0/a4
        rts

; The lines A0 written, each ending as they do in a DXF
dw_lines:
        movem.l d0/a0,-(sp)
.each:  move.b  (a0)+,d0
        beq.s   .done
        bsr.s   dw_byte
        bra.s   .each
.done:  movem.l (sp)+,d0/a0
        rts
dw_byte:
        movem.l d1/a0,-(sp)
        move.l  dw_n,d1
        move.l  dw_buf,a0
        cmp.b   #10,d0
        bne.s   .put
        move.b  #13,(a0,d1.l)
        addq.l  #1,d1
.put:   move.b  d0,(a0,d1.l)
        addq.l  #1,d1
        move.l  d1,dw_n
        cmp.l   #DW_MAX,d1
        blo.s   .done
        bsr.s   dw_flush
.done:  movem.l (sp)+,d1/a0
        rts
dw_flush:
        movem.l d0-d2/a0,-(sp)
        move.l  dw_n,d2
        beq.s   .done
        clr.l   dw_n
        move.l  dw_buf,a0
        move.l  dw_handle,d1
        rom     ROM_WRITE
        cmp.l   d2,d0
        beq.s   .done
        move.w  #1,dw_bad
.done:  movem.l (sp)+,d0-d2/a0
        rts

        data
        even
dw_hundredth:   dc.d    0.01
dw_million:     dc.d    1000000.0
dw_leading:     dc.d    1200.0                  ; (LEADING)
dw_high:        dc.d    2.506                   ; (a measure's number: a capital of three and a half millimetres' size)
dw_whole:       dc.d    0.9999
dw_styles:      dc.l    dwt_sans,dwt_sansb,dwt_serif,dwt_serifb
dw_colours:     dc.b    7,1,5,3,30,6,4,8        ; (the layers', as AutoCAD numbers them)
dw_plain:       dc.b    "AAAAAAACEEEEIIIIDNOOOOOxOUUUUYTsaaaaaaaceeeeiiiidnooooo-ouuuuyty"
dxf_kinds:      dc.b    ".dxf",0,0
dwk_line:       dc.b    "LINE",0
dwk_circle:     dc.b    "CIRCLE",0
dwk_arc:        dc.b    "ARC",0
dwk_polyline:   dc.b    "POLYLINE",0
dwk_vertex:     dc.b    "VERTEX",0
dwk_seqend:     dc.b    "SEQEND",0
dwk_text:       dc.b    "TEXT",0
dwk_solid:      dc.b    "SOLID",0
dwt_solid:      dc.b    "CONTINUOUS",0
dwt_dashed:     dc.b    "DASHED",0
dwt_center:     dc.b    "CENTER",0
dwt_sans:       dc.b    "SANS",0
dwt_sansb:      dc.b    "SANS_BOLD",0
dwt_serif:      dc.b    "SERIF",0
dwt_serifb:     dc.b    "SERIF_BOLD",0
dwt_one:        dc.b    "1",10,0
dwt_code:       dc.b    $5C,"U+",0
dwt_slant:      dc.b    "51",10,"11.48",10,0
dwt_nova:       dc.b    "1001",10,"NOVA68",10,0
dwt_head:       dc.b    "999",10,"Draft on the Nova 68: lengths in millimetres",10
                dc.b    "0",10,"SECTION",10,"2",10,"HEADER",10
                dc.b    "9",10,"$ACADVER",10,"1",10,"AC1009",10
                dc.b    "9",10,"$DWGCODEPAGE",10,"3",10,"ANSI_1252",10,0
dwt_extmin:     dc.b    "9",10,"$EXTMIN",10,0
dwt_extmax:     dc.b    "9",10,"$EXTMAX",10,0
dwt_limmin:     dc.b    "9",10,"$LIMMIN",10,0
dwt_limmax:     dc.b    "9",10,"$LIMMAX",10,0
dwt_ltscale:    dc.b    "9",10,"$LTSCALE",10,0
dwt_tables:     dc.b    "0",10,"ENDSEC",10,"0",10,"SECTION",10,"2",10,"TABLES",10
                dc.b    "0",10,"TABLE",10,"2",10,"LTYPE",10,"70",10,"3",10
                dc.b    "0",10,"LTYPE",10,"2",10,"CONTINUOUS",10,"70",10,"0",10,"3",10,"Solid",10,"72",10,"65",10
                dc.b    "73",10,"0",10,"40",10,"0.0",10
                dc.b    "0",10,"LTYPE",10,"2",10,"DASHED",10,"70",10,"0",10,"3",10,"Dashed __ __ __",10,"72",10,"65",10
                dc.b    "73",10,"2",10,"40",10,"4.5",10,"49",10,"3.0",10,"49",10,"-1.5",10
                dc.b    "0",10,"LTYPE",10,"2",10,"CENTER",10,"70",10,"0",10,"3",10,"Centre ____ _ ____",10,"72",10,"65",10
                dc.b    "73",10,"4",10,"40",10,"12.5",10,"49",10,"8.0",10,"49",10,"-1.5",10,"49",10,"1.5",10,"49",10,"-1.5",10
                dc.b    "0",10,"ENDTAB",10,"0",10,"TABLE",10,"2",10,"LAYER",10,"70",10,"9",10
                dc.b    "0",10,"LAYER",10,"2",10,"0",10,"70",10,"0",10,"62",10,"7",10,"6",10,"CONTINUOUS",10,0
dwt_layer:      dc.b    "0",10,"LAYER",10,0
dwt_styles:     dc.b    "0",10,"ENDTAB",10,"0",10,"TABLE",10,"2",10,"STYLE",10,"70",10,"5",10
                dc.b    "0",10,"STYLE",10,"2",10,"STANDARD",10,"70",10,"0",10,"40",10,"0.0",10,"41",10,"1.0",10
                dc.b    "50",10,"0.0",10,"71",10,"0",10,"42",10,"2.5",10,"3",10,"txt",10,"4",10,10
                dc.b    "0",10,"STYLE",10,"2",10,"SANS",10,"70",10,"0",10,"40",10,"0.0",10,"41",10,"1.0",10
                dc.b    "50",10,"0.0",10,"71",10,"0",10,"42",10,"2.5",10,"3",10,"arial.ttf",10,"4",10,10
                dc.b    "0",10,"STYLE",10,"2",10,"SANS_BOLD",10,"70",10,"0",10,"40",10,"0.0",10,"41",10,"1.0",10
                dc.b    "50",10,"0.0",10,"71",10,"0",10,"42",10,"2.5",10,"3",10,"arialbd.ttf",10,"4",10,10
                dc.b    "0",10,"STYLE",10,"2",10,"SERIF",10,"70",10,"0",10,"40",10,"0.0",10,"41",10,"1.0",10
                dc.b    "50",10,"0.0",10,"71",10,"0",10,"42",10,"2.5",10,"3",10,"times.ttf",10,"4",10,10
                dc.b    "0",10,"STYLE",10,"2",10,"SERIF_BOLD",10,"70",10,"0",10,"40",10,"0.0",10,"41",10,"1.0",10
                dc.b    "50",10,"0.0",10,"71",10,"0",10,"42",10,"2.5",10,"3",10,"timesbd.ttf",10,"4",10,10
                dc.b    "0",10,"ENDTAB",10,"0",10,"TABLE",10,"2",10,"APPID",10,"70",10,"2",10
                dc.b    "0",10,"APPID",10,"2",10,"ACAD",10,"70",10,"0",10
                dc.b    "0",10,"APPID",10,"2",10,"NOVA68",10,"70",10,"0",10
                dc.b    "0",10,"ENDTAB",10,"0",10,"ENDSEC",10,"0",10,"SECTION",10,"2",10,"BLOCKS",10,"0",10,"ENDSEC",10
                dc.b    "0",10,"SECTION",10,"2",10,"ENTITIES",10,0
dwt_end:        dc.b    "0",10,"ENDSEC",10,"0",10,"EOF",10,0
txt_m_dxf:      dc.b    "Save as DXF",0
txt_t_dxf:      dc.b    "Save as DXF",0
txt_dxfnone:    dc.b    "There is nothing drawn yet",0
txt_dxfsaved:   dc.b    "Saved as a DXF: measures and arrows as lines and texts",0

        bss
        even
dw_buf:         ds.l    1
dw_handle:      ds.l    1
dw_n:           ds.l    1
dw_nlines:      ds.l    1
dw_l:           ds.l    2
dw_r2:          ds.l    2
dw_t:           ds.l    2
dw_b:           ds.l    2
dw_cx:          ds.l    2
dw_cy:          ds.l    2
dw_r:           ds.l    2
dw_from:        ds.l    2
dw_to:          ds.l    2
dw_size:        ds.l    2
dw_list:        ds.b    DW_LINES*DP_SIZE
dw_style:       ds.w    1
dw_bad:         ds.w    1
dw_names:       ds.b    LAYERS*32
dw_line:        ds.b    80

        text
