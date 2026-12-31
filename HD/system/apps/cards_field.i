; cards_field.i — the kinds of field a card has: one line, several lines (notes, a recipe), and a picture.
;
; A card (CARD bytes) has a slot of FLEN bytes for each field. A field of one line is in its slot. The text of one of
; several lines, and a picture's path, are in the pool, one after another, and the slot has where (a long, 0: nothing)
; and how much room it has there (a long). A text that grows out of its room moves to the pool's end; when that is full
; the texts are put together again (pool_pack). Cards are sorted, moved and undone with their slots as they are.
;
; In a .cards file, which is a CSV, a field's name says its kind: "Recipe (lines)", "Portrait (picture)". A field
; called Notes has several lines without saying so. Any other CSV with a text longer than a line, or with line ends in
; it, has several lines there too.

        text

; Field D1 of card A2 → A0 its text
field_at:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  d1,d0
        lea     kinds,a0
        tst.w   (a0,d0.l*2)
        bne.s   .long
        lsl.l   #6,d0                           ; (× FLEN)
        lea     (a2,d0.l),a0
.done:  move.l  (sp)+,d0
        rts
.long:  lsl.l   #6,d0
        move.l  (a2,d0.l),d0
        beq.s   .none
        move.l  pool,a0
        add.l   d0,a0
        bra.s   .done
.none:  lea     txt_empty,a0
        bra.s   .done

; The kind of field D1 → D0 (K_LINE: Z set)
kind_of:
        move.l  a0,-(sp)
        moveq   #0,d0
        move.w  d1,d0
        lea     kinds,a0
        move.w  (a0,d0.l*2),d0
        move.l  (sp)+,a0
        tst.w   d0
        rts

; The text A0 (not one in the pool) in field D1 of card A2, cut if it is too long → Z set if there was room for it
put_field:
        movem.l d0-d4/a0-a3,-(sp)
        moveq   #0,d4
        move.w  d1,d4
        lsl.l   #6,d4
        lea     (a2,d4.l),a3                    ; A3 its slot
        bsr.s   kind_of
        bne.s   .long
        move.l  a3,a1
        moveq   #FLEN,d0
        bsr     copy_n
        bra.s   .put_there
.long:  move.l  a0,a1                           ; D2 its bytes, the 0 too
.len:   tst.b   (a1)+
        bne.s   .len
        move.l  a1,d2
        sub.l   a0,d2
        cmp.l   #NOTE_MAX,d2
        bls.s   .some
        move.l  #NOTE_MAX,d2
.some:  cmp.l   #1,d2
        bne.s   .text
        clr.l   (a3)
        clr.l   4(a3)
        bra.s   .put_there
.text:  cmp.l   4(a3),d2
        bls.s   .copy
        moveq   #0,d3                           ; more room than it has: an eighth more than it needs, when it is typed
        tst.w   reading
        bne.s   .much
        move.l  d2,d3
        lsr.l   #3,d3
.much:  add.l   d2,d3
        add.l   #15,d3
        and.l   #-16,d3
        bsr.s   pool_room
        beq.s   .full
        move.l  d0,(a3)
        move.l  d3,4(a3)
.copy:  move.l  pool,a1
        add.l   (a3),a1
        move.l  d2,d0
        bsr     copy_n
.put_there:
        movem.l (sp)+,d0-d4/a0-a3
        cmp.w   d0,d0                           ; (Z set)
        rts
.full:  movem.l (sp)+,d0-d4/a0-a3
        cmp.l   #0,sp                           ; (Z clear)
        rts

; D3 bytes at the pool's end → D0 where; Z set if there is not room for them
pool_room:
        move.l  pool_top,d0
        add.l   d3,d0
        cmp.l   #POOL_MAX,d0
        bls.s   .there
        tst.w   reading                         ; (nothing to put together, and fbuf has the file)
        bne.s   .none
        bsr.s   pool_pack
        move.l  pool_top,d0
        add.l   d3,d0
        cmp.l   #POOL_MAX,d0
        bls.s   .there
.none:  moveq   #0,d0
        rts
.there: move.l  pool_top,d0
        add.l   d3,pool_top
        tst.l   d0
        rts

; The pool's texts put together, through fbuf: the room between them, and those no field has any longer, given back
pool_pack:
        movem.l d0-d5/a0-a4,-(sp)
        move.l  fbuf,a3                         ; A3 where the next goes, D5 its place in the pool
        moveq   #POOL_START,d5
        moveq   #0,d4                           ; each card
.card:  cmp.w   ncards,d4
        bhs.s   .back
        move.w  d4,d0
        bsr     card_at
        moveq   #0,d1
.field: cmp.w   nfields,d1
        bhs.s   .next
        bsr     kind_of
        beq.s   .on
        move.l  d1,d0
        lsl.l   #6,d0
        lea     (a2,d0.l),a4
        move.l  (a4),d0
        beq.s   .on
        move.l  pool,a0
        add.l   d0,a0
        move.l  d5,(a4)
        move.l  4(a4),d2
        add.l   d2,d5
        lsr.l   #2,d2
.cp:    move.l  (a0)+,(a3)+
        subq.l  #1,d2
        bne.s   .cp
.on:    addq.w  #1,d1
        bra.s   .field
.next:  addq.w  #1,d4
        bra.s   .card
.back:  move.l  d5,pool_top
        moveq   #POOL_START,d0
        sub.l   d0,d5
        lsr.l   #2,d5
        move.l  fbuf,a0
        move.l  pool,a1
        add.l   d0,a1
        bra.s   .bn
.bc:    move.l  (a0)+,(a1)+
.bn:    subq.l  #1,d5
        bpl.s   .bc
        movem.l (sp)+,d0-d5/a0-a4
        rts

; ── A field's kind ───────────────────────────────────────────────────────────

; Field D1, one line until now, has several from now on, in every card → Z set if there was room for them
kind_long:
        movem.l d0/d2-d3/a0-a2,-(sp)
        moveq   #0,d3                           ; (all of them at their longest)
        move.w  ncards,d3
        mulu.w  #FLEN+32,d3
        bsr     pool_room
        beq.s   .full
        sub.l   d3,pool_top
        moveq   #0,d2                           ; each card
.card:  cmp.w   ncards,d2
        bhs.s   .done
        move.w  d2,d0
        bsr     card_at
        moveq   #K_LINE,d0
        bsr.s   .be
        bsr     field_at
        lea     kind_buf,a1
        bsr     copy
        move.l  d1,d0
        and.l   #$FFFF,d0
        lsl.l   #6,d0
        clr.l   (a2,d0.l)
        clr.l   4(a2,d0.l)
        moveq   #K_LINES,d0
        bsr.s   .be
        lea     kind_buf,a0
        bsr     put_field
        addq.w  #1,d2
        bra.s   .card
.done:  moveq   #K_LINES,d0
        bsr.s   .be
        movem.l (sp)+,d0/d2-d3/a0-a2
        cmp.w   d0,d0
        rts
.full:  movem.l (sp)+,d0/d2-d3/a0-a2
        cmp.l   #0,sp
        rts
.be:    lea     kinds,a0                        ; the field's kind D0
        move.w  d0,(a0,d1.w*2)
        rts

; Field → One Line, Several Lines (D2 the kind): the field in use, in every card
set_kind:
        move.w  focus,d0
        bmi.s   .which
        cmp.w   #F_SEARCH,d0
        beq.s   .which
        bsr     field_in_use
        move.l  d0,d1
        bsr     kind_of
        cmp.w   d2,d0
        beq     redraw_only
        cmp.w   #K_PICTURE,d0
        beq     beep_none
        tst.w   d1                              ; (the list shows it)
        beq.s   .first
        cmp.w   #K_LINES,d2
        bne.s   .one
        bsr     remember
        bsr     kind_long
        bne.s   .full
        bra     .set
.which: move.l  #txt_whichfield,msg
        bra     beep_none
.first: move.l  #txt_firstline,msg
        bra     beep_none
.full:  move.l  #txt_poolfull,msg
        bra     beep_none
.long:  move.l  #txt_longer,msg
        bra     beep_none
        ; one line: only if none of them has more than one line has room for
.one:   moveq   #0,d3
.look:  cmp.w   ncards,d3
        bhs.s   .fits
        move.w  d3,d0
        bsr     card_at
        bsr     field_at
        bsr     is_line
        bne.s   .long
        addq.w  #1,d3
        bra.s   .look
.fits:  bsr     remember
        lea     kinds,a3
        moveq   #0,d3
.card:  cmp.w   ncards,d3
        bhs.s   .lined
        move.w  d3,d0
        bsr     card_at
        move.w  #K_LINES,(a3,d1.w*2)
        bsr     field_at
        lea     kind_buf,a1
        bsr     copy
        move.w  #K_LINE,(a3,d1.w*2)
        lea     kind_buf,a0
        bsr     put_field
        addq.w  #1,d3
        bra.s   .card
.lined: move.w  #K_LINE,(a3,d1.w*2)
.set:   move.w  #1,modified
        clr.w   u_kind
        move.l  #-1,fcur
        bra     redraw

; Z set if the text A0 is one a field of one line has room for
is_line:
        movem.l d0-d1/a0,-(sp)
        moveq   #FLEN-1,d1
.each:  move.b  (a0)+,d0
        beq.s   .yes
        cmp.b   #10,d0
        beq.s   .no
        dbf     d1,.each
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; ── In a file ────────────────────────────────────────────────────────────────

; The kind a field named A0 has if its file does not say → D0
kind_named:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  a0,a2
        lea     note_names,a1
.word:  tst.b   (a1)
        beq.s   .no
        move.l  a2,a0
.cmp:   move.b  (a0)+,d0
        bsr     lower
        move.b  (a1)+,d1
        cmp.b   d1,d0
        bne.s   .other
        tst.b   d0
        bne.s   .cmp
        moveq   #K_LINES,d0
        bra.s   .done
.other: tst.b   d1                              ; (past the rest of this one)
        beq.s   .word
.past:  tst.b   (a1)+
        bne.s   .past
        bra.s   .word
.no:    moveq   #K_LINE,d0
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts

; A field's name as its file has it, A0: what it says of its kind taken off → D0 the kind
kind_said:
        movem.l d1-d2/a0-a3,-(sp)
        move.l  a0,a3
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #1,a0                           ; A0 its end
        lea     kind_words,a1
        moveq   #0,d2                           ; each kind
.kind:  move.l  a1,a2
.wend:  tst.b   (a2)+
        bne.s   .wend
        move.l  a2,d1
        sub.l   a1,d1
        subq.l  #1,d1                           ; D1 the word's bytes
        move.l  a0,d0
        sub.l   a3,d0
        cmp.l   d1,d0
        bls.s   .next                           ; (a name before it)
        movem.l a0/a2,-(sp)
        sub.l   d1,a0
        move.l  a0,a2
.cmp:   move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .differ
        tst.b   d0
        bne.s   .cmp
        clr.b   (a2)
        addq.l  #8,sp
        move.l  d2,d0
        bra.s   .done
.differ:
        movem.l (sp)+,a0/a2
.next:  move.l  a2,a1
        addq.w  #1,d2
        cmp.w   #3,d2
        blo.s   .kind
        move.l  a3,a0
        bsr     kind_named
.done:  movem.l (sp)+,d1-d2/a0-a3
        rts

; Field D1's name as the file is to have it, at A1 (A1 left at its end)
name_said:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d0
        move.w  d1,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a0
        add.l   d0,a0
        bsr     kind_named
        move.w  d0,d2
        bsr     append
        tst.w   d1                              ; (the first has one line whatever it is called)
        beq.s   .done
        bsr     kind_of
        cmp.w   d2,d0
        beq.s   .done                           ; (its name says it)
        lea     kind_words,a0
.word:  tst.w   d0
        beq.s   .put
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bra.s   .word
.put:   bsr     append
.done:  movem.l (sp)+,d0-d2/a0
        rts

; ── Drawn ────────────────────────────────────────────────────────────────────

; How high field D1's place is → D0 (a picture's: as wide as it is)
field_high:
        movem.l d1-d3/a0,-(sp)
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .picture
        cmp.w   #K_LINES,d0
        beq.s   .lines
        moveq   #FIELD_H,d0
.done:  movem.l (sp)+,d1-d3/a0
        rts
.picture:
        bsr.s   photo_wide
        bra.s   .done
.lines: lea     kinds,a0                        ; those of several lines share what the others leave of the window
        moveq   #0,d2                           ; D2 how many they are, D3 what is left
        moveq   #0,d3
        move.w  win_h,d3
        sub.w   #TOP_H+STATUS_H+(2*CARD_PAD)+10,d3
        moveq   #0,d1
.each:  cmp.w   nfields,d1
        bhs.s   .shared
        move.w  (a0,d1.l*2),d0
        bne.s   .long
        sub.w   #FIELD_GAP,d3
        bra.s   .next
.long:  cmp.w   #K_LINES,d0
        bne.s   .next
        subq.w  #FIELD_GAP-FIELD_H,d3
        addq.w  #1,d2
.next:  addq.w  #1,d1
        bra.s   .each
.shared:
        ext.l   d3
        divs.w  d2,d3
        moveq   #0,d0                           ; (never less than two lines)
        move.w  d3,d0
        cmp.w   #NOTE_LEAST,d3
        bge.s   .done
        moveq   #NOTE_LEAST,d0
        bra.s   .done

; How wide the picture's place is, and as high → D0
photo_wide:
        moveq   #0,d0
        move.w  win_w,d0
        sub.w   #LIST_W,d0
        bpl.s   .some
        moveq   #0,d0
.some:  divu.w  #3,d0
        and.l   #$FFFF,d0
        cmp.w   #PHOTO_LEAST,d0
        bhs.s   .most
        moveq   #PHOTO_LEAST,d0
.most:  cmp.w   #PHOTO_MOST,d0
        bls.s   .done
        move.w  #PHOTO_MOST,d0
.done:  rts

; Field D1's place on the card: D1 its x, D2 its y, D3 its width (its height: field_high). A picture has its own, at
; the card's right; the fields beside it are as much narrower
field_place:
        movem.l d0/d4-d5,-(sp)
        moveq   #TOP_H+CARD_PAD+6,d2
        moveq   #0,d4
        move.w  d1,d4                           ; D4 the field
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .photo
        moveq   #0,d1                           ; under those before it
.each:  cmp.w   d4,d1
        bhs.s   .there
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .next
        bsr     field_high
        add.w   d0,d2
        addq.w  #FIELD_GAP-FIELD_H,d2
.next:  addq.w  #1,d1
        bra.s   .each
.there: move.l  #LIST_W+CARD_PAD+8+LABEL_W,d1
        moveq   #0,d3
        move.w  win_w,d3
        sub.w   d1,d3
        sub.w   #CARD_PAD+12,d3
        bsr.s   photo_low
        cmp.w   d0,d2
        bge.s   .done
        bsr     photo_wide
        sub.w   d0,d3
        subq.w  #4,d3
        cmp.w   #24,d3
        bge.s   .done
        moveq   #24,d3
        bra.s   .done
.photo: bsr     photo_wide
        move.l  d0,d3
        moveq   #0,d1
        move.w  win_w,d1
        sub.w   #CARD_PAD+8,d1
        sub.w   d3,d1
.done:  movem.l (sp)+,d0/d4-d5
        rts

; Where the picture's place ends, its name under it too → D0 (0: the cards have none)
photo_low:
        move.l  d1,-(sp)
        bsr.s   photo_field
        moveq   #0,d0
        tst.l   d1
        bmi.s   .done
        bsr     photo_wide
        add.w   #TOP_H+CARD_PAD+6+PHOTO_NAME,d0
.done:  move.l  (sp)+,d1
        tst.w   d0
        rts

; The field that is a picture → D1 (−1: none is)
photo_field:
        move.l  d0,-(sp)
        moveq   #0,d1
.each:  cmp.w   nfields,d1
        bhs.s   .none
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .done
        addq.w  #1,d1
        bra.s   .each
.none:  moveq   #-1,d1
.done:  move.l  (sp)+,d0
        rts

; How high the card is → D4
card_high:
        movem.l d0-d3,-(sp)
        moveq   #0,d4
        moveq   #0,d1
.each:  cmp.w   nfields,d1
        bhs.s   .low
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .next
        bsr     field_high
        add.w   d0,d4
        addq.w  #FIELD_GAP-FIELD_H,d4
.next:  addq.w  #1,d1
        bra.s   .each
.low:   bsr.s   photo_low                       ; (the picture whole)
        beq.s   .done
        sub.w   #TOP_H+CARD_PAD+6,d0
        cmp.w   d4,d0
        bls.s   .done
        move.w  d0,d4
.done:  add.w   #10,d4
        movem.l (sp)+,d0-d3
        rts

; The menu Field's ticks: the kind of the field in use
ticks:  movem.l d0-d1,-(sp)
        and.w   #$FFFF-MENU_CHECKED,mi_line
        and.w   #$FFFF-MENU_CHECKED,mi_lines
        tst.w   nfields
        beq.s   .done
        bsr     field_in_use
        move.l  d0,d1
        bsr     kind_of
        bne.s   .lines
        or.w    #MENU_CHECKED,mi_line
        bra.s   .done
.lines: cmp.w   #K_LINES,d0
        bne.s   .done
        or.w    #MENU_CHECKED,mi_lines
.done:  movem.l (sp)+,d0-d1
        rts

        data

txt_whichfield: dc.b    "Press the field first",0
txt_firstline:  dc.b    "The first field is what the list shows: it has one line",0
txt_longer:     dc.b    "Some cards have more there than one line has room for",0
txt_poolfull:   dc.b    "There is no room for more text in this file",0
txt_lost:       dc.b    "Not all of its text had room here: save it under another name",0
kind_words:     dc.b    " (line)",0," (lines)",0," (picture)",0
note_names:     dc.b    "notes",0,"note",0,"anteckningar",0,"anteckning",0,0
                even

        bss

kinds:          ds.w    NF                      ; each field's: K_…
pool:           ds.l    1                       ; the longer texts (in room) …
pool_top:       ds.l    1                       ; … where the next goes
reading:        ds.w    1                       ; a file is read: fbuf is taken
lost:           ds.w    1                       ; … and had more text than there was room for
kind_buf:       ds.b    PATH+8

        text
