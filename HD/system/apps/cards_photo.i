; cards_photo.i — a picture on each card: a PNG, an .n68i or a drawing of Draft's, by its file's name (../pictures.s
; reads and sizes them). The cards have one field for it at most, at their right, its name under it.
;
; What a field has is the file's path from the drive's top. In a .cards file it is the name alone, if the picture is
; beside it or in a folder there: the folder can be moved with its pictures.

        text

; Field D1, the picture's, on the card
photo_draw:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d7
        move.w  d1,d7
        bsr     field_place
        move.l  d3,d4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        move.l  #C_EDGE,d5
        cmp.w   focus,d7
        bne.s   .frame
        moveq   #C_ACCENT,d5
.frame: rom     ROM_GFXFRAME
        movem.l d1-d4,photo_box
        move.l  d7,d1
        bsr     field_ptr
        cmp.l   #0,a0
        beq     .empty
        tst.b   (a0)
        beq     .empty
        bsr     pic_kept                        ; → A3
        tst.w   PI_STATE(a3)
        ble     .missing
        movem.l photo_box,d1-d4                 ; in it, D5 × D6
        addq.l  #2,d1
        addq.l  #2,d2
        subq.l  #4,d3
        subq.l  #4,d4
        cmp.w   #2,PI_STATE(a3)                 ; (a small picture as it is; a drawing as large as there is room for)
        beq.s   .fit
        move.l  PI_W(a3),d5
        move.l  PI_H(a3),d6
        cmp.l   d3,d5
        bhi.s   .fit
        cmp.l   d4,d6
        bls.s   .sized
.fit:   move.l  d3,d5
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
        bne.s   .sized
        moveq   #1,d6
.sized: sub.l   d5,d3
        lsr.l   #1,d3
        add.l   d3,d1
        sub.l   d6,d4
        lsr.l   #1,d4
        add.l   d4,d2
        move.l  d5,d3
        move.l  d6,d4
        clr.w   pic_use_as
        clr.w   pic_full
        move.l  #$FFFFFF,pic_ground             ; (a card is white)
        clr.l   pic_ink
        bsr     pic_sized                       ; → A0
        beq.s   .missing
        rom     ROM_GFXPICTURE
        bra.s   .done
.missing:
        lea     txt_gone,a0
        bra.s   .say
.empty: lea     txt_photo,a0
.say:   moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d5
        movem.l photo_box,d1-d4
        sub.l   d5,d3
        asr.l   #1,d3
        add.l   d3,d1
        lsr.l   #1,d4
        add.l   d4,d2
        subq.l  #5,d2
        move.l  #C_FAINT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; A press at D5, D6 (D7 what was held): on the picture's place → D0 1, D4 its field; on its name under it → 2; 0 neither
photo_hit:
        movem.l d1-d3,-(sp)
        bsr     shown_card
        tst.l   d0
        bmi.s   .no
        bsr     photo_field
        tst.l   d1
        bmi.s   .no
        move.l  d1,d4
        bsr     field_place
        move.w  d5,d0
        sub.w   d1,d0
        cmp.w   d3,d0
        bhs.s   .no
        move.w  d6,d0
        sub.w   d2,d0
        cmp.w   d3,d0
        blo.s   .on
        sub.w   d3,d0
        cmp.w   #PHOTO_NAME,d0
        bhs.s   .no
        moveq   #2,d0
        bra.s   .done
.on:    moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d1-d3
        rts

; The picture (field D4) pressed: in use; none there yet, or a double-click: chosen from the drive
photo_press:
        move.w  d4,focus
        clr.w   u_kind
        btst    #4,d7
        bne     photo_sheet
        move.l  d4,d1
        bsr     field_ptr
        tst.b   (a0)
        beq     photo_sheet
        bra     redraw_only

; A key (D2, D3 those held) with the picture in use
photo_key:
        btst    #3,d3
        bne.s   .cmd
        cmp.w   #KEY_BACKSPACE,d2
        beq     photo_remove
        cmp.w   #KEY_DELETE,d2
        beq     photo_remove
        cmp.w   #KEY_SPACE,d2
        beq     photo_sheet
        cmp.l   #32,d1
        bhs     none
        bra     key_other
.cmd:   cmp.w   #KEY_V,d2
        bne     none
; Cmd+V with no text in use: what was copied last, if that is a picture
photo_vkey:
        move.l  #kind_buf,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   photo_paste
        move.l  #txt_whichfield,msg             ; (letters: where to?)
        bra     beep_none

; Paste Picture: what was copied in Paint, Draft, Solid, Folio or Calc, put beside the cards as a file of its own
photo_paste:
        move.l  #txt_nameit,d0
        tst.b   keep
        beq.s   photo_no
        bsr     shown_card
        tst.l   d0
        bmi.s   photo_nocard
        bsr     pic_scrapped                    ; → pic_new
        beq.s   photo_no
        lea     pic_new,a0
        bsr.s   photo_use
        or.l    #APP_RELOAD,d0
        rts
photo_nocard:
        move.l  #txt_nocard,d0
photo_no:
        move.l  d0,msg
        bra     beep_none

; Picture… (Cmd+I): a sheet
photo_sheet:
        bsr     shown_card
        tst.l   d0
        bmi.s   photo_nocard
        lea     keep,a0
        tst.b   (a0)
        bne.s   .there
        sub.l   a0,a0
.there: moveq   #FS_OPEN,d0
        moveq   #S_PHOTO,d1
        lea     pic_kinds,a1
        lea     txt_t_photo,a2
        bsr     fs_start
        bra     redraw_only

; The file A0 (from the drive's top): the picture of the card shown, in a field made for it if the cards have none
photo_use:
        movem.l d1-d3/a1-a3,-(sp)
        lea     photo_path,a1
        bsr     copy
        bsr     shown_card
        move.l  d0,d3
        move.l  #txt_nocard,d0
        tst.l   d3
        bmi.s   .no
        bsr     photo_field
        tst.l   d1
        bpl.s   .have
        move.l  #txt_eight,d0
        cmp.w   #NF,nfields
        bhs.s   .no
        bsr     remember
        bsr.s   photo_add                       ; → D1
        bra.s   .put
.have:  bsr     remember
.put:   move.l  d3,d0
        bsr     card_at
        lea     photo_path,a0
        move.l  #txt_poolfull,d0
        bsr     put_field
        bne.s   .no
        move.w  d1,focus
        move.w  #1,modified
        bsr     pic_changed                     ; (read again, if it was kept)
        bsr     pic_kept                        ; (now, to say if it cannot be)
        tst.w   PI_STATE(a3)
        bgt.s   .done
        move.l  pic_bad,d0
.no:    move.l  d0,msg
        bsr     beep
.done:  movem.l (sp)+,d1-d3/a1-a3
        bra     redraw

; A field for a picture, the last → D1
photo_add:
        movem.l d0/d2/a0-a2,-(sp)
        moveq   #0,d1
        move.w  nfields,d1
        lea     kinds,a0
        move.w  #K_PICTURE,(a0,d1.l*2)
        move.l  d1,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a1
        add.l   d0,a1
        lea     txt_photo,a0
        bsr     append
        move.l  d1,d2
        lsl.l   #6,d2
        moveq   #0,d0
.card:  cmp.w   ncards,d0
        bhs.s   .done
        bsr     card_at
        clr.l   (a2,d2.l)
        clr.l   4(a2,d2.l)
        addq.w  #1,d0
        bra.s   .card
.done:  addq.w  #1,nfields
        movem.l (sp)+,d0/d2/a0-a2
        rts

; Remove Picture (Backspace): the card shown has none
photo_remove:
        bsr     photo_field
        tst.l   d1
        bmi     beep_none
        bsr     field_ptr
        cmp.l   #0,a0
        beq     beep_none
        tst.b   (a0)
        beq     beep_none
        bsr     remember
        bsr     shown_card
        bsr     card_at
        lea     txt_empty,a0
        bsr     put_field
        move.w  #1,modified
        bra     redraw

; Whether the file A0 is a picture, by its name → Z set if it is
is_photo:
        movem.l d0-d1/a0-a3,-(sp)
        move.l  a0,a3
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; A1 its end
        lea     pic_kinds,a2
.kind:  tst.b   (a2)
        beq.s   .no
        move.l  a2,a0
.len:   tst.b   (a0)+
        bne.s   .len
        move.l  a0,d1                           ; D1 the next kind
        sub.l   a2,a0
        move.l  a1,d0
        sub.l   a0,d0
        addq.l  #1,d0
        cmp.l   a3,d0
        blo.s   .other
        move.l  d0,a0
.cmp:   move.b  (a0)+,d0
        bsr     lower
        cmp.b   (a2)+,d0
        bne.s   .other
        tst.b   d0
        bne.s   .cmp
        bra.s   .done
.other: move.l  d1,a2
        bra.s   .kind
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a3
        rts

        data

txt_photo:      dc.b    "Picture",0
txt_gone:       dc.b    "Not found",0
txt_t_photo:    dc.b    "A Picture for This Card",0
txt_nocard:     dc.b    "New makes a card first",0
txt_eight:      dc.b    "There are eight fields, and no room for one more",0
txt_nameit:     dc.b    "Save the cards first (Cmd+S): the picture goes beside them",0
                even

        bss

photo_box:      ds.l    4
photo_path:     ds.b    PIC_PATH
photo_name:     ds.b    PIC_PATH                ; … as the file has it
                even

        text
