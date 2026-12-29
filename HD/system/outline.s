; outline.s — letters from outline fonts (system/fonts/*.n68o), for an app that shows text in them at any
; size: Folio's, and Write's. Included in the app's text; it has none of its own memory.
;
; The app gives it (its BSS, or its memory after it):
;   fonts' records (FN_SIZE each, FN_DATA the file read: then font_ready with A3 the record), lay_font the
;   one in use, lay_slant 1 italic; gl_font a number for the font and its slant (which letters are kept),
;   gl_em the em in 1/16 pixels, gl_rot, gl_cos, gl_sin how they are turned (0: upright);
;   slots (SLOTS × SL_SIZE), pool (POOL_MAX bytes for the letters drawn), pool_at, ac_n;
;   where they are drawn: cv_base and cv_bpl the canvas, clip_l, clip_t, clip_r, clip_b, base_px the
;   baseline, ramp_at the colour of each coverage 0–16, under_max and under_rev (0: letters as they are);
;   edges, eorder, active, cross, acc, flats and what the outline is filled with (E_…, ras_…);
; the fonts there are (list_fonts): fl_n, fl_names (FL_MAX × FAM_NAME), sym_ent and the texts fonts_folder,
; txt_n68o, txt_ubold, txt_serif_f, txt_sans_f;
; and routines of its own: same_text (Z set if the texts A0 and A1 are the same), glyph_cell (where
; a letter's place is kept), pool_need (how much room it takes) and hollow_out (what is done to it once drawn).

; The fonts of system/fonts listed: each family's upright file's name without its .n68o (Serif's and Sans's,
; always there, and the bold ones left out) → fl_n, fl_names
list_fonts:
        movem.l d0-d2/d7/a0-a3,-(sp)
        clr.w   fl_n
        moveq   #0,d7
.entry: cmp.w   #FL_MAX,fl_n
        bhs     .done
        move.l  #fonts_folder,HOST+HOST_ARG0
        move.l  d7,HOST+HOST_ARG1
        move.l  #sym_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d7
        tst.l   sym_ent
        bmi.s   .entry                          ; (a folder)
        lea     sym_ent+8,a0                    ; its name: one .n68o?
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; A1 its end
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #6,d0
        blo.s   .entry
        cmp.l   #FAM_NAME-1+5,d0                ; (a name longer than a page keeps)
        bhi.s   .entry
        lea     -5(a1),a2
        lea     txt_n68o,a3
        moveq   #4,d1
.ext:   move.b  (a2)+,d2
        or.b    #$20,d2
        cmp.b   (a3)+,d2
        bne.s   .entry
        dbf     d1,.ext
        lea     -5(a1),a1
        clr.b   (a1)                            ; (without it)
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #5,d0                           ; a bold one (…_bold)?
        blo.s   .keep
        lea     -5(a1),a2
        lea     txt_ubold,a3
        moveq   #4,d1
.bold:  move.b  (a2)+,d2
        cmp.b   (a3)+,d2
        bne.s   .keep
        dbf     d1,.bold
        bra     .entry
.keep:  lea     txt_serif_f,a1                  ; (Serif's and Sans's own)
        jsr     same_text
        beq     .entry
        lea     txt_sans_f,a1
        jsr     same_text
        beq     .entry
        move.w  fl_n,d0
        mulu.w  #FAM_NAME,d0
        lea     fl_names,a1
        add.l   d0,a1
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        addq.w  #1,fl_n
        bra     .entry
.done:  movem.l (sp)+,d0-d2/d7/a0-a3
        rts

; The font A3 (its file read) made ready: its numbers, its letters below 256 found at once
font_ready:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  FN_DATA(a3),a0
        move.w  8(a0),FN_ASC(a3)
        move.w  10(a0),FN_DESC(a3)
        move.w  12(a0),FN_GAP(a3)
        move.w  14(a0),d2
        cmp.w   #SLOT_GLYPHS,d2
        bls.s   .count
        move.w  #SLOT_GLYPHS,d2
.count: move.w  d2,FN_COUNT(a3)
        lea     FN_LUT(a3),a1
        move.w  #255,d0
.clear: move.w  #-1,(a1)+
        dbf     d0,.clear
        lea     16(a0),a0
        moveq   #0,d1
.each:  cmp.w   d2,d1
        bhs.s   .done
        moveq   #0,d0
        move.w  (a0),d0
        cmp.w   #256,d0
        bhs.s   .next
        lea     FN_LUT(a3),a1
        move.w  d1,(a1,d0.w*2)
.next:  addq.l  #8,a0
        addq.w  #1,d1
        bra.s   .each
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The code point D0 → D0 its letter in lay_font (its ? if it has none), −1 none
glyph_of:
        cmp.l   #SOFT_HY,d0                     ; (a soft hyphen: none)
        beq.s   .soft
        movem.l d1-d2/a0-a1,-(sp)
        move.l  lay_font,a1
        cmp.l   #256,d0
        bhs.s   .search
        move.w  FN_LUT(a1,d0.w*2),d0
        ext.l   d0
        bpl.s   .done
        bra.s   .what
.search:
        cmp.l   #$FFFF,d0
        bhi.s   .what
        move.l  FN_DATA(a1),a0
        lea     16(a0),a0
        move.w  FN_COUNT(a1),d2
        subq.w  #1,d2
        bmi.s   .what
        moveq   #0,d1
.each:  cmp.w   (a0),d0
        beq.s   .found
        addq.l  #8,a0
        addq.w  #1,d1
        dbf     d2,.each
.what:  moveq   #'?',d0
        move.w  FN_LUT(a1,d0.w*2),d0
        ext.l   d0
        bra.s   .done
.found: move.l  d1,d0
.done:  movem.l (sp)+,d1-d2/a0-a1
        rts
.soft:  moveq   #-1,d0
        rts

; UTF-8 at A0 → D0 its code point, A0 after it
utf8_next:
        movem.l d1-d2,-(sp)
        moveq   #0,d0
        move.b  (a0)+,d0
        cmp.b   #$C0,d0
        blo.s   .done
        cmp.b   #$E0,d0
        bhs.s   .three
        and.w   #$1F,d0
        moveq   #0,d1
        bra.s   .more
.three: cmp.b   #$F0,d0
        bhs.s   .four
        and.w   #$0F,d0
        moveq   #1,d1
        bra.s   .more
.four:  and.w   #$07,d0
        moveq   #2,d1
.more:  move.b  (a0),d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        bne.s   .done
        moveq   #0,d2
        move.b  (a0)+,d2
        and.b   #$3F,d2
        lsl.l   #6,d0
        or.l    d2,d0
        dbf     d1,.more
.done:  movem.l (sp)+,d1-d2
        rts

; All the letters kept forgotten
flush_glyphs:
        movem.l d0/a0,-(sp)
        lea     slots,a0
        moveq   #SLOTS-1,d0
.slot:  move.w  #-1,SL_FONT(a0)
        lea     SL_SIZE(a0),a0
        dbf     d0,.slot
        clr.w   ac_n                            ; (and those along arcs)
        move.l  pool,pool_at
        movem.l (sp)+,d0/a0
        rts

; The letters kept for gl_font at gl_em → A1 (a place for them made if there is none)
find_slot:
        movem.l d0-d3/a0,-(sp)
        move.w  gl_font,d0
        or.w    gl_hol,d0                       ; (hollow letters: others than the whole ones)
        move.l  gl_em,d1
        move.w  gl_rot,d3
        lea     slots,a1
        moveq   #SLOTS-1,d2
.find:  cmp.w   SL_FONT(a1),d0
        bne.s   .next
        cmp.w   SL_ROT(a1),d3
        bne.s   .next
        cmp.l   SL_SCALE(a1),d1
        beq.s   .done
.next:  lea     SL_SIZE(a1),a1
        dbf     d2,.find
        lea     slots,a1                        ; a free one
        moveq   #SLOTS-1,d2
.free:  tst.w   SL_FONT(a1)
        bmi.s   .claim
        lea     SL_SIZE(a1),a1
        dbf     d2,.free
        bsr     flush_glyphs                    ; none: all of them forgotten
        lea     slots,a1
.claim: move.w  d0,SL_FONT(a1)
        move.l  d1,SL_SCALE(a1)
        move.w  d3,SL_ROT(a1)
        lea     SL_TABLE(a1),a0
        move.w  #SLOT_GLYPHS-1,d2
.clear: clr.l   (a0)+
        dbf     d2,.clear
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Letter D0 of lay_font at gl_em → A0 its picture (W width, height, left, top; then a byte a
; pixel, 0–16 how much of it is covered), drawn now if it was not kept; 0 if it cannot be
get_glyph:
        movem.l d0-d3/a1,-(sp)
        sub.l   a0,a0
        cmp.l   #SLOT_GLYPHS,d0
        bhs     .done
        move.l  gl_em,d1
        cmp.l   #GLYPH_EM_MAX,d1
        bhi     .done
        jsr     glyph_cell                      ; → A1 where its place in the pool is kept
        move.l  (a1),d2
        beq.s   .make
        move.l  pool,a0
        add.l   d2,a0
        subq.l  #1,a0
        bra.s   .done
.make:  bsr     glyph_box                       ; → D1 the bytes its picture needs
        cmp.l   #POOL_MAX,d1
        bhi     .done
        jsr     pool_need                       ; → D2 where the pool ends then
        move.l  pool,d3
        add.l   #POOL_MAX,d3
        cmp.l   d3,d2
        bls.s   .room
        bsr     flush_glyphs                    ; full: all of them forgotten
        jsr     glyph_cell
.room:  move.l  pool_at,a0
        bsr     render_glyph
        move.l  a0,d2
        sub.l   pool,d2
        addq.l  #1,d2
        move.l  d2,(a1)
        add.l   d1,pool_at
.done:  movem.l (sp)+,d0-d3/a1
        rts

; Letter D0's outline → A0
outline_of:
        move.l  d1,-(sp)
        move.l  lay_font,a0
        move.l  FN_DATA(a0),a0
        move.l  20(a0,d0.w*8),d1                ; (its offset in the table, from the file's start)
        add.l   d1,a0
        move.l  (sp)+,d1
        rts

; A font unit D0 → D0 in 1/16 pixels at gl_em
fu_fine:
        muls.l  gl_em,d0
        divs.l  #1000,d0
        rts

; Letter D0 at gl_em: its box in pixels (gb_left, gb_top, gb_w, gb_h) → D1 the bytes its picture needs
glyph_box:
        movem.l d0/d2-d3/a0,-(sp)
        bsr     outline_of
        tst.w   gl_rot
        bne     .turned
        move.w  (a0),d0                         ; left: rounded down
        ext.l   d0
        tst.w   lay_slant                       ; (italic: as far as its bottom leans)
        beq.s   .l0
        move.w  2(a0),d2
        ext.l   d2
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.l0:    bsr     fu_fine
        asr.l   #4,d0
        move.l  d0,d2
        move.w  4(a0),d0                        ; right: up
        ext.l   d0
        tst.w   lay_slant                       ; (italic: as far as its top leans)
        beq.s   .r0
        move.w  6(a0),d3
        ext.l   d3
        muls.w  #13,d3
        asr.l   #6,d3
        add.l   d3,d0
.r0:    bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        sub.l   d2,d0
        move.w  d2,gb_left
        move.l  d0,d3                           ; its width
        move.w  6(a0),d0                        ; top: up
        ext.l   d0
        bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        move.l  d0,d2
        move.w  2(a0),d0                        ; bottom: down
        ext.l   d0
        bsr     fu_fine
        asr.l   #4,d0
        move.w  d2,gb_top
        sub.l   d0,d2                           ; its height
.sized: move.w  (a0),d0                         ; (no outline: nothing)
        cmp.w   4(a0),d0
        beq.s   .empty
        tst.l   d3
        ble.s   .empty
        tst.l   d2
        ble.s   .empty
        cmp.l   #ACC_MAX,d3
        bhi.s   .empty
        cmp.l   #BMP_MAX,d2
        bhi.s   .empty
        move.w  d3,gb_w
        move.w  d2,gb_h
        move.l  d3,d1
        mulu.l  d2,d1
        add.l   #8+1,d1
        and.b   #$FE,d1
        bra.s   .done
.empty: clr.w   gb_w
        clr.w   gb_h
        moveq   #8,d1
.done:  movem.l (sp)+,d0/d2-d3/a0
        rts
.turned:
        movem.l d4-d7,-(sp)                     ; turned: the box of its box's corners, each turned,
        move.l  #$7FFFFFFF,d4                   ; and a pixel more all round. D4 the least across,
        move.l  #$80000000,d5                   ; D5 the most; D6 the least up, D7 the most
        move.l  d4,d6
        move.l  d5,d7
        moveq   #3,d3
.corner:
        move.w  (a0),d0                         ; (bit 0: its right, bit 1: its top)
        btst    #0,d3
        beq.s   .cx
        move.w  4(a0),d0
.cx:    ext.l   d0
        move.w  2(a0),d1
        btst    #1,d3
        beq.s   .cy
        move.w  6(a0),d1
.cy:    ext.l   d1
        bsr     turn_fu
        cmp.l   d4,d0
        bge.s   .c1
        move.l  d0,d4
.c1:    cmp.l   d5,d0
        ble.s   .c2
        move.l  d0,d5
.c2:    cmp.l   d6,d1
        bge.s   .c3
        move.l  d1,d6
.c3:    cmp.l   d7,d1
        ble.s   .c4
        move.l  d1,d7
.c4:    dbf     d3,.corner
        move.l  d4,d0                           ; left: rounded down
        bsr     fu_fine
        asr.l   #4,d0
        subq.l  #1,d0
        move.l  d0,d2
        move.w  d2,gb_left
        move.l  d5,d0                           ; right: up
        bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        addq.l  #1,d0
        sub.l   d2,d0
        move.l  d0,d3                           ; its width
        move.l  d7,d0                           ; top: up
        bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        addq.l  #1,d0
        move.l  d0,d2
        move.w  d2,gb_top
        move.l  d6,d0                           ; bottom: down
        bsr     fu_fine
        asr.l   #4,d0
        subq.l  #1,d0
        sub.l   d0,d2                           ; its height
        movem.l (sp)+,d4-d7
        bra     .sized

; A point D0, D1 of an outline (font units, y up) → as it is slanted (italic) and turned (gl_cos,
; gl_sin: anticlockwise)
turn_fu:
        movem.l d2-d4,-(sp)
        tst.w   lay_slant
        beq.s   .up
        move.l  d1,d2
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.up:    move.w  gl_cos,d3
        ext.l   d3
        move.w  gl_sin,d4
        ext.l   d4
        move.l  d0,d2                           ; across: x cos − y sin
        muls.l  d3,d2
        move.l  d1,-(sp)
        muls.l  d4,d1
        sub.l   d1,d2
        move.l  (sp)+,d1
        muls.l  d3,d1                           ; up: x sin + y cos
        muls.l  d4,d0
        add.l   d0,d1
        move.l  d2,d0
        add.l   #8192,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.l   #8192,d1
        asr.l   #8,d1
        asr.l   #6,d1
        movem.l (sp)+,d2-d4
        rts

; Letter D0 drawn at A0 (glyph_box's box)
render_glyph:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,a4
        move.w  gb_w,(a4)+
        move.w  gb_h,(a4)+
        move.w  gb_left,(a4)+
        move.w  gb_top,(a4)+
        tst.w   gb_w
        beq     .done
        bsr     clear_edges
        bsr     outline_of
        addq.l  #8,a0                           ; (past its box)
.cmd:   move.w  (a0)+,d0
        cmp.w   #1,d0
        beq.s   .move
        cmp.w   #2,d0
        beq.s   .line
        cmp.w   #3,d0
        beq.s   .quad
        bra.s   .closed                         ; 0 (or what it cannot be): its end
.move:  bsr     close_contour
        bsr     glyph_point
        move.l  d0,sx
        move.l  d1,sy
        move.l  d0,cx
        move.l  d1,cy
        move.w  #1,open_c
        bra.s   .cmd
.line:  bsr     glyph_point
        move.l  d0,d2
        move.l  d1,d3
        move.l  cx,d0
        move.l  cy,d1
        bsr     add_edge
        move.l  d2,cx
        move.l  d3,cy
        bra.s   .cmd
.quad:  bsr     glyph_point
        move.l  d0,qx
        move.l  d1,qy
        bsr     glyph_point
        move.l  d0,ex
        move.l  d1,ey
        bsr     quad_edges
        bra     .cmd
.closed:
        bsr     close_contour
        clr.w   ras_x0
        clr.w   ras_y0
        move.w  gb_w,ras_w
        move.w  gb_h,ras_h
        clr.w   ras_mode
        move.l  a4,ras_dest
        bsr     raster
        jsr     hollow_out                      ; (its edge alone, if letters are hollow)
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; A point of an outline at A0 (font units, y up) → D0, D1 in its picture (1/16 px, y down); A0 after it
glyph_point:
        tst.w   gl_rot
        beq.s   .level
        move.l  d2,-(sp)                        ; turned
        move.w  (a0)+,d0
        ext.l   d0
        move.w  (a0)+,d1
        ext.l   d1
        bsr     turn_fu
        bsr     fu_fine
        move.w  gb_left,d2
        ext.l   d2
        lsl.l   #4,d2
        sub.l   d2,d0
        move.l  d0,-(sp)
        move.l  d1,d0
        bsr     fu_fine
        move.w  gb_top,d1
        ext.l   d1
        lsl.l   #4,d1
        sub.l   d0,d1
        move.l  (sp)+,d0
        move.l  (sp)+,d2
        rts
.level: move.l  d2,-(sp)
        move.w  (a0)+,d0
        ext.l   d0
        tst.w   lay_slant                       ; italic: slanted, x + y × 13/64
        beq.s   .upright
        move.w  (a0),d2
        ext.l   d2
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.upright:
        bsr     fu_fine
        move.w  gb_left,d2
        ext.l   d2
        lsl.l   #4,d2
        sub.l   d2,d0
        move.l  d0,-(sp)
        move.w  (a0)+,d0
        ext.l   d0
        bsr     fu_fine
        move.w  gb_top,d1
        ext.l   d1
        lsl.l   #4,d1
        sub.l   d0,d1
        move.l  (sp)+,d0
        move.l  (sp)+,d2
        rts

; The letter D2 drawn with its pen at D0 across, base_px down, in the clip
draw_glyph:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d6                           ; the pen
        move.l  d2,d0
        bsr     get_glyph                       ; → A0 its picture, or 0
        cmp.l   #0,a0
        beq     .done
        move.l  ramp_at,a2                      ; (its text's ink on its ground)
        moveq   #0,d4
        move.w  (a0)+,d4                        ; its width, height
        moveq   #0,d5
        move.w  (a0)+,d5
        move.w  (a0)+,d0                        ; where it starts across from the pen
        move.w  (a0)+,d1                        ; its rows above the baseline
        tst.w   d4
        beq     .done
        tst.w   d5
        beq     .done
        ext.l   d0
        add.l   d0,d6                           ; its left
        move.w  base_px,d7
        ext.l   d7
        ext.l   d1
        sub.l   d1,d7                           ; its top
        moveq   #0,d2                           ; the columns seen: from …
        move.w  clip_l,d0
        ext.l   d0
        sub.l   d6,d0
        ble.s   .from
        move.l  d0,d2
.from:  move.w  clip_r,d3                       ; … up to
        ext.l   d3
        sub.l   d6,d3
        cmp.l   d4,d3
        ble.s   .upto
        move.l  d4,d3
.upto:  sub.l   d2,d3                           ; D3 how many
        ble.s   .done
        subq.l  #1,d3
        moveq   #0,d0                           ; the rows seen: from …
        move.w  clip_t,d0
        ext.l   d0
        sub.l   d7,d0
        ble.s   .top
        cmp.l   d5,d0
        bge.s   .done
        move.l  d0,d1
        mulu.l  d4,d1
        add.l   d1,a0                           ; (the rows above passed over)
        add.l   d0,d7
        sub.l   d0,d5
.top:   move.w  clip_b,d0                       ; … up to
        ext.l   d0
        sub.l   d7,d0
        ble.s   .done
        cmp.l   d5,d0
        bge.s   .rows
        move.l  d0,d5
.rows:  move.l  cv_base,a1                      ; the first pixel on the canvas
        move.l  d7,d0
        muls.l  cv_bpl,d0
        add.l   d0,a1
        add.l   d6,a1
        add.l   d2,a1
        add.l   d2,a0
        move.l  cv_bpl,a4
        subq.l  #1,d5
        moveq   #0,d0
        tst.w   under_max
        bne.s   .over
.row:   move.l  a0,a3
        move.l  a1,d7
        move.l  d3,d1
.col:   move.b  (a3)+,d0
        beq.s   .none
        move.b  (a2,d0.w),(a1)
.none:  addq.l  #1,a1
        dbf     d1,.col
        move.l  d7,a1
        add.l   a4,a1
        add.l   d4,a0
        dbf     d5,.row
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
.over:  move.l  a4,d2                           ; an underline's piece, laid over the one before it: a pixel
        lea     under_rev,a4                    ; is drawn only where what is there is less of the ink (under_rev:
.orow:  move.l  a0,a3                           ; how much of it each colour of its ramp is), so that a piece's
        move.l  a1,d7                           ; soft edge takes nothing from the line under it
        move.l  d3,d1
.ocol:  move.b  (a3)+,d0
        beq.s   .onone
        moveq   #0,d6
        move.b  (a1),d6
        cmp.b   (a4,d6.w),d0
        bls.s   .onone
        move.b  (a2,d0.w),(a1)
.onone: addq.l  #1,a1
        dbf     d1,.ocol
        move.l  d7,a1
        add.l   d2,a1
        add.l   d4,a0
        dbf     d5,.orow
        bra.s   .done

; ── Outlines filled ──────────────────────────────────────────────────────────

clear_edges:
        clr.w   nedges
        clr.w   nflats
        move.l  #edges,edge_at
        clr.w   open_c
        move.l  #$7FFFFFFF,e_top
        move.l  #$7FFFFFFF,e_left
        move.l  #$80000000,e_bot
        move.l  #$80000000,e_right
        rts

; A contour being drawn: closed, from where it is back to where it began
close_contour:
        tst.w   open_c
        beq.s   .done
        movem.l d0-d3,-(sp)
        move.l  cx,d0
        move.l  cy,d1
        move.l  sx,d2
        move.l  sy,d3
        bsr     add_edge
        movem.l (sp)+,d0-d3
        clr.w   open_c
.done:  rts

; An edge from D0, D1 to D2, D3 (1/16 px) for the outline (none if it is level)
add_edge:
        cmp.l   d1,d3
        beq.s   .flat
        movem.l d0-d4/a0,-(sp)
        moveq   #1,d4
        cmp.l   d1,d3
        bgt.s   .down
        exg     d0,d2
        exg     d1,d3
        moveq   #-1,d4
.down:  cmp.w   #MAX_EDGES,nedges
        bhs.s   .full
        move.l  edge_at,a0
        move.l  d1,(a0)+                        ; E_Y0
        move.l  d3,(a0)+                        ; E_Y1
        move.l  d0,(a0)+                        ; E_X0
        move.l  d2,(a0)+                        ; E_X1
        move.w  d4,(a0)+                        ; E_DIR
        addq.l  #2,a0
        move.l  a0,edge_at
        addq.w  #1,nedges
        cmp.l   e_top,d1                        ; its bounds
        bge.s   .top
        move.l  d1,e_top
.top:   cmp.l   e_bot,d3
        ble.s   .bot
        move.l  d3,e_bot
.bot:   cmp.l   d2,d0
        ble.s   .lr
        exg     d0,d2
.lr:    cmp.l   e_left,d0
        bge.s   .left
        move.l  d0,e_left
.left:  cmp.l   e_right,d2
        ble.s   .full
        move.l  d2,e_right
.full:  movem.l (sp)+,d0-d4/a0
        rts
.flat:  tst.w   flat_keep                       ; level: nothing to fill by, but a picture's line is
        beq.s   .none                           ; kept to be drawn (stroke_edges)
        cmp.w   #MAX_FLATS,nflats
        bhs.s   .none
        movem.l d4/a0,-(sp)
        move.w  nflats,d4
        mulu.w  #12,d4
        lea     flats,a0
        add.l   d4,a0
        move.l  d0,(a0)+
        move.l  d2,(a0)+
        move.l  d1,(a0)
        addq.w  #1,nflats
        movem.l (sp)+,d4/a0
.none:  rts

; A quadratic curve from cx, cy by qx, qy to ex, ey as edges (cx, cy left at its end)
quad_edges:
        movem.l d0-d7,-(sp)
        move.l  cx,d0                           ; how far its control is from the chord's middle:
        add.l   ex,d0                           ; a step for each half pixel of it
        asr.l   #1,d0
        sub.l   qx,d0
        bpl.s   .ax
        neg.l   d0
.ax:    move.l  cy,d1
        add.l   ey,d1
        asr.l   #1,d1
        sub.l   qy,d1
        bpl.s   .ay
        neg.l   d1
.ay:    cmp.l   d1,d0
        bhs.s   .big
        move.l  d1,d0
.big:   lsr.l   #3,d0
        addq.l  #1,d0
        cmp.l   #16,d0
        bls.s   .steps
        moveq   #16,d0
.steps: move.l  d0,q_n
        move.l  cx,lx
        move.l  cy,ly
        moveq   #1,d7
.step:  move.l  q_n,d6                          ; ((n−i)² P0 + 2i(n−i) P1 + i² P2) / n²
        sub.l   d7,d6
        move.l  d6,d4
        mulu.l  d6,d4
        move.l  d6,d5
        mulu.l  d7,d5
        add.l   d5,d5
        move.l  d7,d6
        mulu.l  d7,d6
        move.l  q_n,d3
        mulu.l  d3,d3
        move.l  cx,d0
        muls.l  d4,d0
        move.l  qx,d1
        muls.l  d5,d1
        add.l   d1,d0
        move.l  ex,d1
        muls.l  d6,d1
        add.l   d1,d0
        divs.l  d3,d0
        move.l  d0,d2
        move.l  cy,d0
        muls.l  d4,d0
        move.l  qy,d1
        muls.l  d5,d1
        add.l   d1,d0
        move.l  ey,d1
        muls.l  d6,d1
        add.l   d1,d0
        divs.l  d3,d0
        move.l  d0,d3
        move.l  lx,d0
        move.l  ly,d1
        bsr     add_edge
        move.l  d2,lx
        move.l  d3,ly
        addq.l  #1,d7
        cmp.l   q_n,d7
        bls     .step
        move.l  ex,cx
        move.l  ey,cy
        movem.l (sp)+,d0-d7
        rts

; The edges filled, non-zero: rows ras_y0 … ras_y0 + ras_h − 1, ras_w pixels from ras_x0, each
; pixel sampled 4 × 4; each row out by emit. The edges sorted by their tops first: each sample row
; then looks only at those it crosses (the active ones)
raster: movem.l d0-d7/a0-a5,-(sp)
        tst.w   nedges
        beq     .done
        lea     edges,a0                        ; the edges in order of their tops (insertion sort)
        lea     eorder,a1
        moveq   #0,d3                           ; D3 how many sorted
.sort:  cmp.w   nedges,d3
        bhs.s   .sorted
        move.l  E_Y0(a0),d0
        lea     (a1,d3.l*4),a2
        move.l  d3,d1
.ins:   tst.l   d1
        beq.s   .put
        move.l  -4(a2),a3
        cmp.l   E_Y0(a3),d0
        bge.s   .put
        move.l  a3,(a2)
        subq.l  #4,a2
        subq.l  #1,d1
        bra.s   .ins
.put:   move.l  a0,(a2)
        lea     E_SIZE(a0),a0
        addq.l  #1,d3
        bra.s   .sort
.sorted:
        lea     acc,a1                          ; the row's coverage: cleared once, then only where used
        move.w  ras_w,d0
        subq.w  #1,d0
.clear: clr.b   (a1)+
        dbf     d0,.clear
        move.w  ras_w,acc_min
        move.w  #-1,acc_max
        lea     eorder,a4                       ; A4 the next edge to become active
        move.w  nedges,d0
        lea     (a4,d0.w*4),a5                  ; A5 after the last
        lea     active,a3                       ; A3 the active edges, D6 how many (×4 below)
        moveq   #0,d6
        moveq   #0,d7
        move.w  ras_y0,d7                       ; D7 the row
        moveq   #0,d0
        move.w  ras_h,d0
        add.l   d7,d0
        move.l  d0,ras_end
.row:   cmp.l   ras_end,d7
        bge     .done
        moveq   #0,d5                           ; D5 the sample down (0–3)
.sample:
        move.l  d7,d4
        lsl.l   #4,d4
        tst.w   ras_mode
        beq.s   .four
        addq.l  #8,d4                           ; a picture: once a row, through its pixels' middles,
        move.l  d7,ras_row                      ; painted at once (no smooth edges: none needed)
        bra.s   .add
.four:  move.l  d5,d0
        lsl.l   #2,d0
        add.l   d0,d4
        addq.l  #2,d4                           ; D4 = row × 16 + 2 + sample × 4
.add:   cmp.l   a5,a4                           ; those that start by here: active
        bhs.s   .added
        move.l  (a4),a0
        cmp.l   E_Y0(a0),d4
        blt.s   .added
        cmp.w   #MAX_ACTIVE,d6
        bhs.s   .added
        move.l  a0,(a3,d6.w*4)
        addq.w  #1,d6
        addq.l  #4,a4
        bra.s   .add
.added: lea     cross,a2                        ; those it crosses, in order across; those ended dropped
        moveq   #0,d3
        moveq   #0,d2
.edge:  cmp.w   d6,d2
        bhs.s   .crossed
        move.l  (a3,d2.w*4),a0
        cmp.l   E_Y1(a0),d4
        blt.s   .live
        subq.w  #1,d6                           ; ended: the last put in its place
        move.l  (a3,d6.w*4),(a3,d2.w*4)
        bra.s   .edge
.live:  move.l  d4,d0
        sub.l   E_Y0(a0),d0
        move.l  E_X1(a0),d1
        sub.l   E_X0(a0),d1
        muls.l  d1,d0
        move.l  E_Y1(a0),d1
        sub.l   E_Y0(a0),d1
        divs.l  d1,d0
        add.l   E_X0(a0),d0                     ; where across
        cmp.w   #MAX_CROSS,d3
        bhs.s   .next
        move.l  d3,d1
        movem.l a0,-(sp)
        lea     (a2,d1.l*8),a0
.cins:  tst.l   d1
        beq.s   .cput
        cmp.l   -8(a0),d0
        bge.s   .cput
        move.l  -8(a0),(a0)
        move.l  -4(a0),4(a0)
        subq.l  #8,a0
        subq.l  #1,d1
        bra.s   .cins
.cput:  move.l  d0,(a0)
        move.l  (sp),a1
        move.w  E_DIR(a1),4(a0)
        movem.l (sp)+,a0
        addq.l  #1,d3
.next:  addq.w  #1,d2
        bra.s   .edge
.crossed:
        moveq   #0,d2                           ; the spans where it winds round
        lea     cross,a2
        subq.l  #1,d3
        ble.s   .sampled
.span:  add.w   4(a2),d2
        beq.s   .nextc
        move.l  (a2),d0
        move.l  8(a2),d1
        bsr     span
.nextc: addq.l  #8,a2
        subq.l  #1,d3
        bne.s   .span
.sampled:
        tst.w   ras_mode
        bne.s   .rowed
        addq.l  #1,d5
        cmp.l   #4,d5
        blo     .sample
        move.l  d7,d0
        bsr     emit
.rowed: addq.l  #1,d7
        bra     .row
.done:  movem.l (sp)+,d0-d7/a0-a5
        rts

; A span from D0 to D1 across (1/16 px) of a sample row added to acc, in quarter pixels (acc_min,
; acc_max: the pixels it touched)
span:   tst.w   ras_mode
        bne     span_paint
        movem.l d0-d4/a1,-(sp)
        addq.l  #2,d0
        asr.l   #2,d0
        addq.l  #2,d1
        asr.l   #2,d1
        move.w  ras_x0,d2
        ext.l   d2
        lsl.l   #2,d2
        sub.l   d2,d0
        sub.l   d2,d1
        moveq   #0,d2
        move.w  ras_w,d2
        lsl.l   #2,d2
        tst.l   d0
        bpl.s   .from
        moveq   #0,d0
.from:  cmp.l   d2,d1
        ble.s   .upto
        move.l  d2,d1
.upto:  cmp.l   d1,d0
        bge.s   .done
        lea     acc,a1
        move.l  d0,d3
        asr.l   #2,d3                           ; its first pixel
        move.l  d1,d4
        subq.l  #1,d4
        asr.l   #2,d4                           ; its last
        cmp.w   acc_min,d3
        bge.s   .min
        move.w  d3,acc_min
.min:   cmp.w   acc_max,d4
        ble.s   .max
        move.w  d4,acc_max
.max:   move.l  d1,d4
        asr.l   #2,d4                           ; (the pixel its end is in)
        cmp.l   d3,d4
        bne.s   .wide
        sub.l   d0,d1
        add.b   d1,(a1,d3.l)
        bra.s   .done
.wide:  and.l   #3,d0
        moveq   #4,d2
        sub.l   d0,d2
        add.b   d2,(a1,d3.l)
        addq.l  #1,d3
.mid:   cmp.l   d4,d3
        bge.s   .end
        addq.b  #4,(a1,d3.l)
        addq.l  #1,d3
        bra.s   .mid
.end:   and.l   #3,d1
        beq.s   .done
        add.b   d1,(a1,d4.l)
.done:  movem.l (sp)+,d0-d4/a1
        rts

; A span from D0 to D1 across (1/16 px) of row ras_row of a picture: the pixels whose middles are in
; it painted pic_colour
span_paint:
        movem.l d0-d3/a1,-(sp)
        addq.l  #7,d0
        asr.l   #4,d0                           ; its first pixel
        addq.l  #7,d1
        asr.l   #4,d1                           ; after its last
        moveq   #0,d2
        move.w  ras_x0,d2
        cmp.l   d2,d0
        bge.s   .from
        move.l  d2,d0
.from:  add.w   ras_w,d2
        cmp.l   d2,d1
        ble.s   .upto
        move.l  d2,d1
.upto:  sub.l   d0,d1
        ble.s   .done
        move.l  pic_bm,a1
        move.l  ras_row,d2
        mulu.w  pic_dw,d2
        add.l   d2,a1
        add.l   d0,a1
        move.b  pic_colour,d3
        subq.l  #1,d1
.fill:  move.b  d3,(a1)+
        dbf     d1,.fill
.done:  movem.l (sp)+,d0-d3/a1
        rts

; Row D0 filled (acc): a letter's bytes put at ras_dest, or a picture's pixels painted pic_colour;
; acc cleared again where it was used
emit:   movem.l d0-d3/a0-a1,-(sp)
        tst.w   ras_mode
        bne.s   .paint
        lea     acc,a0                          ; a letter: the whole row
        move.w  ras_w,d1
        subq.w  #1,d1
        move.l  ras_dest,a1
.copy:  move.b  (a0)+,d2
        cmp.b   #16,d2
        bls.s   .cp
        moveq   #16,d2
.cp:    move.b  d2,(a1)+
        dbf     d1,.copy
        move.l  a1,ras_dest
        bra.s   .clean
.paint: move.w  acc_max,d1                      ; a picture: the pixels touched
        sub.w   acc_min,d1
        bmi.s   .clean
        lea     acc,a0
        move.w  acc_min,d2
        ext.l   d2
        add.l   d2,a0
        move.l  pic_bm,a1
        move.l  d0,d3
        mulu.w  pic_dw,d3
        add.l   d3,a1
        move.w  ras_x0,d3
        ext.l   d3
        add.l   d3,a1
        add.l   d2,a1
        move.b  pic_colour,d3
.pix:   cmp.b   #8,(a0)+
        blo.s   .skip
        move.b  d3,(a1)
.skip:  addq.l  #1,a1
        dbf     d1,.pix
.clean: move.w  acc_max,d1                      ; acc cleared where it was used
        sub.w   acc_min,d1
        bmi.s   .reset
        lea     acc,a0
        move.w  acc_min,d2
        ext.l   d2
        add.l   d2,a0
.zero:  clr.b   (a0)+
        dbf     d1,.zero
.reset: move.w  ras_w,acc_min
        move.w  #-1,acc_max
        movem.l (sp)+,d0-d3/a0-a1
        rts
