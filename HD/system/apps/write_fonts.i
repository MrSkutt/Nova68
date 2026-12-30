; write_fonts.i — Write's letters in outline fonts, of any size: each letter's look (its font and its size, a
; byte beside its style), the fonts read as they are needed, how wide letters are and how tall lines, and the
; letters drawn (outline.s). A letter whose look is 0 is the typewriter's: as wide as all others, drawn by the
; ROM and printed by the printer itself, as all letters once were (the others: write_print.i).

; ── Looks ───────────────────────────────────────────────────────────────────

; The look shown as the one in use → D0: what is chosen's first letter's, or what is typed's
shown_look:
        movem.l d1/a0,-(sp)
        bsr     sel_range
        beq.s   .typed
        move.l  text,a0
        cmp.b   #PIC_MARK,(a0,d0.l)             ; (a picture: it has none)
        beq.s   .typed
        move.l  looks,a0
        move.b  (a0,d0.l),d0
        and.l   #$FF,d0
        bra.s   .done
.typed: moveq   #0,d0
        move.w  tlook,d0
.done:  movem.l (sp)+,d1/a0
        rts

; Any letter in a font of its own? → Z set: none (all the typewriter's)
any_look:
        movem.l d0/a0,-(sp)
        move.l  looks,a0
        move.l  len,d0
        bra.s   .next
.each:  tst.b   (a0)+
        bne.s   .some
.next:  subq.l  #1,d0
        bpl.s   .each
        moveq   #0,d0
.some:  movem.l (sp)+,d0/a0
        rts

; Any letter (a picture is none) in a font of its own? → Z set: none
any_font:
        movem.l d0/a0-a1,-(sp)
        move.l  text,a1
        move.l  looks,a0
        move.l  len,d0
        bra.s   .next
.each:  cmp.b   #PIC_MARK,(a1)+
        beq.s   .on
        tst.b   (a0)
        bne.s   .some
.on:    addq.l  #1,a0
.next:  subq.l  #1,d0
        bpl.s   .each
        moveq   #0,d0
.some:  movem.l (sp)+,d0/a0-a1
        rts

; The look D0 changed as asked: ch_font (−1: as it is), ch_size (a size's place in the menu, −1: as it is) or
; ch_step (one larger or smaller) → D0. The typewriter has one size: its letters given another are Serif's
new_look:
        movem.l d1-d2/a0,-(sp)
        move.w  ch_font,d1
        bmi.s   .size
        beq.s   .plain
        and.w   #L_SIZE,d0
        lsl.w   #L_SHIFT,d1
        or.w    d1,d0
        bra.s   .done
.plain: moveq   #0,d0
        bra.s   .done
.size:  move.w  d0,d1
        and.w   #L_FONT,d1
        bne.s   .font
        moveq   #1<<L_SHIFT,d1                  ; (the typewriter's: Serif's)
.font:  and.w   #L_SIZE,d0
        bsr     size_rank
        move.w  ch_size,d2
        bpl.s   .rank
        move.w  d0,d2
        add.w   ch_step,d2
        bpl.s   .low
        moveq   #0,d2
.low:   cmp.w   #NSIZES-1,d2
        bls.s   .rank
        moveq   #NSIZES-1,d2
.rank:  move.w  d2,d0
        bsr     rank_size
        or.w    d1,d0
.done:  and.l   #$7F,d0
        movem.l (sp)+,d1-d2/a0
        rts

; A size (a look's: 0 is 12 points) → D0 its place among the sizes, the smallest first; and back
size_rank:
        cmp.w   #4,d0
        bhi.s   .done
        subq.w  #1,d0
        bpl.s   .done
        moveq   #4,d0
.done:  rts
rank_size:
        cmp.w   #4,d0
        bhi.s   .done
        beq.s   .std
        addq.w  #1,d0
        rts
.std:   moveq   #0,d0
.done:  rts

; Size D1 of the menu, or a size larger or smaller (D0 1, −1)
do_size:
        move.w  d1,ch_size
        move.w  #-1,ch_font
        clr.w   ch_step
        bra.s   do_look
do_step:
        move.l  d0,-(sp)                        ; (a picture chosen: it larger or smaller)
        jsr     pic_alone
        movem.l (sp)+,d0
        beq.s   .letters
        jmp     pic_step
.letters:
        move.w  d0,ch_step
        move.w  #-1,ch_size
        move.w  #-1,ch_font
        bra.s   do_look

; Font D1 of the menu: Typewriter, Serif, Sans, then those of system/fonts (list_fonts)
do_font:
        moveq   #0,d0
        move.w  d1,d0
        cmp.w   #3,d0
        blo.s   .have
        subq.w  #3,d0
        cmp.w   fl_n,d0
        bhs     none
        mulu.w  #FAM_NAME,d0
        lea     fl_names,a0
        add.l   d0,a0
        bsr     fam_of                          ; → D0 its number in this text
        bpl.s   .have
        bsr     beep
        move.l  #txt_fontsfull,msg
        bra     redraw_only
.have:  move.w  d0,ch_font
        move.w  #-1,ch_size
        clr.w   ch_step
        ; (on to do_look)

; The looks changed (new_look): the letters' that are chosen, or of those typed next
do_look:
        bsr     sel_range
        bne.s   .chosen
        moveq   #0,d0
        move.w  tlook,d0
        bsr     new_look
        move.w  d0,tlook
        move.l  cur,d1                          ; an empty paragraph: its own (its line as tall)
        move.l  text,a0
        cmp.b   #10,(a0,d1.l)
        bne     redraw_only
        tst.l   d1
        beq.s   .empty
        cmp.b   #10,-1(a0,d1.l)
        bne     redraw_only
.empty: moveq   #U_OTHER,d0
        bsr     remember
        move.l  looks,a0
        move.b  tlook+1,(a0,d1.l)
        move.w  tstyle,-(sp)                    ; (bold asked for before it stays so)
        bsr.s   .laid
        move.w  (sp)+,tstyle
        bra     redraw
.chosen:
        move.l  d0,d2
        moveq   #U_OTHER,d0
        bsr     remember
        move.l  looks,a0
        move.l  text,a1
.each:  cmp.b   #PIC_MARK,(a1,d2.l)             ; (a picture's is how large it is)
        beq.s   .on
        moveq   #0,d0
        move.b  (a0,d2.l),d0
        bsr     new_look
        move.b  d0,(a0,d2.l)
.on:    addq.l  #1,d2
        cmp.l   d1,d2
        blo.s   .each
.laid:  move.w  #1,modified
        bsr     mark_chosen
        bsr     layout
        bsr     take_style
        bra     redraw

; What is chosen (or the cursor's paragraph) to be laid out again
mark_chosen:
        movem.l d0-d1,-(sp)
        bsr     sel_range
        beq.s   .mark
        subq.l  #1,d1                           ; (the paragraph of its last letter the last)
.mark:  bsr     ed_mark
        movem.l (sp)+,d0-d1
        rts

; ── The fonts ───────────────────────────────────────────────────────────────

; The font whose file's name is A0 → D0 its number in this text: Serif's 1, Sans's 2, one of its own (a new
; one takes a free place, or one no letter has); −1, N set: no room
fam_of: movem.l d1-d3/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #1,d0
        lea     txt_serif_f,a1
        bsr     same_text
        beq     .done
        moveq   #2,d0
        lea     txt_sans_f,a1
        bsr     same_text
        beq     .done
        moveq   #3,d0
        lea     fam_names,a1
.own:   bsr     same_text
        beq.s   .done
        lea     FAM_NAME(a1),a1
        addq.w  #1,d0
        cmp.w   #NFAM,d0
        blo.s   .own
        moveq   #0,d2                           ; D2 the fonts letters have, a bit each
        move.l  text,a1
        move.l  looks,a0
        move.l  len,d1
        bra.s   .used
.look:  moveq   #0,d3
        move.b  (a0)+,d3
        cmp.b   #PIC_MARK,(a1)+
        beq.s   .used
        lsr.b   #L_SHIFT,d3
        bset    d3,d2
.used:  subq.l  #1,d1
        bpl.s   .look
        moveq   #0,d3
        move.w  tlook,d3
        lsr.w   #L_SHIFT,d3
        bset    d3,d2
        moveq   #3,d0
.free:  btst    d0,d2
        beq.s   .take
        addq.w  #1,d0
        cmp.w   #NFAM,d0
        blo.s   .free
        moveq   #-1,d0
        bra.s   .done
.take:  move.w  d0,d1
        subq.w  #3,d1
        mulu.w  #FAM_NAME,d1
        lea     fam_names,a1
        add.l   d1,a1
        moveq   #FAM_NAME-2,d1
.copy:  move.b  (a2)+,(a1)+
        beq.s   .taken
        dbf     d1,.copy
        clr.b   (a1)
.taken: bsr     forget_fonts                    ; (what was read for its place: read again as needed)
.done:  movem.l (sp)+,d1-d3/a0-a2
        tst.w   d0
        rts

; Font D0 of this text → A0 its file's name (empty: none)
fam_file:
        move.l  d0,-(sp)
        lea     txt_serif_f,a0
        cmp.w   #1,d0
        beq.s   .done
        lea     txt_sans_f,a0
        subq.w  #3,d0
        bmi.s   .done
        mulu.w  #FAM_NAME,d0
        lea     fam_names,a0
        add.l   d0,a0
.done:  move.l  (sp)+,d0
        rts

; Font D0 of this text → A0 its name as it is shown
fam_label:
        lea     txt_typewriter,a0
        tst.w   d0
        beq.s   .done
        lea     txt_serif,a0
        cmp.w   #1,d0
        beq.s   .done
        lea     txt_sans,a0
        cmp.w   #2,d0
        beq.s   .done
        bsr     fam_file
.done:  rts

; No font read: each is again when a letter needs it
forget_fonts:
        movem.l d0/a0,-(sp)
        lea     fam_have,a0
        moveq   #NFAM-1,d0
.have:  clr.b   (a0)+
        dbf     d0,.have
        lea     fonts,a0
        moveq   #(2*NFAM)-1,d0
.font:  clr.l   FN_DATA(a0)
        lea     FN_SIZE(a0),a0
        dbf     d0,.font
        move.l  font_mem,fmem_at
        move.w  #-1,lk_key
        bsr     flush_glyphs
        movem.l (sp)+,d0/a0
        rts

; Font D0's files read, if they are not: name.n68o and name_bold.n68o (FN_DATA stays 0 for one not there, or
; with no room for it)
need_font:
        movem.l d0-d3/a0-a3,-(sp)
        lea     fam_have,a0
        tst.b   (a0,d0.w)
        bne     .done
        st      (a0,d0.w)
        move.l  d0,d3                           ; D3 the font
        moveq   #0,d2                           ; D2 0 its upright, 1 its bold
.one:   move.w  d3,d0
        bsr     fam_file
        tst.b   (a0)
        beq     .next
        move.l  a0,a2
        lea     font_path,a1
        lea     fonts_dir,a0
        bsr     append
        move.l  a2,a0
        bsr     append
        tst.w   d2
        beq.s   .ext
        lea     txt_ubold,a0
        bsr     append
.ext:   lea     txt_n68o,a0
        bsr     append
        lea     font_path,a0
        move.l  fmem_at,a1
        move.l  font_mem,d1
        add.l   #FONT_MEM,d1
        sub.l   a1,d1                           ; what is left for them
        cmp.l   #64,d1
        bls.s   .next
        move.l  d1,-(sp)
        rom     ROM_LOAD
        move.l  (sp)+,d1
        cmp.l   #32,d0                          ; (not there, or not all of it)
        ble.s   .next
        cmp.l   d1,d0
        bhs.s   .next
        move.l  fmem_at,a1
        cmp.l   #"N68O",(a1)
        bne.s   .next
        move.w  d3,d1
        add.w   d1,d1
        add.w   d2,d1
        mulu.w  #FN_SIZE,d1
        lea     fonts,a3
        add.l   d1,a3
        move.l  a1,FN_DATA(a3)
        bsr     font_ready
        addq.l  #3,d0
        and.b   #$FC,d0
        add.l   d0,fmem_at
.next:  addq.w  #1,d2
        cmp.w   #2,d2
        blo     .one
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; The letters of key D1 (their look × 256 + their style) are those measured and drawn next: lay_font, lay_slant,
; gl_font, gl_em, lk_pt their points (0: the typewriter's), lk_fat 1 if its bold is drawn from its upright
use_key:
        cmp.w   lk_key,d1
        beq     .same
        movem.l d0-d3/a0,-(sp)
        move.w  d1,lk_key
        clr.w   lk_pt
        tst.w   plain                           ; (all the typewriter's, printed so)
        bne     .done
        move.w  d1,d2
        lsr.w   #8,d2                           ; D2 the look
        move.w  d2,d0
        lsr.w   #L_SHIFT,d0
        beq     .done
        bsr     need_font
        lea     fonts,a0
        move.w  d0,d3
        add.w   d3,d3                           ; D3 its upright
        move.w  d3,d0
        mulu.w  #FN_SIZE,d0
        tst.l   (a0,d0.l)
        bne.s   .upright
        moveq   #1,d0                           ; (not there: Serif)
        bsr     need_font
        moveq   #2,d3
        tst.l   FN_SIZE*2(a0)
        beq     .done                           ; (nor that: the typewriter's)
.upright:
        clr.w   lk_fat
        btst    #0,d1
        beq.s   .face
        move.w  d3,d0
        addq.w  #1,d0
        mulu.w  #FN_SIZE,d0
        move.w  #1,lk_fat
        tst.l   (a0,d0.l)
        beq.s   .face
        clr.w   lk_fat
        addq.w  #1,d3
.face:  move.w  d3,d0
        mulu.w  #FN_SIZE,d0
        add.l   d0,a0
        move.l  a0,lay_font
        clr.w   lay_slant
        btst    #1,d1
        beq.s   .up
        move.w  #1,lay_slant
        add.w   #2*NFAM,d3                      ; (its letters kept apart from the upright ones)
.up:    move.w  d3,gl_font
        and.w   #L_SIZE,d2
        lea     sz_pt,a0
        moveq   #0,d0
        move.b  (a0,d2.w),d0
        move.w  d0,lk_pt
        mulu.l  lk_dpi,d0                       ; 60 pixels an inch: 12 points are 10 (in sixteenths); printed, the
        add.l   d0,d0                           ; printer's dots
        divu.l  #9,d0
        move.l  d0,gl_em
.done:  movem.l (sp)+,d0-d3/a0
.same:  rts

; ── How wide, how tall ──────────────────────────────────────────────────────

; The letter at byte D0 (A0 the text, A1 its styles, A4 its looks) → D3 its width (72000 an inch), D0 after it
letter_w:
        cmp.b   #PIC_MARK,(a0,d0.l)
        beq.s   .picture
        tst.b   (a4,d0.l)
        bne.s   .own
.plain: move.l  #UNIT_LETTER,d3
        addq.l  #1,d0
        cmp.b   #$C0,-1(a0,d0.l)                ; (a letter of one byte)
        blo.s   .done
        move.w  d1,-(sp)
.skip:  move.b  (a0,d0.l),d1                    ; its later bytes
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .past
        addq.l  #1,d0
        bra.s   .skip
.past:  move.w  (sp)+,d1
.done:  rts
.own:   movem.l d1-d2/a2,-(sp)
        bsr     key_at
        bsr     use_key
        tst.w   lk_pt
        beq.s   .tw
        bsr     glyph_at                        ; → D2 its letter, D0 after it
        moveq   #0,d3
        tst.l   d2
        bmi.s   .none
        move.l  lay_font,a2
        move.l  FN_DATA(a2),a2
        move.w  18(a2,d2.w*8),d3                ; (of 1000 an em)
        mulu.w  lk_pt,d3
.none:  movem.l (sp)+,d1-d2/a2
        rts
.tw:    movem.l (sp)+,d1-d2/a2
        bra.s   .plain
.picture:
        move.l  d4,-(sp)
        jsr     pic_size
        move.l  (sp)+,d4
        addq.l  #1,d0
        rts

; Byte D0's look and style → D1 (use_key's)
key_at: moveq   #0,d1
        move.b  (a4,d0.l),d1
        lsl.w   #8,d1
        move.b  (a1,d0.l),d1
        and.w   #$FF00+B_STYLE,d1
        rts

; The letter at byte D0 (A0 the text) → D2 it in lay_font (−1 none), D0 after its bytes
glyph_at:
        moveq   #0,d2
        move.b  (a0,d0.l),d2
        bmi.s   .long
        addq.l  #1,d0
        move.l  a0,-(sp)
        move.l  lay_font,a0
        move.w  FN_LUT(a0,d2.w*2),d2
        ext.l   d2
        bpl.s   .have
        move.l  d0,-(sp)
        moveq   #'?',d0
        bsr     glyph_of
        move.l  d0,d2
        move.l  (sp)+,d0
.have:  move.l  (sp)+,a0
        rts
.long:  move.l  a0,-(sp)
        add.l   d0,a0
        bsr     utf8_next
        bsr     glyph_of
        move.l  d0,d2
        move.l  a0,d0
        move.l  (sp)+,a0
        sub.l   a0,d0
        rts

; Look D0 → D0 how far its line's top is above the baseline, D1 how far its foot is below it (pixels: 72 an
; inch down the page, a line of 12 points 15 of them, the typewriter's 12)
look_tall:
        and.w   #L_SIZE+L_FONT,d0
        beq.s   .tw
        tst.w   plain
        bne.s   .tw
        move.l  a0,-(sp)
        and.w   #L_SIZE,d0
        lea     sz_base,a0
        moveq   #0,d1
        move.b  NSIZES(a0,d0.w),d1
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        move.l  (sp)+,a0
        rts
.tw:    moveq   #TW_BASE,d0
        moveq   #LINE_H-TW_BASE,d1
        rts

; Line D0 → D0 where its letters begin, from the text's left (72000 an inch)
line_left:
        movem.l d1-d7/a0-a4,-(sp)
        move.l  lown,a0
        tst.b   (a0,d0.l)
        bne.s   .own
        bsr     x_off                           ; (the typewriter's: by whole letters)
        mulu.l  #UNIT_LETTER,d0
        bra.s   .done
.own:   move.l  lalign,a0
        moveq   #0,d7
        move.b  (a0,d0.l),d7
        beq.s   .left
        bsr     line_span
        move.l  text,a0
        move.l  styles,a1
        move.l  looks,a4
.trim:  cmp.l   d0,d1                           ; its letters, without the spaces after them
        bls.s   .width
        move.b  -1(a0,d1.l),d2
        cmp.b   #10,d2
        beq.s   .cut
        cmp.b   #' ',d2
        bne.s   .width
.cut:   subq.l  #1,d1
        bra.s   .trim
.width: moveq   #0,d2
.each:  cmp.l   d1,d0
        bhs.s   .all
        bsr     letter_w
        add.l   d3,d2
        bra.s   .each
.all:   move.w  cols,d0
        mulu.w  #UNIT_LETTER,d0
        sub.l   d2,d0
        bpl.s   .room
        moveq   #0,d0
.room:  cmp.b   #2,d7
        beq.s   .done
        lsr.l   #1,d0
        bra.s   .done
.left:  moveq   #0,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        rts

; Byte D1 in line D0 → D0 how far across it is, from the text's left (72000 an inch)
pos_x:  movem.l d1-d4/a0-a1/a4,-(sp)
        move.l  d0,d4
        bsr     line_left
        move.l  d0,d2
        move.l  lines,a0
        move.l  (a0,d4.l*4),d0
        move.l  text,a0
        move.l  styles,a1
        move.l  looks,a4
.each:  cmp.l   d1,d0
        bhs.s   .done
        bsr     letter_w
        add.l   d3,d2
        bra.s   .each
.done:  move.l  d2,d0
        movem.l (sp)+,d1-d4/a0-a1/a4
        rts

; The byte in line D0 nearest to D1 across (72000 an inch from the text's left) → D0 (the line's last at most)
pos_near:
        movem.l d1-d6/a0-a1/a4,-(sp)
        move.l  d0,d4
        bsr     line_left
        sub.l   d0,d1                           ; from its first letter
        move.l  d4,d0
        bsr     line_last
        move.l  d0,d5                           ; D5 as far as it may go
        move.l  lines,a0
        move.l  (a0,d4.l*4),d0
        move.l  text,a0
        move.l  styles,a1
        move.l  looks,a4
        moveq   #0,d2                           ; D2 how far across
.walk:  cmp.l   d5,d0
        bhs.s   .end
        move.l  d0,d6
        bsr     letter_w
        move.l  d3,d4
        lsr.l   #1,d4
        add.l   d2,d4
        cmp.l   d4,d1                           ; nearer to its left than to its right
        blt.s   .here
        add.l   d3,d2
        bra.s   .walk
.here:  move.l  d6,d0
        bra.s   .done
.end:   move.l  d5,d0
.done:  movem.l (sp)+,d1-d6/a0-a1/a4
        rts

; How far down the text D0 is (pixels) → D0 the line there
line_at_y:
        movem.l d1-d3/a0,-(sp)
        move.l  ltop,a0
        moveq   #0,d1
        move.l  nlines,d2
.half:  move.l  d2,d3
        sub.l   d1,d3
        cmp.l   #1,d3
        bls.s   .found
        lsr.l   #1,d3
        add.l   d1,d3
        cmp.l   (a0,d3.l*4),d0
        blt.s   .lower
        move.l  d3,d1
        bra.s   .half
.lower: move.l  d3,d2
        bra.s   .half
.found: move.l  d1,d0
        movem.l (sp)+,d1-d3/a0
        rts

; How far down the text line D0 starts → D0
y_of:   move.l  a0,-(sp)
        move.l  ltop,a0
        move.l  (a0,d0.l*4),d0
        move.l  (sp)+,a0
        rts

; The first line shown when the text's last is at the foot of the window → D0, and if it is a picture how much of it is
; past the top then → D1 (as far as it takes, by lines of the typewriter's)
max_top:
        movem.l d2-d3/a0-a1,-(sp)
        move.l  ltop,a0
        move.l  nlines,d0
        move.l  (a0,d0.l*4),d2
        moveq   #0,d3
        move.w  band,d3
        sub.l   d3,d2                           ; D2 how far down it may start
        subq.l  #1,d0
.up:    tst.l   d0
        ble.s   .done
        cmp.l   -4(a0,d0.l*4),d2
        bgt.s   .done
        subq.l  #1,d0
        bra.s   .up
.done:  moveq   #0,d1
        move.l  lhigh,a1
        cmp.l   (a0,d0.l*4),d2                  ; (the last line taller than the window)
        bgt.s   .in
        tst.l   d0                              ; or the line before it, if some of that fits as well
        beq.s   .all
        tst.b   -1(a1,d0.l)
        bne.s   .all
        cmp.l   (a0,d0.l*4),d2
        beq.s   .all
        subq.l  #1,d0
.in:    tst.b   (a1,d0.l)
        bne.s   .all
        move.l  d2,d1
        sub.l   (a0,d0.l*4),d1
        bmi.s   .none
        add.l   #LINE_H-1,d1
        divu.l  #LINE_H,d1
        mulu.l  #LINE_H,d1
        move.l  4(a0,d0.l*4),d3
        sub.l   (a0,d0.l*4),d3
        cmp.l   d3,d1
        blo.s   .all
        addq.l  #1,d0                           ; (all of it past the top: the next)
.none:  moveq   #0,d1
.all:   movem.l (sp)+,d2-d3/a0-a1
        rts

; Line D0's page → D0 (0 the first)
page_of:
        move.l  a0,-(sp)
        move.l  lpage,a0
        move.w  (a0,d0.l*2),d0
        and.l   #$FFFF,d0
        move.l  (sp)+,a0
        rts

; ── The lines: the text laid out on the page ────────────────────────────────

; What has changed since the text was laid out last (ed_on): from byte ed_from up to ed_to, as it is now. The
; paragraphs there are laid out again, and no others. D0 to D1 changed, as many bytes as before
ed_mark:
        move.w  #1,ed_on
        move.l  d0,ed_from
        move.l  d1,ed_to
        rts

; D1 bytes to be put in at D0
ed_put: movem.l d2,-(sp)
        tst.w   ed_on
        bne.s   .more
        move.w  #1,ed_on
        move.l  d0,ed_from
        move.l  d0,ed_to
.more:  cmp.l   ed_from,d0
        bhs.s   .from
        move.l  d0,ed_from
.from:  move.l  ed_to,d2
        cmp.l   d0,d2
        bhs.s   .to
        move.l  d0,d2
.to:    add.l   d1,d2
        move.l  d2,ed_to
        movem.l (sp)+,d2
        rts

; Bytes D0 to D1 to be taken out
ed_cut: movem.l d2,-(sp)
        tst.w   ed_on
        bne.s   .more
        move.w  #1,ed_on
        move.l  d0,ed_from
        move.l  d1,ed_to
.more:  cmp.l   ed_from,d0
        bhs.s   .from
        move.l  d0,ed_from
.from:  move.l  ed_to,d2
        cmp.l   d1,d2
        bhs.s   .past
        move.l  d1,d2
.past:  sub.l   d1,d2
        add.l   d0,d2
        move.l  d2,ed_to
        movem.l (sp)+,d2
        rts

; Where each line starts, each its paragraph's place, its height and its baseline; how far down the text it is
; and its page. All of the text, or if something was changed at one place (ed_on) the paragraphs there
layout: movem.l d0-d7/a0-a4,-(sp)
        move.w  #-1,lk_key
        lea     page_lines,a3                   ; how much a page holds: as many lines as its spacing gives the
        move.w  spacing,d1                      ; typewriter's, or as many as fill as much of it
        move.w  (a3,d1.w*2),d1
        mulu.w  #LINE_H,d1
        move.l  d1,la_room
        move.w  cols,d1
        mulu.w  #UNIT_LETTER,d1
        move.l  d1,la_wide                      ; how wide a line is
        move.l  text,a0
        move.l  styles,a1
        move.l  looks,a4
        tst.w   ed_on
        beq.s   .whole
        bsr     lay_near
        beq.s   .done
.whole: clr.w   words_ok                        ; (perhaps another text)
        lea     lines,a2
        lea     w_lines,a3
        moveq   #5-1,d0
.array: move.l  (a2)+,(a3)+
        dbf     d0,.array
        move.l  #LINES_MAX,la_max
        move.l  len,la_end
        moveq   #0,d0
        bsr     lay_run
        move.l  d7,nlines
        moveq   #0,d0
        bsr     lay_flow
.done:  clr.w   ed_on
        move.l  len,la_len
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The paragraphs of what has changed laid out again, the lines after them moved along → Z set; Z clear: too
; much of it (all to be laid out)
lay_near:
        move.l  ed_from,d0
        move.l  la_len,d1
        subq.l  #1,d1
        bmi     .no
        cmp.l   d1,d0
        bls.s   .in
        move.l  d1,d0
.in:    bsr     line_of                         ; (the lines as they were)
        move.l  lines,a2
.back:  tst.l   d0
        beq.s   .first
        move.l  (a2,d0.l*4),d1
        cmp.b   #10,-1(a0,d1.l)
        beq.s   .first
        subq.l  #1,d0
        bra.s   .back
.first: move.l  d0,d6                           ; D6 the first of them
        move.l  ed_to,d0
        bsr     para_end
        addq.l  #1,d0
        move.l  d0,la_end                       ; up to the next paragraph
        move.l  len,d4
        sub.l   la_len,d4                       ; D4 how much longer the text is
        move.l  nlines,d3                       ; D3 the first line after them, as it was
        cmp.l   len,d0
        bhs.s   .after
        sub.l   d4,d0
        bsr     line_of
        move.l  d0,d3
.after: lea     near_lines,a2                   ; laid out on their own first
        move.l  a2,w_lines
        add.l   #NEAR_MAX*4,a2
        move.l  a2,w_align
        add.l   #NEAR_MAX,a2
        move.l  a2,w_base
        add.l   #NEAR_MAX,a2
        move.l  a2,w_own
        add.l   #NEAR_MAX,a2
        move.l  a2,w_high
        move.l  #NEAR_MAX,la_max
        move.l  lines,a2
        move.l  (a2,d6.l*4),d0
        movem.l d3-d4/d6,-(sp)
        bsr     lay_run                         ; → D7 their lines, D0 as far as it came
        movem.l (sp)+,d3-d4/d6
        cmp.l   la_end,d0
        bne     .no
        move.l  d6,d2
        add.l   d7,d2                           ; D2 the first line after them, now
        move.l  nlines,d5
        sub.l   d3,d5                           ; D5 the lines after them
        move.l  d2,d1
        add.l   d5,d1
        cmp.l   #LINES_MAX,d1
        bhi     .no
        move.l  d1,nlines
        moveq   #0,d0                           ; (D0 0: no line another height, none more or fewer)
        cmp.l   d2,d3
        beq.s   .placed
        moveq   #1,d0
        lea     lines,a3                        ; more lines than they were, or fewer: those after them moved
        bsr     move_longs
        bsr     move_bytes
        bsr     move_bytes
        bsr     move_bytes
        bsr     move_bytes
.placed:
        tst.l   d4                              ; they start as much further on
        beq.s   .copy
        move.l  lines,a2
        lea     (a2,d2.l*4),a2
        bra.s   .next
.shift: add.l   d4,(a2)+
.next:  subq.l  #1,d5
        bpl.s   .shift
.copy:  lea     lines,a2                        ; and they in their place
        lea     w_lines,a3
        move.l  (a2)+,a0
        lea     (a0,d6.l*4),a0
        move.l  (a3)+,a1
        move.l  d7,d1
        bra.s   .ln
.lines: move.l  (a1)+,(a0)+
.ln:    subq.l  #1,d1
        bpl.s   .lines
        moveq   #4-1,d2
.bytes: move.l  (a2)+,a0
        add.l   d6,a0
        move.l  (a3)+,a1
        move.l  d7,d1
        bra.s   .bn
.byte:  tst.w   d2                              ; (the last of them, their heights: other than they were?)
        bne.s   .put
        move.b  (a1),d3
        cmp.b   (a0),d3
        beq.s   .put
        moveq   #1,d0
.put:   move.b  (a1)+,(a0)+
.bn:    subq.l  #1,d1
        bpl.s   .byte
        dbf     d2,.bytes
        tst.l   d0
        beq.s   .yes
        move.l  d6,d0
        bsr     lay_flow
.yes:   moveq   #0,d0
        rts
.no:    moveq   #1,d0
        rts

; The lines from D3 on, D5 of them, moved to be from D2 on, in the table whose address is at A3 (longs; or
; bytes): A3 the next table
move_longs:
        movem.l d5/a0-a1,-(sp)
        move.l  (a3)+,a1
        lea     (a1,d3.l*4),a0
        lea     (a1,d2.l*4),a1
        cmp.l   d3,d2
        bhi.s   .up
        bra.s   .dn
.down:  move.l  (a0)+,(a1)+
.dn:    subq.l  #1,d5
        bpl.s   .down
        bra.s   .done
.up:    lea     (a0,d5.l*4),a0
        lea     (a1,d5.l*4),a1
        bra.s   .un
.each:  move.l  -(a0),-(a1)
.un:    subq.l  #1,d5
        bpl.s   .each
.done:  movem.l (sp)+,d5/a0-a1
        rts
move_bytes:
        movem.l d1/a0-a1,-(sp)
        move.l  (a3)+,a1
        lea     (a1,d3.l),a0
        lea     (a1,d2.l),a1
        move.l  d5,d1
        cmp.l   d3,d2
        bhi.s   .up
        bsr     bytes_down
        bra.s   .done
.up:    bsr     bytes_up
.done:  movem.l (sp)+,d1/a0-a1
        rts

; D1 bytes from A0 moved to A1: further down the memory (the first of them first), or further up (the last first)
bytes_down:
        movem.l d1-d2/a0-a1,-(sp)
        move.l  d1,d2
        lsr.l   #2,d2
        bra.s   .ln
.long:  move.l  (a0)+,(a1)+
.ln:    subq.l  #1,d2
        bpl.s   .long
        and.w   #3,d1
        bra.s   .bn
.byte:  move.b  (a0)+,(a1)+
.bn:    dbf     d1,.byte
        movem.l (sp)+,d1-d2/a0-a1
        rts
bytes_up:
        movem.l d1-d2/a0-a1,-(sp)
        add.l   d1,a0
        add.l   d1,a1
        move.l  d1,d2
        lsr.l   #2,d2
        bra.s   .ln
.long:  move.l  -(a0),-(a1)
.ln:    subq.l  #1,d2
        bpl.s   .long
        and.w   #3,d1
        bra.s   .bn
.byte:  move.b  -(a0),-(a1)
.bn:    dbf     d1,.byte
        movem.l (sp)+,d1-d2/a0-a1
        rts

; The text (A0, its styles A1, its looks A4) from byte D0 up to la_end laid out in lines (w_lines …), la_max of
; them at most → D7 how many, D0 as far as it came. A line goes on at its last space before the letter it has no
; room for (the spaces after that hanging past it), or at that letter if it has none
lay_run:
        moveq   #0,d7
        clr.l   la_para                         ; (the paragraph's first line)
        move.l  w_lines,a2
        move.l  la_wide,d5
.line:  cmp.l   la_max,d7
        bhs     .done
        move.l  d0,(a2,d7.l*4)
        moveq   #0,d1                           ; how far across it is
        moveq   #-1,d2                          ; its last space
.char:  move.b  (a0,d0.l),d6
        cmp.b   #10,d6
        beq.s   .para
        cmp.b   #PIC_MARK,d6
        beq     .picture
        move.l  d0,d4                           ; D4 the letter
        bsr     letter_w                        ; → D3, D0 after it
        add.l   d1,d3
        cmp.l   d5,d3
        bls.s   .room
        cmp.b   #' ',d6                         ; full: spaces hang past it
        bne.s   .full
        tst.b   (a4,d4.l)                       ; (the typewriter's: as they always have, the word before
        beq.s   .char                           ; them on the next line if it ends just at the line's end)
        move.l  d4,d2
        bra.s   .char
.full:  tst.l   d1                              ; (wider than all of a line: there anyway)
        beq.s   .take
        move.l  d4,d0
        tst.l   d2
        bmi.s   .broken                         ; (no space: at this letter)
        move.l  d2,d0
        addq.l  #1,d0
.broken:
        bsr     line_made
        bra.s   .line
.room:  cmp.b   #' ',d6
        bne.s   .take
        move.l  d4,d2
.take:  move.l  d3,d1
        bra.s   .char
.para:  addq.l  #1,d0
        bsr     line_made
        move.b  -1(a1,d0.l),d3                  ; its lines take its place
        and.b   #A_MASK,d3
        lsr.b   #A_SHIFT,d3
        move.l  w_align,a3
        move.l  la_para,d6
.place: cmp.l   d7,d6
        bhs.s   .placed
        move.b  d3,(a3,d6.l)
        addq.l  #1,d6
        bra.s   .place
.placed:
        move.l  d6,la_para
        cmp.l   la_end,d0
        blo     .line
.done:  rts
.picture:
        cmp.l   (a2,d7.l*4),d0                  ; a line to itself: what is before it is one, what is after it the next
        bne     .broken
        addq.l  #1,d0
        cmp.b   #10,(a0,d0.l)
        beq     .para
        bra     .broken

; lay_run's: line D7 is the bytes from where it starts to D0: as tall as its tallest letters (a picture: 0, pic_line
; says). D7 the next
line_made:
        movem.l d0-d6/a3,-(sp)
        move.l  d0,d6                           ; D6 its end
        move.l  (a2,d7.l*4),d2                  ; D2 the byte
        moveq   #0,d3                           ; D3 above its baseline, D4 below it
        moveq   #0,d4
        moveq   #-1,d5                          ; D5 the look before it
        moveq   #0,d0
        move.l  w_own,a3
        cmp.b   #PIC_MARK,(a0,d2.l)
        beq.s   .picture
        clr.b   (a3,d7.l)
.each:  cmp.l   d6,d2
        bhs.s   .all
        move.b  (a4,d2.l),d0
        cmp.w   d5,d0
        beq.s   .next
        cmp.b   #10,(a0,d2.l)                   ; (a paragraph's end: only with nothing before it)
        bne.s   .letter
        cmp.l   (a2,d7.l*4),d2
        bne.s   .next
.letter:
        move.w  d0,d5
        beq.s   .tall
        tst.w   plain
        bne.s   .tall
        st      (a3,d7.l)
.tall:  bsr     look_tall
        cmp.l   d3,d0
        bls.s   .base
        move.l  d0,d3
.base:  cmp.l   d4,d1
        bls.s   .below
        move.l  d1,d4
.below: moveq   #0,d0
.next:  addq.l  #1,d2
        bra.s   .each
.all:   move.l  w_base,a3
        move.b  d3,(a3,d7.l)
        add.l   d4,d3
        move.l  w_high,a3
        move.b  d3,(a3,d7.l)
        movem.l (sp)+,d0-d6/a3
        addq.l  #1,d7
        rts
.picture:
        st      (a3,d7.l)
        bra.s   .all

; From line D0 on: how far down the text each is (ltop: after the last, how tall all of it is), and its page
lay_flow:
        movem.l d0-d4/d7/a1-a3,-(sp)
        move.l  ltop,a2
        move.l  lpage,a3
        move.l  lhigh,a1
        move.l  d0,d7
        moveq   #0,d1                           ; D1 how far down, D2 how much of the page is used, D3 the page
        moveq   #0,d2
        moveq   #0,d3
        tst.l   d7
        beq.s   .each
        move.l  (a2,d7.l*4),d1
        move.w  -2(a3,d7.l*2),d3
        move.l  d7,d4
.first: subq.l  #1,d4                           ; (its page's first line)
        bmi.s   .found
        cmp.w   (a3,d4.l*2),d3
        beq.s   .first
.found: addq.l  #1,d4                           ; from there: a picture takes as much of the page as its lines are
        move.l  d4,d7                           ; printed, not as it is on the screen
        move.l  (a2,d7.l*4),d1
        moveq   #0,d2
.each:  cmp.l   nlines,d7
        bhs.s   .end
        moveq   #0,d0
        move.b  (a1,d7.l),d0
        move.l  d1,(a2,d7.l*4)
        tst.b   d0
        beq.s   .picture
        add.l   d0,d1
.taken: tst.l   d2
        beq.s   .on
        move.l  d2,d4
        add.l   d0,d4
        cmp.l   la_room,d4                      ; no room for it: the next page's first
        bls.s   .on
        addq.w  #1,d3
        moveq   #0,d2
.on:    add.l   d0,d2
        move.w  d3,(a3,d7.l*2)
        addq.l  #1,d7
        bra.s   .each
.end:   move.l  d1,(a2,d7.l*4)
        movem.l (sp)+,d0-d4/d7/a1-a3
        rts
.picture:
        move.l  d1,d4
        move.l  d7,d0
        jsr     pic_line                        ; → D0 its height, D1 the lines it takes when it is printed
        add.l   d0,d4
        move.l  d1,d0
        mulu.l  #LINE_H,d0
        move.l  d4,d1
        bra.s   .taken

; ── Drawn ───────────────────────────────────────────────────────────────────

; Where the letters are drawn: the canvas, and what of it is the paper's
type_canvas:
        movem.l d0-d1/a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_base
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_bpl
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.w  paper_x,clip_l
        move.w  paper_x,d1
        add.w   paper_w,d1
        cmp.w   area_w,d1
        ble.s   .r1
        move.w  area_w,d1
.r1:    cmp.w   d0,d1
        ble.s   .r2
        move.w  d0,d1
.r2:    move.w  d1,clip_r
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.w  page_y0,clip_t
        move.w  page_y1,d1
        cmp.w   d0,d1
        ble.s   .foot
        move.w  d0,d1
.foot:  move.w  d1,clip_b
        movem.l (sp)+,d0-d1/a0
        rts

; Line D0 drawn: its letters in runs of the same look and style, what is chosen lit behind them
draw_line:
        move.l  a0,-(sp)
        move.l  lhigh,a0
        tst.b   (a0,d0.l)
        movem.l (sp)+,a0
        bne.s   .letters
        jmp     draw_pic_line
.letters:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d7
        bsr     line_y
        move.w  d1,ln_top
        move.l  lbase,a0
        moveq   #0,d2
        move.b  (a0,d7.l),d2
        add.w   d1,d2
        move.w  d2,base_px
        sub.w   #TW_BASE,d2                     ; (the typewriter's letters' top)
        move.w  d2,ln_y
        move.l  ltop,a0
        move.l  4(a0,d7.l*4),d2
        sub.l   (a0,d7.l*4),d2
        move.w  d2,ln_h
        move.l  d7,d0
        bsr     line_left
        move.l  d0,ln_u                         ; where across it is
        move.w  cols,d1                         ; (the spaces past its end: no more)
        addq.w  #2,d1
        mulu.w  #UNIT_LETTER,d1
        add.l   d1,d0
        move.l  d0,ln_stop
        bsr     sel_range
        move.l  d0,sel0
        move.l  d1,sel1
        move.l  d7,d0
        bsr     line_span                       ; → D0 its start, D1 its end
        move.l  d1,d7                           ; D7 the end drawn
        move.l  text,a0
        move.l  styles,a1
        move.l  looks,a4
        cmp.b   #10,-1(a0,d7.l)                 ; (its paragraph's end not drawn)
        bne.s   .run
        subq.l  #1,d7
.run:   cmp.l   d7,d0
        bhs.s   .end
        move.l  ln_u,d1
        cmp.l   ln_stop,d1
        bhs.s   .end
        move.l  d1,run_u
        move.l  d0,d4                           ; D4 where the run starts
        bsr     key_at
        move.w  d1,d6                           ; D6 its look and style
        bsr     is_chosen
        move.b  d1,d5                           ; D5 chosen or not
        lea     run_buf,a2
.take:  cmp.l   d7,d0
        bhs.s   .drawrun
        bsr     key_at
        cmp.w   d6,d1
        bne.s   .drawrun
        bsr     is_chosen
        cmp.b   d5,d1
        bne.s   .drawrun
        cmp.l   #run_buf+RUN_MAX-8,a2
        bhs.s   .drawrun
        move.l  d0,d2
        bsr     letter_w
        add.l   d3,ln_u
.copy:  move.b  (a0,d2.l),(a2)+
        addq.l  #1,d2
        cmp.l   d0,d2
        blo.s   .copy
        bra.s   .take
.drawrun:
        clr.b   (a2)
        bsr     draw_run
        bra.s   .run
.end:   cmp.l   d7,d0                           ; its paragraph's end chosen: a letter lit
        bne.s   .done
        cmp.b   #10,(a0,d7.l)
        bne.s   .done
        bsr     is_chosen
        tst.b   d1
        beq.s   .done
        move.l  ln_u,d0
        bsr     px_of
        move.w  d0,d1
        move.w  ln_top,d2
        subq.w  #1,d2
        moveq   #CELL,d3
        moveq   #0,d4
        move.w  ln_h,d4
        move.l  #C_SEL,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; D0 across the text (72000 an inch) → D0 the pixel in the window
px_of:  add.l   #UNIT_PX/2,d0
        divu.l  #UNIT_PX,d0
        add.w   text_x,d0
        rts

; Whether byte D0 is chosen → D1 = 1 or 0
is_chosen:
        moveq   #0,d1
        cmp.l   sel0,d0
        blo.s   .done
        cmp.l   sel1,d0
        bhs.s   .done
        moveq   #1,d1
.done:  rts

; The run of bytes D4 to D0 (also in run_buf) in the letters D6 (use_key's), D5 chosen, from run_u to ln_u
; across the text
draw_run:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,a3                           ; A3 its end
        move.w  d6,d1
        bsr     use_key
        move.l  run_u,d0
        bsr     px_of
        move.w  d0,ln_x
        move.w  d0,d7
        move.l  ln_u,d0
        bsr     px_of
        sub.w   d7,d0
        move.w  d0,d7                           ; D7 its width
        tst.b   d5
        beq.s   .ground
        move.w  ln_x,d1
        move.w  ln_top,d2
        subq.w  #1,d2
        move.w  d7,d3
        move.l  d4,-(sp)
        moveq   #0,d4
        move.w  ln_h,d4
        move.l  d5,-(sp)
        move.l  #C_SEL,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        move.l  (sp)+,d4
.ground:
        tst.w   lk_pt
        bne.s   .outline
        bsr     draw_typed
        bra     .done
.outline:
        lea     ink_ramp,a2                     ; a font's: each letter from its outline
        tst.b   d5
        beq.s   .ramp
        lea     sel_ramp,a2
.ramp:  move.l  a2,ramp_at
        move.l  d4,d0
        move.l  run_u,d5                        ; D5 where the letter is
.each:  cmp.l   a3,d0
        bhs.s   .under
        move.l  d0,d4
        bsr     glyph_at                        ; → D2 (−1: nothing), D0 after it
        move.l  d0,d1                           ; D1 the next letter
        tst.l   d2
        bmi.s   .next
        move.l  d5,d0
        bsr     px_of
        ext.l   d0
        bsr     draw_glyph
        tst.w   lk_fat                          ; (no bold of its own: twice, a pixel apart)
        beq.s   .next
        addq.l  #1,d0
        bsr     draw_glyph
.next:  move.l  d4,d0
        bsr     letter_w
        add.l   d3,d5
        move.l  d1,d0
        bra.s   .each
.under: btst    #2,d6                           ; underlined: a line under its baseline
        beq.s   .done
        moveq   #0,d4
        move.w  lk_pt,d4
        divu.w  #18,d4                          ; as thick as its letters are large
        and.l   #$FFFF,d4
        bne.s   .thick
        moveq   #1,d4
.thick: move.w  ln_x,d1
        move.w  base_px,d2
        addq.w  #1,d2
        add.w   d4,d2
        subq.w  #1,d2
        move.w  d7,d3
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; outline.s's own: where letter D0's place in the pool is kept → A1; the room it takes; nothing done to it
glyph_cell:
        bsr     find_slot
        lea     SL_TABLE(a1,d0.w*4),a1
        rts
pool_need:
        move.l  pool_at,d2
        add.l   d1,d2
hollow_out:
        rts

; ── Its menus of fonts and sizes ────────────────────────────────────────────

; The menus made: the fonts there are, ticked the one in use; the sizes as well. Only when it is another
type_menus:
        movem.l d0-d4/a0-a3,-(sp)
        bsr     shown_look
        cmp.w   menu_look,d0
        beq     .done
        move.w  d0,menu_look
        move.w  d0,d4                           ; D4 the look
        lsr.w   #L_SHIFT,d0
        moveq   #0,d1
        move.w  d0,d1
        sub.l   a2,a2                           ; A2 its file's name (0: the typewriter)
        tst.w   d0
        beq.s   .fonts
        bsr     fam_file
        move.l  a0,a2
.fonts: lea     fm_items,a3
        moveq   #0,d2
.font:  move.w  fl_n,d0
        addq.w  #3,d0
        cmp.w   d0,d2
        bhs.s   .listed
        move.w  d2,d3
        add.w   #M_FONT,d3
        move.w  d2,d0
        cmp.w   #3,d0
        bhs.s   .own
        cmp.w   d1,d0                           ; Typewriter, Serif, Sans
        bne.s   .n1
        or.w    #MENU_CHECKED,d3
.n1:    bsr     fam_label
        bra.s   .put
.own:   subq.w  #3,d0
        mulu.w  #FAM_NAME,d0
        lea     fl_names,a0
        add.l   d0,a0
        cmp.w   #3,d1
        blo.s   .put
        move.l  a2,a1
        bsr     same_text
        bne.s   .put
        or.w    #MENU_CHECKED,d3
.put:   move.w  d3,(a3)+
        move.l  a0,(a3)+
        addq.w  #1,d2
        bra.s   .font
.listed:
        move.w  #-1,(a3)
        lea     sz_items,a3
        moveq   #M_SIZE,d3
        moveq   #NSIZES-1,d2
.clear: move.w  d3,(a3)
        addq.w  #1,d3
        addq.l  #6,a3
        dbf     d2,.clear
        move.w  d4,d0
        and.w   #L_FONT,d4
        beq.s   .done                           ; (the typewriter's: one size)
        and.w   #L_SIZE,d0
        bsr     size_rank
        mulu.w  #6,d0
        lea     sz_items,a3
        or.w    #MENU_CHECKED,(a3,d0.w)
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; The popups of the band: the font and the size in use
draw_popups:
        movem.l d0-d5/a0-a1,-(sp)
        bsr     shown_look
        move.w  d0,d5
        lsr.w   #L_SHIFT,d0
        bsr     fam_label
        move.w  #FP_X,d1
        moveq   #5,d2
        moveq   #FP_W,d3
        moveq   #20,d4
        rom     ROM_GUIPOPUP
        and.w   #L_SIZE,d5
        lea     sz_pt,a0
        moveq   #0,d0
        move.b  (a0,d5.w),d0
        lea     num_buf2,a1
        bsr     number
        clr.b   (a1)
        lea     num_buf2,a0
        move.w  #SP_X,d1
        moveq   #SP_W,d3
        rom     ROM_GUIPOPUP
        movem.l (sp)+,d0-d5/a0-a1
        rts

; The band pressed at D5, D6: one of them → A0 its menu, D0 1; or 0
popup_hit:
        movem.l d1-d4,-(sp)
        move.w  #FP_X,d1
        moveq   #5,d2
        moveq   #FP_W,d3
        moveq   #20,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .size
        bsr     list_fonts                      ; (as they are now)
        move.w  #-1,menu_look
        bsr     type_menus
        lea     fm_items,a0
        bra.s   .hit
.size:  move.w  #SP_X,d1
        moveq   #SP_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .done
        lea     sz_items,a0
.hit:   moveq   #1,d0
.done:  movem.l (sp)+,d1-d4
        rts

; ── In its file ─────────────────────────────────────────────────────────────

; After all else in an .n68w: LOOK, how many fonts of its own, their names, then a look for each byte of the
; text; not there if all letters are the typewriter's. (A Write before it reads the rest, and leaves it.)
; To the file D3 → D0 0 (or below: not written)
looks_save:
        bsr     any_look
        bne.s   .some
        moveq   #0,d0
        rts
.some:  movem.l d1-d2/d4/a0-a2,-(sp)
        lea     look_buf,a1
        move.l  #"LOOK",(a1)+
        move.b  #NFAM-3,(a1)+
        moveq   #NFAM-3-1,d4
        lea     fam_names,a2
.name:  move.l  a2,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        lea     FAM_NAME(a2),a2
        dbf     d4,.name
        lea     look_buf,a0
        move.l  a1,d2
        sub.l   a0,d2
        move.l  d2,d4
        move.l  d3,d1
        rom     ROM_WRITE
        cmp.l   d4,d0
        bne.s   .not
        move.l  looks,a0
        move.l  len,d2
        move.l  d3,d1
        rom     ROM_WRITE
        cmp.l   len,d0
        bne.s   .not
        moveq   #0,d0
        bra.s   .done
.not:   moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/d4/a0-a2
        rts

; From A1 in the file read, up to A2 (len the text's bytes): its looks, if they are there → A1 after them
looks_load:
        movem.l d0-d3/a0-a3,-(sp)
        moveq   #0,d3
        lea     txt_look,a0
        moveq   #4-1,d0
.head:  cmp.l   a2,a1
        bhs     .done
        move.b  (a1)+,d1
        cmp.b   (a0)+,d1
        bne     .done
        dbf     d0,.head
        cmp.l   a2,a1
        bhs     .done
        move.b  (a1)+,d3                        ; D3 the names there
        moveq   #0,d2
.name:  cmp.w   d3,d2
        bhs.s   .names
        lea     name_buf,a0                     ; (one too long, or of a later Write's: passed over)
        moveq   #FAM_NAME-1,d0
.byte:  cmp.l   a2,a1
        bhs     .done
        move.b  (a1)+,d1
        tst.w   d0
        beq.s   .over
        move.b  d1,(a0)+
        subq.w  #1,d0
.over:  tst.b   d1
        bne.s   .byte
        clr.b   (a0)
        cmp.w   #NFAM-3,d2
        bhs.s   .skip
        move.w  d2,d0
        mulu.w  #FAM_NAME,d0
        lea     fam_names,a3
        add.l   d0,a3
        lea     name_buf,a0
.keep:  move.b  (a0)+,(a3)+
        bne.s   .keep
.skip:  addq.w  #1,d2
        bra.s   .name
.names: move.l  a2,d0
        sub.l   a1,d0
        cmp.l   len,d0
        blo.s   .done                           ; (not all of them: none)
        move.l  text,a3
        move.l  looks,a0
        move.l  len,d0
        bra.s   .next
.look:  move.b  (a1)+,d1
        cmp.b   #PIC_MARK,(a3)+                 ; (a picture's: how large it is)
        beq.s   .size
        and.b   #L_FONT+L_SIZE,d1
        move.b  d1,d2
        and.b   #L_FONT,d2
        bne.s   .put
        moveq   #0,d1
.put:   move.b  d1,(a0)+
.next:  subq.l  #1,d0
        bpl.s   .look
        move.l  a1,20(sp)                       ; (A1 after them)
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts
.size:  cmp.b   #100,d1
        bls.s   .put
        moveq   #0,d1
        bra.s   .put
