; show_picture.i — pictures on Show's slides: a PNG or an .n68i, a file of its own that the show names (a line
; "! ship.png" in it: beside the show, or a path from the drive's top). A picture is read once, as red, green, blue
; and how much of it is there, and made as large as it is to be seen from that, dithered in NovaOS's colours: once
; for its miniature, once for the slide shown large and once for Play (in all its colours: show_play.i), each kept until it is to be another size.
;
; Where it is follows from what the slide has: alone, the whole slide; under a title, all there is; beside a text,
; the right half; on a title page, above the title.
;
; A drawing of Draft's (an .n68d) is a picture too: what is kept of it is the picture of lines Draft has put in its
; file (../vector.s), and it is drawn from that in each size, on the slide's own ground. On a dark one what is black
; in it is as light as the slide's text.

PICS            equ     24                      ; so many are kept (../pictures.s)

        text

; ── Where it is, and drawn ───────────────────────────────────────────────────

; What there is of slide A2 → sl_pic: 0 no picture, 1 beside its text, 2 under its title, 3 alone, 4 above its title
pic_place:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        tst.b   S_PICTURE(a2)
        beq.s   .done
        moveq   #0,d1                           ; (what is typed in is there, if empty)
        tst.w   rec
        beq.s   .field
        move.w  field,d1
.field: moveq   #1,d0
        tst.b   S_BODY(a2)
        bne.s   .text
        cmp.w   #2,d1
        beq.s   .text
        moveq   #2,d0
        tst.b   S_TITLE(a2)
        bne.s   .text
        tst.w   d1
        bne.s   .text
        moveq   #3,d0
        bra.s   .done
.text:  tst.w   S_LAYOUT(a2)
        bne.s   .done
        moveq   #4,d0
.done:  move.w  d0,sl_pic
        movem.l (sp)+,d0-d1
        rts

; Slide A2's picture as large as there is room for in the middle of D1, D2, D3 wide and D4 high
pic_draw:
        movem.l d0-d7/a0-a3,-(sp)
        cmp.l   #8,d3
        blt     .out
        cmp.l   #8,d4
        blt     .out
        movem.l d1-d4,pic_box
        bsr     pic_find                        ; → A3
        tst.w   PI_STATE(a3)
        ble.s   .missing
        move.l  d3,d5                           ; D5 × D6
        move.l  d3,d6
        mulu.l  PI_H(a3),d6
        divu.l  PI_W(a3),d6
        cmp.l   d4,d6
        bls.s   .fits
        move.l  d4,d6
        move.l  d4,d5
        mulu.l  PI_W(a3),d5
        divu.l  PI_H(a3),d5
.fits:  tst.l   d5
        bne.s   .wide
        moveq   #1,d5
.wide:  tst.l   d6
        bne.s   .high
        moveq   #1,d6
.high:  sub.l   d5,d3
        asr.l   #1,d3
        add.l   d3,d1
        sub.l   d6,d4
        asr.l   #1,d4
        add.l   d4,d2
        move.l  d5,d3
        move.l  d6,d4
        bsr     pic_look
        bsr     pic_sized                       ; → A0
        beq.s   .missing
        tst.w   playing
        bne.s   .play
        rom     ROM_GFXPICTURE
        bra     .out
.play:  move.l  a0,play_pic                     ; (put there when the slide has all its colours)
        movem.l d1-d4,play_box
        bra     .out
.missing:                                       ; a frame where it would be, and which it is
        tst.w   playing
        bne.s   .out
        movem.l pic_box,d1-d4
        moveq   #0,d5
        move.w  c_accent,d5
        rom     ROM_GFXFRAME
        tst.w   rec
        beq.s   .out
        lea     line,a1
        lea     txt_nopic,a0
        bsr     append
        lea     S_PICTURE(a2),a0
        bsr     append
        clr.b   (a1)
        lea     line,a0
        addq.l  #6,d1
        addq.l  #6,d2
        move.l  d5,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.out:   movem.l (sp)+,d0-d7/a0-a3
        rts

; Slide A2's picture → A3 its place among those kept (../pictures.s)
pic_find:
        movem.l a0-a1,-(sp)
        lea     S_PICTURE(a2),a0
        lea     pic_path,a1
        bsr     pic_whole_path
        move.l  a1,a0
        bsr     pic_kept
        movem.l (sp)+,a0-a1
        rts

; What it is made for: the miniature, the slide shown large or Play, on the slide's ground
pic_look:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d0
        tst.w   rec
        beq.s   .which
        moveq   #1,d0
.which: move.w  playing,pic_full
        beq.s   .kept
        moveq   #2,d0
.kept:  move.w  d0,pic_use_as
        lea     themes,a0
        move.w  theme,d0
        mulu.w  #12,d0
        add.l   d0,a0
        bsr.s   .colour
        move.l  d1,pic_ground
        addq.l  #4,a0                           ; (its text's colour, after the title's)
        bsr.s   .colour
        move.l  d1,pic_ink
        movem.l (sp)+,d0-d2/a0
        rts
; The theme's colour whose red, green and blue are at A0 → D1 $00RRGGBB
.colour:
        moveq   #0,d1
        move.b  (a0)+,d1
        mulu.w  #51,d1
        lsl.l   #8,d1
        moveq   #0,d2
        move.b  (a0)+,d2
        mulu.w  #51,d2
        move.b  d2,d1
        lsl.l   #8,d1
        moveq   #0,d2
        move.b  (a0),d2
        mulu.w  #255,d2
        addq.w  #2,d2
        lsr.w   #2,d2
        move.b  d2,d1
        rts

; The show is to be another file: every slide's picture from the drive's top (keep the old one's) …
pics_whole:
        movem.l d7/a0-a2,-(sp)
        moveq   #0,d7
.each:  cmp.w   count,d7
        bhs.s   .done
        move.l  d7,d0
        bsr     slide_at
        tst.b   S_PICTURE(a2)
        beq.s   .next
        lea     S_PICTURE(a2),a0
        lea     pic_path,a1
        bsr     pic_whole_path
        bsr.s   pic_put
.next:  addq.w  #1,d7
        bra.s   .each
.done:  movem.l (sp)+,d7/a0-a2
        rts
; … and those beside it by their names (keep the new one's)
pics_beside:
        movem.l d7/a0-a2,-(sp)
        moveq   #0,d7
.each:  cmp.w   count,d7
        bhs.s   .done
        move.l  d7,d0
        bsr     slide_at
        tst.b   S_PICTURE(a2)
        beq.s   .next
        lea     S_PICTURE(a2),a0
        lea     pic_path,a1
        bsr     pic_beside
        bsr.s   pic_put
.next:  addq.w  #1,d7
        bra.s   .each
.done:  movem.l (sp)+,d7/a0-a2
        rts
; pic_path in slide A2, if there is room for it → Z set if not
pic_put:
        movem.l d0/a0-a1,-(sp)
        lea     pic_path,a0
        moveq   #0,d0
.long:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .long
        cmp.l   #PICTURE_MAX,d0
        bhi.s   .no
        lea     pic_path,a0
        lea     S_PICTURE(a2),a1
        bsr     copy
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── The menu's ───────────────────────────────────────────────────────────────

; Picture… (Cmd+I): a sheet
pic_choose:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .there
        sub.l   a0,a0
.there: moveq   #FS_OPEN,d0
        moveq   #S_PICTURES,d1
        lea     pic_kinds,a1
        lea     txt_t_picture,a2
        bsr     fs_start
        bra     redraw

; The file chosen, A0: the slide's
pic_chosen:
        lea     new_path,a1
        bsr     copy
        move.l  a1,a0
pic_use:                                        ; (A0: a file; read again if it was kept)
        movem.l a1-a3,-(sp)
        bsr     pic_changed
        lea     pic_path,a1
        bsr     pic_beside
        bsr     cur_slide
        bsr     pic_put
        beq.s   .long
        clr.w   field
        bsr     touched
        bsr     pic_find                        ; (read now, to say if it could not be)
        tst.w   PI_STATE(a3)
        bgt.s   .done
        bsr     beep
        move.l  pic_bad,msg
        bra.s   .done
.long:  bsr     beep
        move.l  #txt_longpath,msg
.done:  movem.l (sp)+,a1-a3
        bra     redraw

; Remove Picture
pic_remove:
        bsr     cur_slide
        tst.b   S_PICTURE(a2)
        beq     none
        clr.b   S_PICTURE(a2)
        bsr     touched
        bra     redraw

; Paste Picture (Cmd+V): what was copied in Paint, Draft, Solid, Folio or Calc, put beside the show as a file of its
; own: a drawing as one, so that Draft can go on with it
pic_paste:
        move.l  #txt_nameit,d0
        tst.b   keep
        beq.s   .no
        bsr     pic_scrapped                    ; → pic_new
        beq.s   .no
        lea     pic_new,a0
        bsr     pic_use
        or.l    #APP_RELOAD,d0
        rts
.no:    move.l  d0,msg
        bsr     beep
        bra     redraw

        data

txt_nopic:      dc.b    "No picture: ",0
txt_longpath:   dc.b    "Its path is too long",0
txt_nameit:     dc.b    "Save this show first (Cmd+S): the picture goes beside it",0
txt_t_picture:  dc.b    "A Picture for This Slide",0
                even

        bss

pic_box:        ds.l    4
sl_pic:         ds.w    1
pic_path:       ds.b    PATH+PATH
                even

        text
