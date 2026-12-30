; write_picture.i — pictures in Write's text: a drawing of Draft's (an .n68d), a PNG, an .n68i, or what was copied in
; Draft, Paint, Solid, Folio or Calc. A picture is a letter of its own in the text (PIC_MARK), so it is chosen, cut,
; pasted, deleted and undone as any letter is. It has a line to itself, at its paragraph's place. The mark's style is
; the picture's number, and its look how wide it is, in hundredths of the text's width (0: its own size, a drawing's
; as large as on its own paper), so what is undone has the size it had.
;
; The pictures (wpics) are kept as their files are, a drawing only as its picture of lines (../vector.s), and made as
; large as they are shown when they are (wviews). They stay when they are no longer in the text, for what is undone;
; only those in it are saved. Printed, they are dots at the printer's finest (../printout.s) between the lines of
; letters: a picture takes whole lines, so those after it are where they were on the page.

        text

; ── Which it is, and how large ──────────────────────────────────────────────

; The mark at byte D0 → A3 its picture (WP_KIND 0: there is none)
pic_at: movem.l d1/a0,-(sp)
        move.l  styles,a0
        moveq   #0,d1
        move.b  (a0,d0.l),d1
        cmp.w   #WP_MAX,d1
        blo.s   .known
        moveq   #WP_MAX,d1                      ; (the one after the last: never any)
.known: mulu.w  #WP_SIZE,d1
        lea     wpics,a3
        add.l   d1,a3
        movem.l (sp)+,d1/a0
        rts

; How wide a line is → D5 (72000 an inch)
pic_line_wide:
        moveq   #0,d5
        move.w  cols,d5
        mulu.w  #UNIT_LETTER,d5
        rts

; The mark at byte D0 → D3 how wide its picture is (72000 an inch), D4 how high (72 an inch)
pic_size:
        movem.l d0-d1/d5/a0/a3,-(sp)
        bsr.s   pic_at
        bsr.s   pic_line_wide
        move.l  looks,a0
        moveq   #0,d1
        move.b  (a0,d0.l),d1
        tst.w   WP_KIND(a3)
        beq.s   .none
        move.l  WP_WIDE(a3),d3
        tst.w   d1
        beq.s   .own
        move.l  d5,d3
        mulu.l  d1,d3
        divu.l  #100,d3
.own:   cmp.l   d5,d3                           ; no wider than the text …
        bls.s   .fits
        move.l  d5,d3
.fits:  move.l  d3,d4
        mulu.l  WP_H(a3),d4
        divu.l  WP_W(a3),d4
        add.l   #500,d4
        divu.l  #1000,d4
        bne.s   .some
        moveq   #1,d4
.some:  cmp.l   #PIC_HIGH,d4                    ; … and no higher than a page
        bls.s   .done
        move.l  #PIC_HIGH*1000,d3
        mulu.l  WP_W(a3),d3
        divu.l  WP_H(a3),d3
        move.l  #PIC_HIGH,d4
        bra.s   .done
.none:  move.l  d5,d3
        divu.l  #3,d3
        moveq   #3*LINE_H,d4
.done:  movem.l (sp)+,d0-d1/d5/a0/a3
        rts

; Line D0, a picture's → D0 how tall it is (whole lines of the typewriter's), D1 how many lines of the page it takes,
; as far apart as they are printed
pic_line:
        movem.l d2-d4/a0,-(sp)
        move.l  lines,a0
        move.l  (a0,d0.l*4),d0
        bsr     pic_size
        move.l  d4,d0
        add.l   #LINE_H-1,d0
        divu.l  #LINE_H,d0
        lea     page_lines,a0
        move.w  spacing,d1
        moveq   #0,d2
        move.w  (a0,d1.w*2),d2
        mulu.l  d0,d2
        add.l   #PAGE_LINES-1,d2
        divu.l  #PAGE_LINES,d2
        move.l  d2,d1
        mulu.l  #LINE_H,d0
        movem.l (sp)+,d2-d4/a0
        rts

; Is all that is chosen one picture? → D0 its byte; Z set if not
pic_alone:
        movem.l d1-d2/a0,-(sp)
        jsr     sel_range
        move.l  d1,d2
        sub.l   d0,d2
        cmp.l   #1,d2
        bne.s   .not
        move.l  text,a0
        cmp.b   #PIC_MARK,(a0,d0.l)
        bne.s   .not
        moveq   #1,d2
        bra.s   .done
.not:   moveq   #0,d2
.done:  movem.l (sp)+,d1-d2/a0
        rts                                     ; (movem leaves the flags as they are)

; ── Drawn ───────────────────────────────────────────────────────────────────

; Line D0, a picture's, drawn; a frame round it if it is chosen, with a corner to drag if it is alone
draw_pic_line:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d7
        bsr     pic_box                         ; → D1, D2 its top left, D3 × D4, D0 its byte
        move.l  d0,d6
        movem.l d1-d4,wp_box
        bsr     pic_at
        tst.w   WP_KIND(a3)
        beq.s   .missing
        bsr     pic_view                        ; → A0
        beq.s   .missing
        rom     ROM_GFXPICTURE
        bra.s   .chosen
.missing:
        moveq   #C_SILVER,d5
        rom     ROM_GFXFRAME
        lea     txt_nopic,a0
        addq.l  #8,d1
        addq.l  #8,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.chosen:
        jsr     sel_range
        cmp.l   d0,d6
        blo.s   .done
        cmp.l   d1,d6
        bhs.s   .done
        sub.l   d0,d1
        move.l  d1,d7                           ; D7 1: it alone
        movem.l wp_box,d1-d4
        cmp.w   #4,dragging                     ; being made larger or smaller: as large as it will be
        bne.s   .frame
        cmp.l   rs_at,d6
        bne.s   .frame
        movem.l rs_box,d1-d4
.frame: subq.l  #1,d1
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        subq.l  #1,d1
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        rom     ROM_GFXFRAME
        cmp.l   #1,d7
        bne.s   .done
        add.l   d3,d1
        subq.l  #PIC_GRIP,d1
        add.l   d4,d2
        subq.l  #PIC_GRIP,d2
        moveq   #PIC_GRIP,d3
        moveq   #PIC_GRIP,d4
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Line D0, a picture's → D1, D2 its top left in the window, D3 × D4 its pixels, D0 its byte
pic_box:
        movem.l d5-d6/a0,-(sp)
        move.l  d0,d6
        jsr     line_y
        ext.l   d1
        move.l  d1,d2
        move.l  ltop,a0
        move.l  4(a0,d6.l*4),d5
        sub.l   (a0,d6.l*4),d5                  ; D5 how tall its line is
        move.l  d6,d0
        jsr     line_left
        jsr     px_of
        moveq   #0,d1
        move.w  d0,d1
        move.l  lines,a0
        move.l  (a0,d6.l*4),d0
        bsr     pic_size
        bsr.s   units_px
        sub.l   d4,d5
        asr.l   #1,d5
        add.l   d5,d2
        movem.l (sp)+,d5-d6/a0
        rts
; D3 across (72000 an inch), D4 down (72 an inch) → the pixels it is drawn in: as many an inch down as across, so that a
; circle is round. (The page has more down it, 72 to 60: there is a little room over it and under it that is not there on
; paper)
units_px:
        add.l   #UNIT_PX/2,d3
        divu.l  #UNIT_PX,d3
        bne.s   .some
        moveq   #1,d3
.some:  mulu.l  #5,d4
        addq.l  #3,d4
        divu.l  #6,d4
        bne.s   .high
        moveq   #1,d4
.high:  rts

; Picture A3 as large as D3 × D4 → A0 its pixels, Z set if there are none (no memory, or it cannot be read). Those
; seen last are kept
pic_view:
        movem.l d0-d7/a1-a2,-(sp)
        move.l  a3,d5                           ; D5 which it is
        addq.l  #1,wv_clock
        lea     wviews,a2
        moveq   #WV_MAX-1,d7
        sub.l   a1,a1                           ; A1 a place for it: a free one, or the one not seen for longest
        moveq   #-1,d6
.each:  tst.l   WV_PTR(a2)
        bne.s   .taken
        moveq   #0,d6
        move.l  a2,a1
        bra.s   .next
.taken: cmp.l   WV_PIC(a2),d5
        bne.s   .older
        cmp.w   WV_W(a2),d3
        bne.s   .older
        cmp.w   WV_H(a2),d4
        beq.s   .there
.older: cmp.l   WV_USED(a2),d6
        bls.s   .next
        move.l  WV_USED(a2),d6
        move.l  a2,a1
.next:  lea     WV_SIZE(a2),a2
        dbf     d7,.each
        move.l  a1,a2
        bsr.s   view_free
        move.l  d3,d1
        mulu.l  d4,d1
        bsr     wp_memory
        beq.s   .none
        move.l  d0,a1
        bsr     pic_render
        beq.s   .not
        move.l  a1,WV_PTR(a2)                   ; (now: wp_memory lets go of those there are)
        move.l  d5,WV_PIC(a2)
        move.w  d3,WV_W(a2)
        move.w  d4,WV_H(a2)
        bra.s   .there
.not:   move.l  a1,a0
        rom     ROM_MEMFREE
.none:  sub.l   a0,a0
        bra.s   .done
.there: move.l  wv_clock,WV_USED(a2)
        move.l  WV_PTR(a2),a0
.done:  movem.l (sp)+,d0-d7/a1-a2
        cmp.l   #0,a0
        rts

view_free:                                      ; (view A2 let go)
        movem.l d0/a0,-(sp)
        move.l  WV_PTR(a2),d0
        beq.s   .none
        clr.l   WV_PTR(a2)
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0/a0
        rts
views_free:                                     ; (all of them, and the picture read last)
        movem.l d0-d1/a0/a2,-(sp)
        lea     wviews,a2
        moveq   #WV_MAX-1,d1
.each:  bsr.s   view_free
        lea     WV_SIZE(a2),a2
        dbf     d1,.each
        clr.l   px_of_pic
        move.l  px_rgb,d0
        beq.s   .none
        clr.l   px_rgb
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0-d1/a0/a2
        rts

; Picture A3 made D3 × D4 in NovaOS's colours at A1 (0: see-through) → Z set if it could not be
pic_render:
        movem.l d0-d7/a0-a1,-(sp)
        cmp.w   #WPK_LINES,WP_KIND(a3)
        beq.s   .lines
        bsr     pic_decode
        beq.s   .no
        move.l  d3,d0
        move.l  d4,d1
        bsr     px_start
        moveq   #0,d5
.row:   move.l  d5,d0
        bsr     px_line
        bsr     px_cube                         ; (A1 on)
        addq.l  #1,d5
        cmp.l   d4,d5
        blo.s   .row
        bra.s   .yes
.lines: move.l  WP_FILE(a3),a0
        clr.w   vec_bold
        move.l  d3,d0
        move.l  d4,d1
        jsr     vec_draw
        beq.s   .no
        jsr     vec_screen
        mulu.l  d3,d1
        jsr     vec_map
.yes:   movem.l (sp)+,d0-d7/a0-a1
        move.w  #0,ccr
        rts
.no:    movem.l (sp)+,d0-d7/a0-a1
        cmp.w   d0,d0
        rts

; ── Pixels ──────────────────────────────────────────────────────────────────

; Picture A3, one of pixels, read → px_rgb, four bytes each: red, green, blue and how much of it is there. The last one
; read stays. Z set if it could not be
pic_decode:
        movem.l d0-d7/a0-a3,-(sp)
        cmp.l   px_of_pic,a3
        beq     .yes
        clr.l   px_of_pic
        move.l  px_rgb,d0
        beq.s   .empty
        clr.l   px_rgb
        move.l  d0,a0
        rom     ROM_MEMFREE
.empty: move.l  WP_W(a3),d5                     ; D5 × D6
        move.l  WP_H(a3),d6
        move.l  d5,d1
        mulu.l  d6,d1
        lsl.l   #2,d1
        bsr     wp_memory
        beq     .no
        move.l  d0,px_new                       ; (px_rgb when it is read: wp_memory lets go of what that has)
        cmp.w   #WPK_N68I,WP_KIND(a3)
        beq.s   .n68i
        move.l  WP_BYTES(a3),d1                 ; a PNG: from a copy, as it is not the same after it
        addq.l  #8,d1
        bsr     wp_memory
        beq     .free
        move.l  d0,a2
        move.l  d5,d1
        lsl.l   #3,d1
        addq.l  #1,d1
        mulu.l  d6,d1
        bsr     wp_memory
        beq.s   .copyfree
        move.l  d0,png_raw
        move.l  WP_FILE(a3),a0
        move.l  a2,a1
        move.l  WP_BYTES(a3),d1
        jsr     bytes_down
        move.l  a2,a0
        move.l  WP_BYTES(a3),d0
        move.l  px_new,a1
        jsr     png_decode
        move.l  d0,d7
        move.l  png_raw,a0
        rom     ROM_MEMFREE
        move.l  a2,a0
        rom     ROM_MEMFREE
        tst.l   d7
        bpl     .read
.free:  move.l  px_new,a0
        rom     ROM_MEMFREE
.no:    movem.l (sp)+,d0-d7/a0-a3
        cmp.w   d0,d0
        rts
.copyfree:
        move.l  a2,a0
        rom     ROM_MEMFREE
        bra.s   .free
.n68i:  move.l  WP_FILE(a3),a2
        lea     VID+VID_PALETTE,a0              ; each colour: NovaOS's own …
        lea     px_pal,a1
        move.w  #255,d0
.own:   move.l  (a0)+,d3
        lsl.l   #8,d3
        st      d3
        move.l  d3,(a1)+
        dbf     d0,.own
        lea     px_pal,a1
        moveq   #0,d0                           ; … but the picture's where it has its own
        move.w  IMG_FIRST(a2),d0
        move.w  IMG_COLOURS(a2),d4
        lea     IMG_PALETTE(a2),a0
.pal:   tst.w   d4
        beq.s   .paldone
        cmp.l   #256,d0
        bhs.s   .paldone
        move.l  (a0)+,d3
        rol.l   #8,d3
        move.l  d3,(a1,d0.l*4)
        addq.l  #1,d0
        subq.w  #1,d4
        bra.s   .pal
.paldone:
        clr.l   (a1)                            ; (0: see-through)
        move.l  a2,a0
        add.l   IMG_DATA(a2),a0
        move.l  px_new,a2
        mulu.l  d5,d6
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        move.l  (a1,d0.l*4),(a2)+
        subq.l  #1,d6
        bne.s   .pixel
.read:  move.l  px_new,px_rgb
        move.l  a3,px_of_pic
.yes:   movem.l (sp)+,d0-d7/a0-a3
        move.w  #0,ccr
        rts

; The picture read (pic_decode's, A3) is wanted D0 × D1: each pixel from 2 × 2 places in it, or 4 × 4 where it is much
; smaller
px_start:
        movem.l d0-d6/a0,-(sp)
        move.l  d0,px_ow
        move.l  d1,px_oh
        moveq   #2,d5
        moveq   #2,d6
        move.l  d0,d2
        mulu.l  #3,d2
        cmp.l   WP_W(a3),d2
        bhs.s   .places
        moveq   #4,d5
        moveq   #4,d6
.places:
        move.l  d5,px_n
        move.w  d6,px_shift
        move.l  WP_W(a3),px_sw
        move.l  WP_H(a3),px_sh
        lea     px_cols,a0                      ; where the columns are: ((2 i + 1) · its width) / (2 · how many)
        mulu.l  d5,d0
        move.l  d0,d1
        add.l   d1,d1                           ; D1 twice how many
        moveq   #1,d3
.col:   move.l  d3,d2
        mulu.l  px_sw,d2
        divu.l  d1,d2
        lsl.l   #2,d2
        move.l  d2,(a0)+
        addq.l  #2,d3
        subq.l  #1,d0
        bne.s   .col
        movem.l (sp)+,d0-d6/a0
        rts

; Its row D0, as wide as it is wanted → px_row: a long each, $00RRGGBB, on white
px_line:
        movem.l d0-d7/a0-a6,-(sp)
        lea     px_rows,a4                      ; the rows its places are in
        move.l  px_n,d5
        move.l  px_oh,d1
        mulu.l  d5,d1
        add.l   d1,d1
        mulu.l  d5,d0
        add.l   d0,d0
        addq.l  #1,d0
.rows:  move.l  d0,d2
        mulu.l  px_sh,d2
        divu.l  d1,d2
        mulu.l  px_sw,d2
        lsl.l   #2,d2
        add.l   px_rgb,d2
        move.l  d2,(a4)+
        addq.l  #2,d0
        subq.l  #1,d5
        bne.s   .rows
        lea     px_cols,a2
        lea     px_row,a6
        move.l  #$00FF00FF,d7
        move.l  px_ow,d4
        move.l  px_n,d3
        subq.l  #1,d3
        move.w  d3,px_last
.pixel: moveq   #0,d5                           ; green; red and blue
        moveq   #0,d6
        lea     px_rows,a4
        move.w  px_last,d2
.down:  move.l  (a4)+,a0
        move.l  a2,a5
        move.w  px_last,d3
.across:
        move.l  (a5)+,d1
        move.l  (a0,d1.l),d0
        cmp.b   #$FF,d0
        bne.s   .thin
.have:  move.l  d0,d1
        and.l   d7,d0
        add.l   d0,d5
        lsr.l   #8,d1
        and.l   d7,d1
        add.l   d1,d6
        dbf     d3,.across
        dbf     d2,.down
        move.l  a5,a2
        move.w  px_shift,d0
        lsr.l   d0,d6
        and.l   d7,d6
        lsr.l   d0,d5
        lsr.l   #8,d5
        and.l   #$0000FF00,d5
        or.l    d5,d6
        move.l  d6,(a6)+
        subq.l  #1,d4
        bne.s   .pixel
        movem.l (sp)+,d0-d7/a0-a6
        rts
.thin:  movem.l d2-d4,-(sp)                     ; not all of it there: white through it
        moveq   #0,d4
        move.b  d0,d4
        moveq   #3-1,d3
.part:  rol.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        sub.w   #255,d2
        muls.w  d4,d2
        divs.w  #255,d2
        add.w   #255,d2
        move.b  d2,d0
        dbf     d3,.part
        rol.l   #8,d0
        movem.l (sp)+,d2-d4
        bra.s   .have

; px_row, the row D0, in NovaOS's colours at A1 (A1 after them): each the one of the two it is between that its place says
px_cube:
        movem.l d0-d5/a0/a2,-(sp)
        and.l   #7,d0
        lea     pic_bayer,a2
        lea     (a2,d0.l*8),a2
        lea     px_row,a0
        moveq   #0,d5
.pixel: move.l  d5,d0
        and.l   #7,d0
        moveq   #0,d4
        move.b  (a2,d0.l),d4
        move.l  (a0)+,d0
        moveq   #0,d1
        move.b  d0,d1
        lsl.w   #2,d1
        add.w   d4,d1
        lsr.w   #8,d1
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        mulu.w  #5,d2
        add.w   d4,d2
        lsr.w   #8,d2
        mulu.w  #5,d2
        add.w   d2,d1
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        mulu.w  #5,d2
        add.w   d4,d2
        lsr.w   #8,d2
        mulu.w  #30,d2
        add.w   d2,d1
        add.w   #76,d1
        move.b  d1,(a1)+
        addq.l  #1,d5
        cmp.l   px_ow,d5
        blo.s   .pixel
        movem.l (sp)+,d0-d5/a0/a2
        rts

; ── Kept ────────────────────────────────────────────────────────────────────

; D1 bytes → D0 where, Z set if there is none (what can be made again let go first)
wp_memory:
        movem.l d1-d2,-(sp)
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        bne.s   .done
        bsr     views_free
        rom     ROM_MEMALLOC
        tst.l   d0
.done:  movem.l (sp)+,d1-d2
        rts

; The file A0 read → D0 its bytes, wp_file where (memory of its own); −1, N set if it could not be
wp_load:
        movem.l d1-d6/a0,-(sp)
        clr.l   wp_file
        moveq   #-1,d6
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .out
        move.l  d0,d4
        move.l  d4,d1
        moveq   #0,d2
        moveq   #SEEK_END,d3
        rom     ROM_SEEK
        move.l  d0,d5
        bmi.s   .close
        cmp.l   #WP_FILE_MAX,d5
        bhi.s   .close
        move.l  d4,d1
        moveq   #0,d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d5,d1
        addq.l  #8,d1
        bsr.s   wp_memory
        beq.s   .close
        move.l  d0,wp_file
        move.l  d0,a0
        move.l  d4,d1
        move.l  d5,d2
        rom     ROM_READ
        cmp.l   d5,d0
        beq.s   .all
        bsr.s   wp_drop
        bra.s   .close
.all:   move.l  d5,d6
.close: move.l  d4,d1
        rom     ROM_CLOSE
.out:   move.l  d6,d0
        movem.l (sp)+,d1-d6/a0
        tst.l   d0
        rts
wp_drop:                                        ; (the file read given back)
        movem.l d0/a0,-(sp)
        move.l  wp_file,d0
        beq.s   .none
        clr.l   wp_file
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0/a0
        rts

; All pictures let go: another text
pics_forget:
        movem.l d0-d1/a0/a3,-(sp)
        bsr     views_free
        lea     wpics,a3
        moveq   #WP_MAX-1,d1
.each:  bsr.s   pic_free
        lea     WP_SIZE(a3),a3
        dbf     d1,.each
        movem.l (sp)+,d0-d1/a0/a3
        rts
pic_free:                                       ; (picture A3)
        movem.l d0-d1/a0/a2,-(sp)
        clr.w   WP_KIND(a3)
        move.l  WP_FILE(a3),d0
        beq.s   .views
        clr.l   WP_FILE(a3)
        move.l  d0,a0
        rom     ROM_MEMFREE
.views: cmp.l   px_of_pic,a3
        bne.s   .seen
        clr.l   px_of_pic
.seen:  lea     wviews,a2
        moveq   #WV_MAX-1,d1
.each:  cmp.l   WV_PIC(a2),a3
        bne.s   .next
        bsr     view_free
.next:  lea     WV_SIZE(a2),a2
        dbf     d1,.each
        movem.l (sp)+,d0-d1/a0/a2
        rts

; Which pictures the text has → wp_used, a byte each
pics_used:
        movem.l d0-d1/a0-a2,-(sp)
        lea     wp_used,a2
        moveq   #(256/4)-1,d0
.clear: clr.l   (a2)+
        dbf     d0,.clear
        lea     wp_used,a2
        move.l  text,a0
        move.l  styles,a1
        move.l  len,d0
        moveq   #0,d1
        bra.s   .next
.each:  move.b  (a1)+,d1
        cmp.b   #PIC_MARK,(a0)+
        bne.s   .next
        st      (a2,d1.l)
.next:  subq.l  #1,d0
        bpl.s   .each
        movem.l (sp)+,d0-d1/a0-a2
        rts

; A place for one more → A3, D0 its number. All taken: those no longer in the text let go, and with them what there is
; to undo; −1, N set if they are all in it
pic_free_place:
        movem.l d1/a0,-(sp)
        moveq   #0,d1
.again: lea     wpics,a3
        moveq   #0,d0
.each:  tst.w   WP_KIND(a3)
        beq.s   .this
        lea     WP_SIZE(a3),a3
        addq.l  #1,d0
        cmp.l   #WP_MAX,d0
        blo.s   .each
        tst.l   d1
        bne.s   .none
        moveq   #1,d1
        bsr     pics_used
        lea     wpics,a3
        lea     wp_used,a0
        moveq   #WP_MAX-1,d0
.sweep: tst.b   (a0)+
        bne.s   .kept
        bsr     pic_free
.kept:  lea     WP_SIZE(a3),a3
        dbf     d0,.sweep
        clr.l   u_top
        move.l  #UNDO_MAX,r_bot
        clr.l   own_len
        bra.s   .again
.none:  moveq   #-1,d0
.this:  movem.l (sp)+,d1/a0
        tst.l   d0
        rts

; The D0 bytes in wp_file as picture A3 (a drawing: its picture of lines alone) → Z set if they are none: why in msg. The
; file is the picture's then, or given back
pic_take:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  d0,d7
        move.l  #txt_badpic,msg
        move.l  wp_file,a2
        cmp.l   #32,d7
        blo     .no
        cmp.l   #"N68D",(a2)
        beq     .drawing
        cmp.l   #"N68V",(a2)
        beq     .drawing
        cmp.l   #"N68I",(a2)
        beq.s   .n68i
        cmp.l   #$89504E47,(a2)
        bne     .no
        move.l  16(a2),d5                       ; a PNG: its size
        move.l  20(a2),d6
        moveq   #WPK_PNG,d4
        bra.s   .pixels
.n68i:  cmp.w   #IMGF_INDEXED,IMG_FORMAT(a2)
        bne     .no
        moveq   #0,d5
        move.w  IMG_W(a2),d5
        moveq   #0,d6
        move.w  IMG_H(a2),d6
        moveq   #0,d0                           ; its palette and its pixels: all in the file?
        move.w  IMG_COLOURS(a2),d0
        cmp.l   #256,d0
        bhi     .no
        lsl.l   #2,d0
        add.l   #IMG_PALETTE,d0
        cmp.l   d7,d0
        bhi     .no
        move.l  d5,d0
        mulu.l  d6,d0
        add.l   IMG_DATA(a2),d0
        bcs     .no
        cmp.l   d7,d0
        bhi     .no
        moveq   #WPK_N68I,d4
.pixels:
        tst.l   d5
        beq     .no
        tst.l   d6
        beq     .no
        cmp.l   #PNG_MAXW,d5
        bhi     .large
        cmp.l   #PNG_MAXH,d6
        bhi     .large
        move.l  d5,d0                           ; its own size: a pixel a pixel across the page
        mulu.l  #UNIT_PX,d0
        move.l  d0,WP_WIDE(a3)
        move.l  a2,WP_FILE(a3)
        clr.b   (a2,d7.l)                       ; (what makes it even in the text's file)
        clr.l   wp_file
.kept:  movem.l d5-d6,WP_W(a3)
        move.l  d7,WP_BYTES(a3)
        move.w  d4,WP_KIND(a3)
        clr.l   msg
        movem.l (sp)+,d0-d7/a0-a2
        move.w  #0,ccr
        rts
.large: move.l  #txt_largepic,msg
.no:    bsr     wp_drop
        movem.l (sp)+,d0-d7/a0-a2
        cmp.w   d0,d0
        rts
.drawing:
        move.l  #txt_nodrawing,msg
        move.l  a2,a0
        move.l  d7,d0
        jsr     vec_find                        ; → A0, D0 its picture
        beq.s   .no
        move.l  d0,d7
        move.l  d0,d1
        addq.l  #2,d1
        bsr     wp_memory
        beq.s   .no
        move.l  d0,WP_FILE(a3)
        move.l  d0,a1
        move.l  d7,d1
        jsr     bytes_down
        moveq   #0,d5
        move.w  VH_W(a0),d5
        moveq   #0,d6
        move.w  VH_H(a0),d6
        moveq   #0,d0                           ; as large as on its own paper: 72000 / 2540 a hundredth of a
        move.w  VH_UNIT(a0),d0                  ;   millimetre
        mulu.l  d5,d0
        cmp.l   #100000,d0
        bls.s   .paper
        move.l  #100000,d0
.paper: mulu.l  #3600,d0
        divu.l  #127,d0
        bne.s   .wide
        moveq   #1,d0
.wide:  move.l  d0,WP_WIDE(a3)
        bsr     wp_drop
.less:  cmp.l   #4095,d5                        ; (what is wide and high is only its shape from now on)
        bhi.s   .half
        cmp.l   #4095,d6
        bls.s   .shape
.half:  lsr.l   #1,d5
        lsr.l   #1,d6
        bra.s   .less
.shape: tst.l   d5
        bne.s   .sw
        moveq   #1,d5
.sw:    tst.l   d6
        bne.s   .sh
        moveq   #1,d6
.sh:    moveq   #WPK_LINES,d4
        bra     .kept

; ── Placed ──────────────────────────────────────────────────────────────────

; Place Picture…: a sheet
pic_sheet:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .there
        sub.l   a0,a0
.there: moveq   #FS_OPEN,d0
        moveq   #S_PICTURE,d1
        lea     pic_kinds,a1
        lea     txt_t_picture,a2
        jsr     fs_start
        jmp     redraw_only

; Is the file A0 a picture, by its name? → Z set if so
is_picture:
        movem.l d0-d2/a0-a3,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; A1 its end
        lea     pic_kinds,a2
.kind:  tst.b   (a2)
        beq.s   .no
        move.l  a2,a3
.long:  tst.b   (a3)+
        bne.s   .long                           ; A3 the next kind
        move.l  a3,d1
        sub.l   a2,d1
        subq.l  #1,d1                           ; D1 this one's letters
        move.l  a1,d2
        sub.l   a0,d2
        cmp.l   d1,d2
        bls.s   .next
        move.l  a1,-(sp)
        sub.l   d1,a1
.letter:
        move.b  (a1)+,d0
        cmp.b   #'A',d0
        blo.s   .small
        cmp.b   #'Z',d0
        bhi.s   .small
        add.b   #'a'-'A',d0
.small: cmp.b   (a2)+,d0
        bne.s   .other
        subq.l  #1,d1
        bne.s   .letter
        addq.l  #4,sp
        moveq   #0,d0
        bra.s   .done
.other: move.l  (sp)+,a1
.next:  move.l  a3,a2
        bra.s   .kind
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a0-a3
        rts                                     ; (movem leaves the flags as they are)

; The picture in the file A0 at the cursor
pic_from_file:
        bsr     wp_load
        bmi.s   .no
        bsr.s   pic_new
        beq.s   pic_failed
        bra     pic_put
.no:    move.l  #txt_badpic,msg
pic_failed:
        jsr     beep
        jmp     redraw_only

; The D0 bytes in wp_file a picture more → D0 its number; Z set if they are none, or there is no place for it
pic_new:
        movem.l d1/a3,-(sp)
        move.l  d0,d1
        bsr     pic_free_place
        bmi.s   .full
        exg     d0,d1
        bsr     pic_take
        beq.s   .none
        cmp.w   #WPK_LINES,WP_KIND(a3)          ; pixels: read now, to say if they cannot be
        beq.s   .good
        bsr     pic_decode
        bne.s   .good
        bsr     pic_free
        move.l  #txt_badpic,msg
        bra.s   .none
.good:  move.l  d1,d0
        movem.l (sp)+,d1/a3
        move.w  #0,ccr
        rts
.full:  bsr     wp_drop
        move.l  #txt_manypics,msg
.none:  movem.l (sp)+,d1/a3
        cmp.w   d0,d0
        rts

; Picture D0 put in at the cursor (in place of what is chosen), a paragraph of its own; the cursor in the one after it
pic_put:
        move.l  d0,d7
        moveq   #U_OTHER,d0
        jsr     remember
        jsr     del_sel
        move.l  cur,d0
        jsr     para_end
        move.l  styles,a0
        move.b  (a0,d0.l),d6                    ; D6 the paragraph's place: its too
        and.b   #A_MASK,d6
        lea     pic_bytes,a1
        move.l  cur,d0
        move.l  text,a0
        beq.s   .first
        cmp.b   #10,-1(a0,d0.l)
        beq.s   .first
        move.b  #10,(a1)+
.first: move.b  #PIC_MARK,(a1)+
        cmp.b   #10,(a0,d0.l)                   ; before a paragraph's end: that is its own (but not the text's last)
        bne.s   .ended
        addq.l  #1,d0
        cmp.l   len,d0
        blo.s   .made
.ended: move.b  #10,(a1)+
.made:  lea     pic_bytes,a0
        move.l  a1,d1
        sub.l   a0,d1
        moveq   #0,d2
        move.l  cur,d5                          ; D5 the first of them
        jsr     insert
        beq.s   .in
        jmp     redraw
.in:    move.l  text,a0
        move.l  styles,a1
        move.l  looks,a2
.each:  cmp.b   #PIC_MARK,(a0,d5.l)
        beq.s   .mark
        move.b  d6,(a1,d5.l)
        bra.s   .next
.mark:  move.b  d7,(a1,d5.l)
        clr.b   (a2,d5.l)
.next:  addq.l  #1,d5
        cmp.l   cur,d5
        blo.s   .each
        cmp.b   #10,-1(a0,d5.l)
        beq.s   .placed
        addq.l  #1,cur                          ; (past the end that was there)
        move.l  cur,anchor
.placed:

; After a change to the pictures: all of the text laid out again
pics_changed:
        move.w  #1,modified
        move.w  #-1,goal
        clr.w   ed_on
        jsr     layout
        jsr     take_style
        jmp     redraw

; ── Made larger, smaller ────────────────────────────────────────────────────

; Pressed at D5, D6 (D7 the keys held), byte D0 the nearest: on a picture it is chosen, and on its corner, it chosen
; already, made larger or smaller → Z set if it was on one
pic_press:
        movem.l d0-d4/d7/a0,-(sp)
        btst    #0,d7
        bne     .not
        moveq   #0,d0                           ; the line there
        move.w  d6,d0
        sub.w   page_y0,d0
        sub.w   #TOP_PAD,d0
        ext.l   d0
        bpl.s   .below
        moveq   #0,d0
.below: move.l  d0,d1
        move.l  top,d0
        jsr     y_of
        add.l   top_px,d0
        add.l   d1,d0
        jsr     line_at_y
        move.l  lhigh,a0
        tst.b   (a0,d0.l)
        bne     .not
        bsr     pic_box                         ; → D1, D2, D3 × D4, D0 its byte
        ext.l   d5
        ext.l   d6
        move.l  d5,d7
        sub.l   d1,d7
        addq.l  #2,d7
        bmi     .not
        subq.l  #4,d7
        cmp.l   d3,d7
        bgt.s   .not
        move.l  d0,d7                           ; D7 its byte
        bsr     pic_alone
        beq.s   .choose
        cmp.l   d0,d7
        bne.s   .choose
        move.l  d1,d0
        add.l   d3,d0
        subq.l  #PIC_GRIP,d0
        cmp.l   d0,d5
        blt.s   .choose
        move.l  d2,d0
        add.l   d4,d0
        subq.l  #PIC_GRIP,d0
        cmp.l   d0,d6
        blt.s   .choose
        move.w  #4,dragging
        move.l  d7,rs_at
        movem.l d1-d4,rs_box
        movem.l d1-d4,rs_from
        move.l  looks,a0
        moveq   #0,d0
        move.b  (a0,d7.l),d0
        move.w  d0,rs_look
        move.w  #3,rs_held
        bra.s   .yes
.choose:
        move.l  d7,anchor
        addq.l  #1,d7
        move.l  d7,cur
        clr.w   dragging
        move.w  #-1,goal
.yes:   movem.l (sp)+,d0-d4/d7/a0
        cmp.w   d0,d0
        rts
.not:   movem.l (sp)+,d0-d4/d7/a0
        move.w  #0,ccr
        rts

; Its corner held, the pointer at D5, D6: as large as that makes it (a picture at the right by how high it is)
pic_drag:
        move.w  #3,rs_held
        ext.l   d5
        ext.l   d6
        move.l  rs_at,d0
        bsr     pic_at
        movem.l rs_from,d1-d4
        move.l  d0,-(sp)
        jsr     place_of
        move.l  d0,d7                           ; D7 its place
        move.l  (sp)+,d0
        cmp.w   #2,d7
        beq.s   .high
        move.l  d5,d3
        sub.l   d1,d3
        tst.w   d7
        beq.s   .left
        move.l  rs_from+8,d0                    ; in the middle: both ways from it
        lsr.l   #1,d0
        sub.l   d0,d3
        add.l   d3,d3
.left:  tst.l   d3
        bgt.s   .some
        moveq   #1,d3
.some:  mulu.l  #UNIT_PX,d3
        bra.s   .wide
.high:  move.l  d6,d3
        sub.l   d2,d3
        bgt.s   .tall
        moveq   #1,d3
.tall:  mulu.l  #UNIT_PX,d3
        mulu.l  WP_W(a3),d3
        divu.l  WP_H(a3),d3
.wide:  bsr     pic_line_wide                   ; D3 so wide: in hundredths of the text's width
        cmp.l   d5,d3
        bls.s   .in
        move.l  d5,d3
.in:    move.l  d3,d1
        mulu.l  #100,d1
        move.l  d5,d0
        lsr.l   #1,d0
        add.l   d0,d1
        divu.l  d5,d1
        bsr     pic_look                        ; → D1
        move.w  d1,rs_look
        move.l  looks,a0                        ; as large as it would be
        move.l  rs_at,d0
        move.b  (a0,d0.l),d6
        move.b  d1,(a0,d0.l)
        bsr     pic_size
        move.b  d6,(a0,d0.l)
        bsr     units_px
        movem.l rs_from,d1-d2                   ; its left: where it was, or as much further in as it is narrower
        move.l  rs_from+8,d0
        sub.l   d3,d0
        cmp.w   #1,d7
        blo.s   .there
        bhi.s   .right
        asr.l   #1,d0
.right: add.l   d0,d1
.there: movem.l d1-d4,rs_box
        move.w  rs_look,d0
        bsr.s   pic_says
        jmp     redraw_only

; Hundredths D1 as picture A3's look → D1: no less than PIC_LEAST, no more than 100; 0, its own size, if that is as good as
; the same
pic_look:
        movem.l d0/d2/d5,-(sp)
        bsr.s   pic_own
        move.l  d1,d2
        sub.l   d0,d2
        bpl.s   .far
        neg.l   d2
.far:   cmp.l   #1,d2
        bhi.s   .other
        moveq   #0,d1
        bra.s   .done
.other: cmp.l   #PIC_LEAST,d1
        bge.s   .least
        moveq   #PIC_LEAST,d1
.least: cmp.l   #100,d1
        ble.s   .done
        moveq   #100,d1
.done:  movem.l (sp)+,d0/d2/d5
        rts

; Picture A3's own size → D0 how many hundredths of the text's width (100 at most)
pic_own:
        movem.l d1/d5,-(sp)
        bsr     pic_line_wide
        move.l  WP_WIDE(a3),d0
        cmp.l   d5,d0
        bls.s   .in
        move.l  d5,d0
.in:    mulu.l  #100,d0
        move.l  d5,d1
        lsr.l   #1,d1
        add.l   d1,d0
        divu.l  d5,d0
        movem.l (sp)+,d1/d5
        rts

; What the status line says of a look D0: its own size, or so much of the text's width
pic_says:
        movem.l d0/a0-a1,-(sp)
        move.l  #txt_ownsize,msg
        and.l   #$FF,d0
        beq.s   .done
        lea     rs_text,a1
        jsr     number
        lea     txt_percent,a0
        jsr     append
        clr.b   (a1)
        move.l  #rs_text,msg
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Each frame while its corner is held: let go of, it is as large as it was made
pic_tick:
        subq.w  #1,rs_held
        bgt.s   .held
        clr.w   dragging
        move.l  rs_at,d1
        move.w  rs_look,d2
        bra.s   pic_sized
.held:  jmp     none

; The picture chosen larger or smaller by a twentieth of the text's width (D0 1, −1)
pic_step:
        move.l  d0,d3
        bsr     pic_alone                       ; → D0
        move.l  d0,d4
        bsr     pic_at
        move.l  looks,a0
        moveq   #0,d1
        move.b  (a0,d4.l),d1
        bne.s   .has
        bsr     pic_own
        move.l  d0,d1
.has:   muls.w  #5,d3
        add.l   d3,d1
        bsr     pic_look
        move.l  d1,d2
        move.l  d4,d1
        ; (on to pic_sized)

; The mark at byte D1 given the look D2
pic_sized:
        move.l  looks,a0
        cmp.b   (a0,d1.l),d2
        bne.s   .other
        jmp     redraw_only
.other: moveq   #U_OTHER,d0
        jsr     remember
        move.b  d2,(a0,d1.l)
        move.w  d2,d0
        bsr     pic_says
        bra     pics_changed

; ── Copied, pasted ──────────────────────────────────────────────────────────

; Bytes D0 to D1, pictures among them, copied: kept here as they are (own_…), their letters on the host's clipboard. A
; picture without any is on the scrap too, for the other programs. → Z set: there are no pictures there, nothing done
pic_copy:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  d0,d4                           ; D4 the first, D5 how many
        move.l  d1,d5
        sub.l   d0,d5
        clr.l   own_len
        clr.l   own_stamp
        move.l  text,a0
        add.l   d4,a0
        move.l  fbuf,a1                         ; the letters alone
        move.l  d5,d3
        moveq   #0,d6                           ; D6 any picture (its byte + 1), D7 any letter
        moveq   #0,d7
        move.l  d4,d2
.each:  addq.l  #1,d2
        move.b  (a0)+,d0
        cmp.b   #PIC_MARK,d0
        bne.s   .letter
        tst.l   d6
        bne.s   .next
        move.l  d2,d6
        bra.s   .next
.letter:
        move.b  d0,(a1)+
        cmp.b   #' ',d0
        bls.s   .next
        moveq   #1,d7
.next:  subq.l  #1,d3
        bne.s   .each
        tst.l   d6
        beq     .none
        move.l  a1,d3
        sub.l   fbuf,d3                         ; D3 the letters' bytes
        tst.l   d7
        bne.s   .put
        moveq   #0,d3
.put:   move.l  fbuf,HOST+HOST_ARG0
        move.l  d3,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        cmp.l   #CLIP_MAX,d5                    ; as they are
        bhi.s   .scrap
        move.l  own_at,d0
        beq.s   .room
        clr.l   own_at
        move.l  d0,a0
        rom     ROM_MEMFREE
.room:  move.l  d5,d1
        mulu.l  #3,d1
        bsr     wp_memory
        beq.s   .scrap
        move.l  d0,own_at
        move.l  d0,a1
        lea     text,a2
        moveq   #3-1,d2
        move.l  d5,d1
.table: move.l  (a2)+,a0
        add.l   d4,a0
        jsr     bytes_down
        add.l   d1,a1
        dbf     d2,.table
        move.l  d5,own_len
.scrap: tst.l   d7
        bne.s   .some
        move.l  d6,d0
        subq.l  #1,d0
        bsr     pic_at
        bsr     pic_scrap
.some:  movem.l (sp)+,d0-d7/a0-a3
        move.w  #0,ccr
        rts
.none:  movem.l (sp)+,d0-d7/a0-a3
        cmp.w   d0,d0
        rts

; Picture A3 on the scrap: its pixels (/system/scrap.n68i), with a number that says it is this one (own_stamp); a drawing
; as one too (/system/scrap.n68d)
pic_scrap:
        movem.l d0-d7/a0-a2,-(sp)
        tst.w   WP_KIND(a3)
        beq     .done
        rom     ROM_WAITVBL                     ; (the frames since the start: never the same twice)
        addq.l  #1,d0
        move.l  d0,d7                           ; D7 its number
        move.l  WP_W(a3),d3                     ; D3 × D4: its own pixels, or as many as on the screen
        move.l  WP_H(a3),d4
        cmp.w   #WPK_LINES,WP_KIND(a3)
        bne.s   .size
        move.l  WP_WIDE(a3),d3
        divu.l  #UNIT_PX,d3
        cmp.l   #600,d3
        bls.s   .narrow
        move.l  #600,d3
.narrow:
        tst.l   d3
        bne.s   .across
        moveq   #1,d3
.across:
        mulu.l  d3,d4
        divu.l  WP_W(a3),d4
        cmp.l   #PNG_MAXH,d4
        bls.s   .low
        move.l  #PNG_MAXH,d4
.low:   tst.l   d4
        bne.s   .size
        moveq   #1,d4
.size:  move.l  d3,d6
        mulu.l  d4,d6
        move.l  d6,d1
        add.l   #SCRAP_HEAD,d1
        bsr     wp_memory
        beq     .done
        move.l  d0,a2
        lea     SCRAP_HEAD(a2),a1
        bsr     pic_render
        beq     .free
        move.l  a2,a1
        move.l  #"N68I",(a1)+
        move.w  #1,(a1)+
        move.w  #IMGF_INDEXED,(a1)+
        move.w  d3,(a1)+
        move.w  d4,(a1)+
        move.w  #1,(a1)+
        clr.l   (a1)+
        clr.w   (a1)+
        move.l  #SCRAP_HEAD,(a1)+
        move.l  d6,(a1)+
        move.l  d6,(a1)+
        move.l  #"WRIT",(a1)+
        cmp.w   #WPK_LINES,WP_KIND(a3)
        bne.s   .number
        move.l  #"DRAF",-4(a1)
.number:
        move.l  d7,(a1)+
        lea     txt_scrap,a0
        move.l  a2,a1
        move.l  d6,d2
        add.l   #SCRAP_HEAD,d2
        bsr.s   .write
        bne.s   .free
        cmp.w   #WPK_LINES,WP_KIND(a3)
        bne.s   .ours
        lea     txt_scrapdoc,a0
        move.l  WP_FILE(a3),a1
        move.l  d7,VH_STAMP(a1)
        move.l  WP_BYTES(a3),d2
        bsr.s   .write
        move.l  WP_FILE(a3),a1                  ; (in the text it has none)
        clr.l   VH_STAMP(a1)
        tst.l   d0
        bmi.s   .free
.ours:  move.l  d7,own_stamp
.free:  move.l  a2,a0
        rom     ROM_MEMFREE
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
; D2 bytes at A1 in the file A0 → Z set if they were written
.write: moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .not
        move.l  d0,d5
        move.l  d5,d1
        move.l  a1,a0
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d5,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d0
        cmp.l   d2,d0
        beq.s   .was
.not:   moveq   #-1,d0
.was:   rts

; Pasted: the D1 bytes in clip the letters of what was copied here with its pictures? → Z set, D1 the bytes of that, in
; clip
own_match:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  own_len,d2
        beq.s   .not
        tst.l   own_stamp                       ; (a picture alone: pic_paste's)
        bne.s   .not
        move.l  own_at,a0
        move.l  clip,a1
.each:  move.b  (a0)+,d0
        cmp.b   #PIC_MARK,d0
        beq.s   .next
        subq.l  #1,d1
        bmi.s   .not
        cmp.b   (a1)+,d0
        bne.s   .not
.next:  subq.l  #1,d2
        bne.s   .each
        tst.l   d1
        bne.s   .not
        movem.l (sp)+,d0-d2/a0-a1
        bsr.s   own_clip
        cmp.w   d0,d0
        rts
.not:   movem.l (sp)+,d0-d2/a0-a1
        move.w  #0,ccr
        rts
own_clip:                                       ; (what was copied here in clip, D1 its bytes)
        movem.l a0-a1,-(sp)
        move.l  own_at,a0
        move.l  clip,a1
        move.l  own_len,d1
        jsr     bytes_down
        movem.l (sp)+,a0-a1
        rts

; The pictures among what was pasted from what was copied here, own_len bytes that end at the cursor: which they are, and
; how large
own_marks:
        movem.l d0-d2/a0-a4,-(sp)
        move.l  own_len,d2
        move.l  cur,d0
        sub.l   d2,d0
        move.l  text,a0
        add.l   d0,a0
        move.l  styles,a1
        add.l   d0,a1
        move.l  looks,a2
        add.l   d0,a2
        move.l  own_at,a3
        add.l   d2,a3                           ; A3 their styles, A4 their looks
        lea     (a3,d2.l),a4
        moveq   #0,d1
        bra.s   .next
.each:  cmp.b   #PIC_MARK,(a0,d1.l)
        bne.s   .on
        move.b  (a3,d1.l),(a1,d1.l)
        move.b  (a4,d1.l),(a2,d1.l)
.on:    addq.l  #1,d1
.next:  cmp.l   d2,d1
        blo.s   .each
        clr.w   ed_on
        movem.l (sp)+,d0-d2/a0-a4
        rts

; Paste with no letters on the clipboard: the picture on the scrap, the one copied here as it was here
pic_paste:
        lea     txt_scrap,a0
        bsr     wp_load
        bmi     .empty
        move.l  wp_file,a0
        move.l  d0,d6                           ; D6 its bytes
        cmp.l   #SCRAP_HEAD,d6
        blo.s   .take
        move.l  32(a0),d1
        move.l  36(a0),d5                       ; D5 its number
        cmp.l   #"WRIT",d1
        beq.s   .mine
        cmp.l   #"DRAF",d1
        bne.s   .take
        bsr.s   .same
        beq.s   .ours
        move.l  wp_file,-(sp)                   ; a drawing: itself, if it is the same still
        clr.l   wp_file
        lea     txt_scrapdoc,a0
        bsr     wp_load
        bmi.s   .pixels
        move.l  d0,d4
        move.l  wp_file,a0
        jsr     vec_find
        beq.s   .drop
        cmp.l   VH_STAMP(a0),d5
        bne.s   .drop
        move.l  (sp)+,a0
        rom     ROM_MEMFREE
        move.l  d4,d6
        bra.s   .take
.drop:  bsr     wp_drop
.pixels:
        move.l  (sp)+,wp_file
        bra.s   .take
.mine:  bsr.s   .same
        beq.s   .ours
.take:  move.l  d6,d0
        bsr     pic_new
        beq     pic_failed
        bra     pic_put
.empty: move.l  #txt_noscrap,msg
        bra     pic_failed
.same:  tst.l   own_len
        beq.s   .other
        cmp.l   own_stamp,d5
        rts
.other: moveq   #1,d1
        rts
.ours:  bsr     wp_drop
        move.l  own_at,a0                       ; one alone: as one placed, but its size its own
        cmp.l   #1,own_len
        bne.s   .many
        moveq   #0,d0
        move.b  1(a0),d0
        move.b  2(a0),-(sp)
        bsr     pic_put
        move.b  (sp)+,d2
        and.w   #$FF,d2
        beq.s   .put
        move.l  cur,d1                          ; (before the end after it)
        subq.l  #2,d1
        bmi.s   .put
        move.l  text,a0
        cmp.b   #PIC_MARK,(a0,d1.l)             ; (there was no room for it)
        bne.s   .put
        move.l  looks,a0
        move.b  d2,(a0,d1.l)
        bra     pics_changed
.put:   jmp     redraw
.many:  bsr     own_clip
        jmp     paste_own

; ── In its file ─────────────────────────────────────────────────────────────

; After the letters' looks in an .n68w: PICS, how many, then each: its number, its bytes, they (and one more if they are
; odd); not there if it has none. To the file D3 → D0 0 (or below: not written)
pics_save:
        movem.l d1-d2/d4-d6/a0-a3,-(sp)
        bsr     pics_used
        lea     wp_used,a2
        lea     wpics,a3
        moveq   #0,d5                           ; D5 how many
        moveq   #WP_MAX-1,d4
.count: tst.b   (a2)+
        beq.s   .c1
        tst.w   WP_KIND(a3)
        beq.s   .c1
        addq.l  #1,d5
.c1:    lea     WP_SIZE(a3),a3
        dbf     d4,.count
        tst.l   d5
        beq.s   .good
        lea     pic_bytes,a0
        move.l  #"PICS",(a0)
        move.w  d5,4(a0)
        moveq   #6,d2
        bsr.s   .put
        bne.s   .not
        lea     wp_used,a2
        lea     wpics,a3
        moveq   #0,d4
.each:  tst.b   (a2)+
        beq.s   .next
        tst.w   WP_KIND(a3)
        beq.s   .next
        lea     pic_bytes,a0
        move.w  d4,(a0)
        move.l  WP_BYTES(a3),2(a0)
        moveq   #6,d2
        bsr.s   .put
        bne.s   .not
        move.l  WP_FILE(a3),a0
        move.l  WP_BYTES(a3),d2
        addq.l  #1,d2
        and.b   #$FE,d2
        bsr.s   .put
        bne.s   .not
.next:  lea     WP_SIZE(a3),a3
        addq.l  #1,d4
        cmp.l   #WP_MAX,d4
        blo.s   .each
.good:  moveq   #0,d0
        bra.s   .done
.not:   moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/d4-d6/a0-a3
        rts
.put:   move.l  d3,d1
        rom     ROM_WRITE
        cmp.l   d2,d0
        rts

; From A1 in the file read, up to A2: its pictures, if they are there
pics_load:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  a2,d0
        sub.l   a1,d0
        cmp.l   #6,d0
        blo     .done
        lea     txt_pics,a0
        moveq   #4-1,d0
.head:  move.b  (a1)+,d1
        cmp.b   (a0)+,d1
        bne     .done
        dbf     d0,.head
        moveq   #0,d5                           ; D5 how many
        move.b  (a1)+,d5
        lsl.w   #8,d5
        move.b  (a1)+,d5
        move.l  wp_file,-(sp)
.each:  subq.l  #1,d5
        bmi.s   .all
        move.l  a2,d0
        sub.l   a1,d0
        subq.l  #6,d0
        ble.s   .all
        move.w  (a1)+,d4                        ; D4 its number, D6 its bytes
        move.l  (a1)+,d6
        cmp.l   d0,d6
        bhi.s   .all
        cmp.w   #WP_MAX,d4
        bhs.s   .past
        move.l  d6,d1
        addq.l  #8,d1
        bsr     wp_memory
        beq.s   .past
        move.l  d0,wp_file
        movem.l a0-a1,-(sp)
        move.l  a1,a0
        move.l  d0,a1
        move.l  d6,d1
        jsr     bytes_down
        movem.l (sp)+,a0-a1
        mulu.w  #WP_SIZE,d4
        lea     wpics,a3
        add.l   d4,a3
        bsr     pic_free
        move.l  d6,d0
        bsr     pic_take
.past:  addq.l  #1,d6
        and.b   #$FE,d6
        add.l   d6,a1
        bra.s   .each
.all:   move.l  (sp)+,wp_file
        clr.l   msg
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The text without its pictures, in fbuf → D2 its bytes (saved as plain text)
pic_none:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  text,a0
        move.l  fbuf,a1
        move.l  len,d1
        moveq   #0,d2
        bra.s   .next
.each:  move.b  (a0)+,d0
        cmp.b   #PIC_MARK,d0
        beq.s   .next
        move.b  d0,(a1)+
        addq.l  #1,d2
.next:  subq.l  #1,d1
        bpl.s   .each
        movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Printed ─────────────────────────────────────────────────────────────────

; Line D7, a picture's, on the printer, D6 of the page's lines before it: from the head at the left of one line to there
; under its last. Its dots are the printer's finest; those of a printer with four toners one toner after another, the
; sheet from its top again for each
prn_picture:
        movem.l d0-d1/d6,-(sp)
        jsr     po_ready
        bsr.s   prn_high
        and.l   #$FFFF,d6
        mulu.l  d0,d6
        move.l  po_dpi,d0                       ; (three lines over the page's first)
        lsr.l   #1,d0
        add.l   d0,d6
        bsr.s   prn_pic_at
        movem.l (sp)+,d0-d1/d6
        rts
; How far apart the lines are printed → D0, in dots
prn_high:
        moveq   #2,d0
        add.w   spacing,d0
        mulu.l  po_dpi,d0
        divu.l  #12,d0
        rts
; The same, with the paper D6 dots from the sheet's top
prn_pic_at:
        movem.l d0-d7/a0-a6,-(sp)
        jsr     po_ready
        moveq   #0,d0
        jsr     po_sized
        bsr.s   prn_high
        move.l  d0,d5
        move.l  d6,pr_top                       ; how far down the sheet it is
        move.l  d7,d0
        bsr     pic_line
        mulu.l  d1,d5
        move.l  d5,pr_all                       ; how far down it goes
        move.l  lines,a0
        move.l  (a0,d7.l*4),d0
        bsr     pic_at
        bsr     pic_size                        ; → D3, D4
        move.l  po_dpi,d0
        mulu.l  d0,d3
        divu.l  #72000,d3
        mulu.l  d0,d4
        divu.l  #72,d4
        sub.l   d4,d5
        bpl.s   .gap
        add.l   d5,d4
        moveq   #0,d5
.gap:   lsr.l   #1,d5
        move.l  d5,pr_gap
        add.l   d5,pr_top
        move.l  d7,d0
        jsr     line_left
        moveq   #0,d1
        move.w  prn_margin,d1
        mulu.w  #UNIT_LETTER,d1
        add.l   d1,d0
        mulu.l  po_dpi,d0
        divu.l  #72000,d0
        move.l  d0,d2                           ; D2 its left
        move.l  po_w,d0
        sub.l   d2,d0
        cmp.l   d0,d3
        bls.s   .right
        move.l  d0,d3
.right: clr.l   po_fed
        tst.w   WP_KIND(a3)
        beq     .feed
        tst.l   d3
        ble     .feed
        tst.l   d4
        beq     .feed
        move.l  d4,po_h
        move.l  po_w,d1
        mulu.l  d4,d1
        bsr     wp_memory
        beq     .feed
        move.l  d0,po_pix
        move.l  d0,a1
        cmp.w   #WPK_LINES,WP_KIND(a3)
        beq.s   .lines
        bsr     prn_pixels
        bra.s   .made
.lines: bsr     prn_lines
.made:  beq     .free                           ; (it could not be read, or there was no memory)
        move.l  pr_gap,d0
        bsr     prn_feed
        jsr     po_look
        tst.w   po_colour
        bne.s   .toners
        lea     po_dots,a0                      ; every ink black
        clr.b   (a0)+
        moveq   #PO_INKS-1,d1
.black: move.b  #1,(a0)+
        dbf     d1,.black
        jsr     po_send
        bra     .sent
.toners:
        moveq   #0,d4                           ; D4 the toner, D5 any sent
        moveq   #0,d5
.toner: lea     po_dots,a0
        lea     po_inks,a1
        lea     po_used+1,a2
        clr.b   (a0)+
        moveq   #0,d2
        moveq   #PO_INKS-1,d1
.ink:   move.b  (a1,d4.l),d0
        move.b  d0,(a0)+
        and.b   (a2)+,d0
        or.b    d0,d2
        addq.l  #4,a1
        dbf     d1,.ink
        tst.b   d2
        beq.s   .next
        tst.l   d5
        beq.s   .first
        lea     prn_again,a0
        moveq   #2,d0
        jsr     po_bytes
        move.l  pr_top,d0
        bsr     prn_feed
.first: moveq   #1,d5
        clr.l   po_fed
        lea     pic_bytes,a0
        move.b  #27,(a0)
        move.b  #'r',1(a0)
        lea     po_c_inks,a2
        move.b  (a2,d4.l),2(a0)
        moveq   #3,d0
        jsr     po_bytes
        jsr     po_send
.next:  addq.l  #1,d4
        cmp.l   #4,d4
        blo     .toner
        lea     prn_black,a0
        moveq   #3,d0
        jsr     po_bytes
.sent:  move.l  pr_gap,d0
        add.l   d0,po_fed
.free:  move.l  po_pix,a0
        rom     ROM_MEMFREE
.feed:  move.l  pr_all,d0                       ; the paper on to the next line
        sub.l   po_fed,d0
        bsr.s   prn_feed
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The paper D0 of the printer's dots on
prn_feed:
        movem.l d0-d2/a0,-(sp)
        move.l  d0,d1
.more:  tst.l   d1
        ble.s   .done
        move.l  d1,d2
        cmp.l   #240,d2
        bls.s   .some
        move.l  #240,d2
.some:  sub.l   d2,d1
        lea     pic_bytes,a0
        move.b  #27,(a0)
        move.b  #'J',1(a0)
        tst.w   po_laser
        beq.s   .pins
        move.b  #'+',1(a0)
.pins:  move.b  d2,2(a0)
        moveq   #3,d0
        jsr     po_bytes
        bra.s   .more
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Drawing A3 as D3 × D4 dots at A1, D2 from the left of a page's width: each dot its ink's number → Z set if it could not
; be
prn_lines:
        movem.l d0-d7/a0-a5,-(sp)
        move.l  WP_FILE(a3),a0
        move.l  d3,d0
        move.l  d4,d1
        move.w  #1,vec_bold
        jsr     vec_draw
        beq     .no
        clr.w   vec_bold
        moveq   #1,d0
        jsr     vec_print                       ; its colours, each as full as it can be: the toners they are of
        lea     vec_table+16,a4
        lea     po_inks,a5
        moveq   #PO_INKS-1,d7
.ink:   moveq   #0,d0
        move.b  15(a4),d0
        sub.w   #76,d0
        ext.l   d0
        divu.w  #30,d0                          ; red
        move.w  d0,d5
        swap    d0
        ext.l   d0
        divu.w  #5,d0                           ; green, blue (five steps, the others six)
        move.w  d0,d6
        swap    d0
        clr.l   (a5)
        cmp.w   d5,d6                           ; a grey: black, all of it or every other dot
        bne.s   .colour
        move.w  d0,d1
        sub.w   d5,d1
        beq.s   .grey
        cmp.w   #-1,d1
        bne.s   .colour
.grey:  cmp.w   #5,d5
        beq.s   .inked
        move.b  #1,(a5)
        cmp.w   #2,d5
        blo.s   .inked
        move.b  #$80,(a5)
        bra.s   .inked
.colour:
        moveq   #5,d1
        move.w  d5,d2
        lea     1(a5),a0
        bsr     .toner
        move.w  d6,d2
        bsr     .toner
        moveq   #4,d1
        move.w  d0,d2
        bsr     .toner
.inked: addq.l  #4,a5
        lea     16(a4),a4
        dbf     d7,.ink
        movem.l (sp),d0-d7/a0-a5
        move.l  d4,d5                           ; from D3 wide to the page's width, the last row first
        subq.l  #1,d5
.row:   move.l  d5,d0
        mulu.l  d3,d0
        lea     (a1,d0.l),a0
        add.l   d3,a0                           ; A0 after the row as it is
        move.l  d5,d0
        addq.l  #1,d0
        mulu.l  po_w,d0
        lea     (a1,d0.l),a2                    ; A2 after it as it is to be
        move.l  po_w,d6
        sub.l   d2,d6
        sub.l   d3,d6
        bra.s   .r1
.after: clr.b   -(a2)
.r1:    subq.l  #1,d6
        bpl.s   .after
        move.l  d3,d6
.dot:   move.b  -(a0),d0
        beq.s   .put
        move.b  d0,d1
        lsr.b   #4,d0
        and.b   #VEC_COVER,d1
        cmp.b   #7,d1                           ; (less than half of it: none)
        bhs.s   .put
        moveq   #0,d0
.put:   move.b  d0,-(a2)
        subq.l  #1,d6
        bne.s   .dot
        move.l  d2,d6
        bra.s   .l1
.before:
        clr.b   -(a2)
.l1:    subq.l  #1,d6
        bpl.s   .before
        subq.l  #1,d5
        bpl.s   .row
        movem.l (sp)+,d0-d7/a0-a5
        move.w  #0,ccr
        rts
.no:    clr.w   vec_bold
        movem.l (sp)+,d0-d7/a0-a5
        cmp.w   d0,d0
        rts
.toner: cmp.w   d1,d2                           ; (all of that colour: none of the toner)
        bhs.s   .none
        move.b  #1,(a0)
        tst.w   d2
        beq.s   .none
        move.b  #$80,(a0)
.none:  addq.l  #1,a0
        rts

; Picture A3, of pixels, the same: a pin's dot for each 72nd of an inch, or a laser printer's in cells of 2 × 2 from one
; place in the picture. The darker, the more of an 8 × 8's places have a dot; in colours each toner's own, what they
; have in common black
prn_pixels:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a1,a0                           ; nothing there yet
        move.l  po_w,d0
        mulu.l  d4,d0
        lsr.l   #2,d0
.clear: clr.l   (a0)+
        subq.l  #1,d0
        bne.s   .clear
        lea     po_inks,a0                      ; an ink's number: 1 black, 2 cyan, 4 magenta, 8 yellow, added
        moveq   #1,d0
.inks:  moveq   #4-1,d1
        move.l  d0,d5
.bits:  moveq   #1,d6
        and.b   d5,d6
        move.b  d6,(a0)+
        lsr.l   #1,d5
        dbf     d1,.bits
        addq.l  #1,d0
        cmp.l   #PO_INKS,d0
        bls.s   .inks
        bsr     pic_decode
        beq     .no
        moveq   #3,d7                           ; D7 a cell's side
        tst.w   po_laser
        beq.s   .cell
        moveq   #2,d7
.cell:  add.l   d2,a1                           ; A1 its row's first dot
        move.l  d3,d0
        divu.l  d7,d0
        move.l  d4,d1
        divu.l  d7,d1
        tst.l   d0
        beq     .yes
        tst.l   d1
        beq     .yes
        bsr     px_start
        move.l  d1,pr_rows
        clr.l   pr_row
.row:   move.l  pr_row,d0
        bsr     px_line
        lea     px_row,a4
        move.l  a1,a2                           ; A2 the cell's first dot
        moveq   #0,d6                           ; D6 the cell
.each:  move.l  (a4)+,d0                        ; its colour as toners: D1 cyan, D2 magenta, D3 yellow, D4 black
        not.l   d0
        moveq   #0,d3
        move.b  d0,d3
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        lsr.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        tst.w   po_colour
        bne.s   .colours
        move.w  d2,d4                           ; one toner: how dark it is
        mulu.w  #5,d4
        add.w   d1,d4
        add.w   d1,d4
        add.w   d3,d4
        add.w   #16,d4
        lsr.w   #5,d4
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        bra.s   .dark
.colours:
        move.w  d1,d4
        cmp.w   d4,d2
        bhs.s   .k1
        move.w  d2,d4
.k1:    cmp.w   d4,d3
        bhs.s   .k2
        move.w  d3,d4
.k2:    sub.w   d4,d1
        sub.w   d4,d2
        sub.w   d4,d3
        addq.w  #2,d1                           ; (0–64 of the 64 places)
        lsr.w   #2,d1
        addq.w  #2,d2
        lsr.w   #2,d2
        addq.w  #2,d3
        lsr.w   #2,d3
        addq.w  #2,d4
        lsr.w   #2,d4
.dark:  move.w  d1,d0
        or.w    d2,d0
        or.w    d3,d0
        or.w    d4,d0
        beq.s   .on                             ; (white)
        tst.w   po_laser
        bne.s   .laser
        move.l  pr_row,d0                       ; pins: one dot
        move.l  d6,d5
        bsr     .dot
        move.b  d0,(a2)
        bra.s   .on
.laser: move.l  pr_row,d0
        add.l   d0,d0
        move.l  d6,d5
        add.l   d5,d5
        move.l  po_w,a5
        add.l   a2,a5                           ; A5 the row under it
        move.l  d0,-(sp)
        bsr     .dot
        move.b  d0,(a2)
        addq.l  #1,d5
        move.l  (sp),d0
        bsr     .dot
        move.b  d0,1(a2)
        move.l  (sp),d0
        addq.l  #1,d0
        bsr     .dot
        move.b  d0,1(a5)
        subq.l  #1,d5
        move.l  (sp)+,d0
        addq.l  #1,d0
        bsr     .dot
        move.b  d0,(a5)
.on:    add.l   d7,a2
        addq.l  #1,d6
        cmp.l   px_ow,d6
        blo     .each
        move.l  po_w,d0
        mulu.l  d7,d0
        add.l   d0,a1
        addq.l  #1,pr_row
        move.l  pr_row,d0
        cmp.l   pr_rows,d0
        blo     .row
.yes:   movem.l (sp)+,d0-d7/a0-a6
        move.w  #0,ccr
        rts
.no:    movem.l (sp)+,d0-d7/a0-a6
        cmp.w   d0,d0
        rts
; The dot in row D0, column D5 → D0 its ink's number: the toners that have more than its place asks for (black's places
; the other way round, so its dots fall where the colours' do not)
.dot:   movem.l d5-d6/a0,-(sp)
        and.l   #7,d0
        lsl.l   #3,d0
        and.l   #7,d5
        or.l    d0,d5
        lea     prn_bayer,a0
        moveq   #0,d6
        move.b  (a0,d5.l),d6
        moveq   #0,d0
        cmp.w   d6,d1
        bls.s   .m
        addq.b  #2,d0
.m:     cmp.w   d6,d2
        bls.s   .y
        addq.b  #4,d0
.y:     cmp.w   d6,d3
        bls.s   .k
        addq.b  #8,d0
.k:     tst.w   po_colour
        beq.s   .black
        neg.w   d6
        add.w   #63,d6
.black: cmp.w   d6,d4
        bls.s   .dotted
        addq.b  #1,d0
.dotted:
        movem.l (sp)+,d5-d6/a0
        rts

        data

txt_nopic:      dc.b    "The picture is not here",0
txt_badpic:     dc.b    "That picture could not be read",0
txt_largepic:   dc.b    "That picture is too large: 1920 by 1200 pixels at most",0
txt_nodrawing:  dc.b    "There is no picture in that drawing yet: open it in Draft, and save it",0
txt_manypics:   dc.b    "No room for more pictures: a text has 64 at most",0
txt_noscrap:    dc.b    "Nothing to paste",0
txt_ownsize:    dc.b    "The picture's own size",0
txt_percent:    dc.b    " % of the text's width",0
txt_t_picture:  dc.b    "A Picture for This Text",0
txt_m_picture:  dc.b    "Place Picture...",9,"Shift+Cmd+I",0
txt_scrap:      dc.b    "/system/scrap.n68i",0
txt_scrapdoc:   dc.b    "/system/scrap.n68d",0
txt_pics:       dc.b    "PICS"
prn_again:      dc.b    27,"<"
prn_black:      dc.b    27,"r",0
pic_kinds:      dc.b    ".n68d",0,".png",0,".n68i",0,0
pic_bayer:      dc.b    5,128,32,160,8,136,40,168,192,64,224,96,200,72,232,104
                dc.b    48,176,16,144,56,184,24,152,240,112,208,80,248,120,216,88
                dc.b    12,140,44,172,5,132,36,164,204,76,236,108,196,68,228,100
                dc.b    60,188,28,156,52,180,20,148,252,124,220,92,244,116,212,84
prn_bayer:      dc.b    0,32,8,40,2,34,10,42,48,16,56,24,50,18,58,26,12,44,4,36,14,46,6,38,60,28,52,20,62,30,54,22
                dc.b    3,35,11,43,1,33,9,41,51,19,59,27,49,17,57,25,15,47,7,39,13,45,5,37,63,31,55,23,61,29,53,21
                even

        bss

wpics:          ds.b    (WP_MAX+1)*WP_SIZE      ; the pictures (the last never any)
wviews:         ds.b    WV_MAX*WV_SIZE          ; those shown, as large as they are
wv_clock:       ds.l    1
wp_box:         ds.l    4
wp_file:        ds.l    1                       ; the file read last
wp_used:        ds.b    256
own_at:         ds.l    1                       ; what was copied here with pictures: its letters, styles and looks
own_len:        ds.l    1
own_stamp:      ds.l    1                       ; … and a picture alone: its number on the scrap
rs_at:          ds.l    1                       ; the picture whose corner is held, …
rs_from:        ds.l    4                       ; … where it is, …
rs_box:         ds.l    4                       ; … and as large as it will be
rs_look:        ds.w    1
rs_held:        ds.w    1
rs_text:        ds.b    40
pic_bytes:      ds.b    8
px_of_pic:      ds.l    1                       ; the picture read last, its pixels
px_rgb:         ds.l    1
px_new:         ds.l    1
px_ow:          ds.l    1                       ; so many are wanted
px_oh:          ds.l    1
px_sw:          ds.l    1                       ; … of so many
px_sh:          ds.l    1
px_n:           ds.l    1
px_shift:       ds.w    1
px_last:        ds.w    1
px_rows:        ds.l    4
px_pal:         ds.l    256
px_cols:        ds.l    4*PNG_MAXW
px_row:         ds.l    PNG_MAXW
pr_top:         ds.l    1
pr_all:         ds.l    1
pr_gap:         ds.l    1
pr_row:         ds.l    1
pr_rows:        ds.l    1
po_inks:        ds.b    PO_INKS*4
                even
        text
