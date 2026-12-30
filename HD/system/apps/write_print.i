; write_print.i — a text with letters in fonts on the printer, its pages as they are on the screen: every letter where
; it is there, as large as its points say. The fonts' letters are drawn from their outlines at the printer's finest
; dots (outline.s, printout.s); the typewriter's among them are printed by the printer itself, in its own letters, as
; they are in a text that has no others (print_doc). A page is printed from its top down: the lines between two
; pictures are one piece of it (pg_mem), a picture the next (prn_picture).

        text

; The text's pages, those chosen in the Print sheet → Z set: there was no memory for a page (nothing is printed)
print_pages:
        movem.l d0-d7/a0-a6,-(sp)
        jsr     po_ready
        moveq   #0,d0
        jsr     po_sized
        moveq   #15,d1                          ; the typewriter's letters' tops over their baseline: a laser's,
        tst.w   po_laser                        ; a 24-pin head's, one with nine pins'
        bne.s   .up
        moveq   #16,d1
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        moveq   #PRN_24PIN,d0
        and.l   HOST+HOST_RESULT,d0
        bne.s   .up
        moveq   #13,d1
.up:    move.w  d1,typed_up
        move.l  po_h,d1                         ; (and an empty row over it, two under it: pg_thin)
        addq.l  #3,d1
        mulu.l  po_w,d1
        jsr     wp_memory
        beq     .no
        move.l  d0,pg_mem
        moveq   #0,d0
        jsr     po_begin
        move.l  po_dpi,lk_dpi                   ; the letters as large as the printer's dots make them
        move.w  #-1,lk_key
        move.w  #1,under_max                    ; (a letter takes nothing of its neighbour where they overlap:
        lea     under_rev,a0                    ; half a dot covered or more is one)
        move.b  #7,(a0)
        move.b  #16,1(a0)
        lea     prn_black,a0
        tst.w   po_colour
        beq.s   .black
        moveq   #3,d0
        jsr     po_bytes
.black: moveq   #0,d7                           ; D7 the line
        clr.w   prn_page
.page:  addq.w  #1,prn_page
        lea     prn_crlf,a0                     ; over it: a line, its header, a line
        jsr     prn_str
        lea     hdr_buf,a0
        jsr     prn_centred
        lea     prn_crlf,a0
        jsr     prn_str
        move.l  po_dpi,d0
        lsr.l   #1,d0
        move.l  d0,pg_at
        clr.l   pg_used
        move.l  d7,d0
        jsr     page_of
        move.l  d0,pg_no
.piece: cmp.l   nlines,d7
        bhs.s   .foot
        move.l  d7,d0
        jsr     page_of
        cmp.l   pg_no,d0
        bne.s   .foot
        move.l  lhigh,a0
        tst.b   (a0,d7.l)
        beq.s   .picture
        bsr     pg_lines                        ; → D7 the line after them
        bra.s   .piece
.picture:
        move.l  pg_used,d0
        bsr     pg_y
        move.l  d0,d6
        bsr     pg_feed
        jsr     prn_pic_at
        move.l  d7,d0
        jsr     pic_line                        ; → D1 the lines it takes
        mulu.l  #LINE_H,d1
        add.l   d1,pg_used
        move.l  pg_used,d0
        bsr     pg_y
        move.l  d0,pg_at
        addq.l  #1,d7
        bra.s   .piece
.foot:  move.l  po_dpi,d0                       ; its footer, in the middle under it
        mulu.l  #59,d0
        divu.l  #6,d0
        bsr     pg_feed
        lea     ftr_buf,a0
        jsr     prn_centred
        lea     prn_ff,a0
        jsr     prn_str
        cmp.l   nlines,d7
        blo     .page
        move.l  pg_mem,a0
        rom     ROM_MEMFREE
        clr.w   under_max                       ; and as they were, for the screen
        move.l  #SCREEN_DPI,lk_dpi
        move.w  #-1,lk_key
        movem.l (sp)+,d0-d7/a0-a6
        move.w  #0,ccr
        rts
.no:    movem.l (sp)+,d0-d7/a0-a6
        cmp.w   d0,d0
        rts

; D0 of a page's lines used (72 an inch, as they are laid out) → D0 how far down the sheet that is, in the printer's
; dots: as far apart as the lines are printed, half an inch over the first
pg_y:   move.l  d1,-(sp)
        moveq   #2,d1
        add.w   spacing,d1
        mulu.l  d1,d0
        mulu.l  po_dpi,d0
        divu.l  #144,d0
        move.l  po_dpi,d1
        lsr.l   #1,d1
        add.l   d1,d0
        move.l  (sp)+,d1
        rts

; The paper on to D0 down the sheet
pg_feed:
        move.l  d0,-(sp)
        sub.l   pg_at,d0
        jsr     prn_feed
        move.l  (sp)+,d0
        move.l  d0,pg_at
        rts

; The lines from D7 on, up to a picture or the page's end, printed → D7 the line after them
pg_lines:
        movem.l d0-d6/a0-a4,-(sp)
        move.l  pg_used,d0
        bsr.s   pg_y
        move.l  d0,pg_top
        bsr.s   pg_feed
        move.l  d7,pg_first
        move.l  d7,d6
        move.l  pg_used,d5
.how:   cmp.l   nlines,d6                       ; how many, and how far down they go
        bhs.s   .many
        move.l  d6,d0
        jsr     page_of
        cmp.l   pg_no,d0
        bne.s   .many
        move.l  lhigh,a0
        moveq   #0,d0
        move.b  (a0,d6.l),d0
        beq.s   .many
        add.l   d0,d5
        addq.l  #1,d6
        bra.s   .how
.many:  move.l  d6,pg_last
        move.l  d5,d0
        bsr     pg_y
        sub.l   pg_top,d0
        move.l  d0,po_h
        move.w  d0,clip_b
        addq.l  #3,d0
        mulu.l  po_w,d0
        lsr.l   #2,d0
        clr.w   clip_l
        clr.w   clip_t
        move.l  po_w,d1
        move.w  d1,clip_r
        move.l  d1,cv_bpl
        move.l  pg_mem,a0
        add.l   a0,d1
        move.l  d1,cv_base
        move.l  d1,po_pix
.clear: clr.l   (a0)+
        subq.l  #1,d0
        bne.s   .clear
        move.l  pg_used,d5
        move.l  d5,pg_was
.each:  move.l  d5,d0                           ; the fonts' letters
        bsr     pg_base
        move.w  d0,base_px
        bsr     pg_drawn
        move.l  lhigh,a0
        moveq   #0,d0
        move.b  (a0,d7.l),d0
        add.l   d0,d5
        addq.l  #1,d7
        cmp.l   pg_last,d7
        blo.s   .each
        move.l  d5,pg_used
        tst.w   po_laser
        bne.s   .look
        bsr     pg_thin
.look:  jsr     po_look
        lea     po_dots,a0
        clr.b   (a0)+
        moveq   #PO_INKS-1,d1
.black: move.b  #1,(a0)+
        dbf     d1,.black
        clr.b   po_dots+3                       ; (pg_thin's)
        move.l  #pg_between,po_hook             ; and the typewriter's, each line's when the paper has come to it
        jsr     po_send
        clr.l   po_hook
        move.l  po_fed,d0
        add.l   d0,pg_at
        movem.l (sp)+,d0-d6/a0-a4
        rts

; The piece's strokes a dot thinner at each side, one dot at least: a pin's dot is as wide as nearly three of the
; paper's (216 an inch), and would make every letter bold. Across first, then what is left down (its dots taken 3)
pg_thin:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  po_pix,a0
        move.l  po_w,d4                         ; D4 a row
        move.l  po_h,d0
        mulu.l  d4,d0
        lea     (a0,d0.l),a1                    ; A1 its end
.scan:  cmp.l   a1,a0
        bhs.s   .across
        tst.l   (a0)+
        beq.s   .scan
        subq.l  #4,a0
.find:  tst.b   (a0)+
        beq.s   .find
.from:  lea     -1(a0),a2                       ; A2 a stroke's first dot
.run:   tst.b   (a0)+
        bne.s   .run
        subq.l  #1,a0                           ; A0 after its last
        move.l  a0,d0
        sub.l   a2,d0
        subq.l  #2,d0
        blo.s   .past                           ; (one: it stays)
        clr.b   -1(a0)
        tst.l   d0
        beq.s   .past
        clr.b   (a2)
.past:  move.l  a0,d0
        and.w   #3,d0
        beq.s   .scan
        tst.b   (a0)+
        beq.s   .past
        bra.s   .from
.across:
        move.l  po_pix,a0
        move.l  d4,d5
        neg.l   d5                              ; D5 the row over it, D6 two under
        move.l  d4,d6
        add.l   d6,d6
.four:  cmp.l   a1,a0
        bhs.s   .done
        tst.l   (a0)+
        beq.s   .four
        subq.l  #4,a0
        moveq   #4-1,d1
.dot:   btst    #0,(a0)
        beq.s   .next
        btst    #0,(a0,d5.l)
        beq.s   .top
        btst    #0,(a0,d4.l)                    ; its last, under another
        bne.s   .next
        bra.s   .take
.top:   btst    #0,(a0,d4.l)                    ; its first, over two more
        beq.s   .next
        btst    #0,(a0,d6.l)
        beq.s   .next
.take:  move.b  #3,(a0)
.next:  addq.l  #1,a0
        dbf     d1,.dot
        bra.s   .four
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Line D7, D0 of the page used before it → D0 its baseline, in dots from the piece's top
pg_base:
        movem.l d1/a0,-(sp)
        bsr     pg_y
        sub.l   pg_top,d0
        move.l  lbase,a0
        moveq   #0,d1
        move.b  (a0,d7.l),d1
        mulu.l  po_dpi,d1
        divu.l  #72,d1
        add.l   d1,d0
        movem.l (sp)+,d1/a0
        rts

; Line D7's letters: A0 the text, A1 its styles, A4 its looks, D0 its first byte, pg_end after its last, D4 how far
; across the sheet it begins (72000 an inch)
pg_line:
        move.l  d1,-(sp)
        move.l  d7,d0
        jsr     line_left
        moveq   #0,d4
        move.w  prn_margin,d4
        mulu.w  #UNIT_LETTER,d4
        add.l   d0,d4
        move.l  d7,d0
        jsr     line_span
        move.l  text,a0
        cmp.l   d0,d1
        beq.s   .ends
        cmp.b   #10,-1(a0,d1.l)                 ; (its paragraph's end: no letter)
        bne.s   .ends
        subq.l  #1,d1
.ends:  move.l  d1,pg_end
        move.l  styles,a1
        move.l  looks,a4
        move.l  (sp)+,d1
        rts

; Line D7's letters in fonts drawn, on base_px
pg_drawn:
        movem.l d0-d7/a0-a4,-(sp)
        bsr.s   pg_line
        lea     pg_ramp,a2
        move.l  a2,ramp_at
.each:  cmp.l   pg_end,d0
        bhs     .done
        cmp.l   #8*72000,d4                     ; (past the sheet's edge)
        bhs     .done
        jsr     key_at
        move.w  d1,d6                           ; D6 its look and style
        jsr     use_key
        move.l  d0,d5                           ; D5 it
        jsr     letter_w                        ; → D3, D0 the next
        tst.w   lk_pt
        beq.s   .past
        movem.l d0/d3,-(sp)
        move.l  d5,d0
        jsr     glyph_at                        ; → D2
        move.l  d4,d0
        bsr     pg_x
        move.l  d0,d5                           ; D5 where it is, in dots
        tst.l   d2
        bmi.s   .line
        jsr     draw_glyph
        tst.w   lk_fat                          ; no bold of its own: again and again, a dot or two apart
        beq.s   .line
        move.l  gl_em,d1
        divu.l  #16*24,d1                       ; (D1 how much fatter)
        beq.s   .line
.fat:   addq.l  #1,d0
        jsr     draw_glyph
        subq.l  #1,d1
        bne.s   .fat
.line:  movem.l (sp)+,d0/d3
        btst    #2,d6
        beq.s   .past
        bsr.s   pg_under
.past:  add.l   d3,d4
        bra     .each
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; D0 across the sheet (72000 an inch) → D0 in dots
pg_x:   mulu.l  po_dpi,d0
        add.l   #36000,d0
        divu.l  #72000,d0
        rts

; The line under a letter D3 wide (72000 an inch) at D4: from dot D5 to where the next one is
pg_under:
        movem.l d0-d5/a0,-(sp)
        move.l  d4,d0
        add.l   d3,d0
        bsr.s   pg_x
        cmp.l   po_w,d0
        bls.s   .in
        move.l  po_w,d0
.in:    sub.l   d5,d0
        ble.s   .done
        move.l  d0,d3                           ; D3 how wide
        move.l  gl_em,d4                        ; a fourteenth of the letters' size thick, as far under them
        divu.l  #16*14,d4
        bne.s   .thick
        moveq   #1,d4
.thick: moveq   #0,d1
        move.w  base_px,d1
        add.l   d4,d1
.row:   cmp.l   po_h,d1
        bhs.s   .done
        move.l  d1,d2
        mulu.l  po_w,d2
        add.l   d5,d2
        move.l  po_pix,a0
        add.l   d2,a0
        move.l  d3,d0
.dot:   move.b  #1,(a0)+
        subq.l  #1,d0
        bne.s   .dot
        addq.l  #1,d1
        subq.l  #1,d4
        bne.s   .row
.done:  movem.l (sp)+,d0-d5/a0
        rts

; po_send's, before the paper is fed to row D7 (it is at D5): the lines whose typewriter's letters begin there, or
; before it, printed → D5 where the paper is then
pg_between:
        movem.l d0-d4/d6-d7/a0-a4,-(sp)
        move.l  d7,d6                           ; D6 the row
.line:  move.l  pg_first,d7
        cmp.l   pg_last,d7
        bhs.s   .done
        move.l  pg_was,d0
        bsr     pg_base
        moveq   #0,d1                           ; (their tops so far over the baseline)
        move.w  typed_up,d1
        mulu.l  po_dpi,d1
        divu.l  #144,d1
        sub.l   d1,d0
        bpl.s   .from
        moveq   #0,d0
.from:  cmp.l   d6,d0
        bhi.s   .done
        cmp.l   d5,d0
        bhs.s   .on
        move.l  d5,d0
.on:    bsr.s   pg_typed
        move.l  lhigh,a0
        moveq   #0,d0
        move.b  (a0,d7.l),d0
        add.l   d0,pg_was
        addq.l  #1,pg_first
        bra.s   .line
.done:  movem.l (sp)+,d0-d4/d6-d7/a0-a4
        rts

; Line D7's letters that are the typewriter's, printed at row D0 of the piece (the paper is at D5) → D5 where it is
; then: it is fed only if there are any
pg_typed:
        movem.l d0-d4/d6-d7/a0-a4,-(sp)
        move.l  d0,pg_row
        clr.w   pg_style
        clr.l   pg_col                          ; the head: at the left
        clr.w   pg_any
        bsr     pg_line
.each:  cmp.l   pg_end,d0
        bhs     .done
        jsr     key_at
        jsr     use_key
        move.w  d1,d6
        move.l  d0,d2                           ; D2 it
        jsr     letter_w                        ; → D3, D0 the next
        tst.w   lk_pt
        bne     .past
        and.w   #B_STYLE,d6
        bne.s   .shown
        cmp.b   #' ',(a0,d2.l)                  ; (a space: nothing to print)
        beq     .past
.shown: move.l  d4,d1                           ; D1 the column it is at
        mulu.l  po_dpi,d1
        tst.w   po_laser
        bne.s   .fine
        move.l  d4,d1
        mulu.l  #240,d1
.fine:  divu.l  #72000,d1
        move.l  d1,-(sp)
        add.l   #24,d1                          ; (no room for it on the sheet)
        cmp.l   #8*240,d1
        movem.l (sp)+,d1
        bls.s   .fits
        tst.w   po_laser
        beq     .past
        cmp.l   #(8*300)-30,d1
        bhi     .past
.fits:  tst.w   pg_any
        bne.s   .there
        move.w  #1,pg_any
        move.l  d0,-(sp)                        ; the paper to its row
        move.l  pg_row,d0
        sub.l   d5,d0
        jsr     prn_feed
        move.l  pg_row,d5
        move.l  (sp)+,d0
.there: sub.l   pg_col,d1
        ble.s   .put
        bsr     pg_blank
.put:   movem.l d0/d3/d5/a1,-(sp)
        lea     prn_buf,a1
        move.w  pg_style,d5
        jsr     prn_style                       ; (D6's; → D5)
        move.w  d5,pg_style
.byte:  move.b  (a0,d2.l),(a1)+
        addq.l  #1,d2
        cmp.l   d0,d2
        blo.s   .byte
        move.l  a0,-(sp)
        move.l  a1,d0
        lea     prn_buf,a0
        sub.l   a0,d0
        jsr     po_bytes
        move.l  (sp)+,a0
        movem.l (sp)+,d0/d3/d5/a1
        moveq   #24,d1
        tst.w   po_laser
        beq.s   .wide
        moveq   #30,d1
.wide:  add.l   d1,pg_col
.past:  add.l   d3,d4
        bra     .each
.done:  tst.w   pg_any
        beq.s   .none
        lea     prn_buf,a1                      ; plain at its end, the head at the left
        move.l  d5,d4
        move.w  pg_style,d5
        moveq   #0,d6
        jsr     prn_style
        move.l  d4,d5
        move.b  #13,(a1)+
        move.l  a1,d0
        lea     prn_buf,a0
        sub.l   a0,d0
        jsr     po_bytes
.none:  movem.l (sp)+,d0-d4/d6-d7/a0-a4
        rts

; The head D1 columns on: as many empty ones (the finest there are, so what is after them is where it is to be)
pg_blank:
        movem.l d0-d1/a0-a1,-(sp)
        add.l   d1,pg_col
        lea     po_buf,a1
        move.b  #27,(a1)+
        move.b  #'*',(a1)+
        move.b  #3,(a1)
        tst.w   po_laser
        beq.s   .kind
        move.b  #30,(a1)
.kind:  addq.l  #1,a1
        move.b  d1,(a1)+
        move.l  d1,d0
        lsr.l   #8,d0
        move.b  d0,(a1)+
.each:  clr.b   (a1)+
        subq.l  #1,d1
        bne.s   .each
        lea     po_buf,a0
        move.l  a1,d0
        sub.l   a0,d0
        jsr     po_bytes
        movem.l (sp)+,d0-d1/a0-a1
        rts

lk_dpi:         dc.l    SCREEN_DPI              ; the pixels an inch the letters are drawn for
pg_ramp:        dc.b    0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1   ; a dot where half of it is covered
        even

        bss
        even
pg_mem:         ds.l    1                       ; the piece of a page being made
pg_no:          ds.l    1                       ; the page, as lpage has it
pg_at:          ds.l    1                       ; where the paper is, in dots from the sheet's top
pg_used:        ds.l    1                       ; how much of the page is used (72 an inch, as it is laid out)
pg_top:         ds.l    1                       ; the piece's top, down the sheet
pg_first:       ds.l    1                       ; its next line with the typewriter's letters still to be printed …
pg_was:         ds.l    1                       ; … what was used before that
pg_last:        ds.l    1                       ; the line after it
pg_end:         ds.l    1                       ; a line's end
pg_row:         ds.l    1
pg_col:         ds.l    1                       ; where the head is, in its finest columns
pg_style:       ds.w    1                       ; the printer's style
pg_any:         ds.w    1
typed_up:       ds.w    1                       ; the typewriter's letters' tops over their baseline (144 an inch)
        even
        text
