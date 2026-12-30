; draft_picture.i — Draft: the drawing as a picture of lines (../vector.s says what one is), which every file it
; saves has after the drawing, and what is copied and pasted.
;
;   make_picture   D0 = 0: of all that is shown, 1: of what is chosen; D1 = its stamp → A0 it, D0 its bytes (to be
;                  freed); Z set if there is nothing to be seen, or no room
;
; It is drawn twice as it is on paper, REC_PPM pixels a millimetre: seg, fill and wipe come here while recording
; is not 0. The first time (1) tells how far it goes, the second (2) keeps each line and each letter's edge.

REC_MAX         equ     4194304                 ; a picture's bytes, at most
REC_POINTS      equ     30000                   ; … and a line's points
REC_FREE        equ     50                      ; so much free round it, in hundredths of a millimetre
REC_SIDE        equ     65000                   ; so large at most, in its own units
COPY_PPM        equ     4                       ; copied for Paint too: so many pixels a millimetre …
COPY_SIDE       equ     1280                    ; … but so many at most

make_picture:
        movem.l d1-d7/a1-a6,-(sp)
        move.l  d0,rec_chosen
        move.l  d1,rec_stamp
        clr.l   rec_pic
        bsr     keep_view2
        fmove.d zero,fp0
        fmove.d fp0,v_ox
        fmove.d fp0,v_oy
        fmove.d rec_ppm,fp0
        fmove.d fp0,v_ppm
        moveq   #0,d0
        move.w  den,d0
        mulu.l  #UNIT,d0
        fdiv.l  d0,fp0
        fmove.d fp0,v_scale
        move.l  #-1000000000,d0                 ; (nothing is out of sight)
        move.l  d0,clip_l
        move.l  d0,clip_t
        neg.l   d0
        move.l  d0,clip_r
        move.l  d0,clip_b
        fmove.d c_flat,fp0
        fmove.d fp0,rec_l
        fmove.d fp0,rec_t
        fneg.x  fp0,fp0
        fmove.d fp0,rec_r
        fmove.d fp0,rec_b
        move.w  #1,recording
        bsr     rec_draw
        fmove.d rec_r,fp0                       ; how large: in hundredths of a millimetre of paper
        fsub.d  rec_l,fp0
        fblt    .none
        fmul.d  rec_unit,fp0
        fcmp.d  c_flat,fp0
        fbgt    .none
        fmove.l fp0,d2                          ; D2 × D3
        add.l   #2*REC_FREE+1,d2
        fmove.d rec_b,fp0
        fsub.d  rec_t,fp0
        fmul.d  rec_unit,fp0
        fcmp.d  c_flat,fp0
        fbgt    .none
        fmove.l fp0,d3
        add.l   #2*REC_FREE+1,d3
        move.l  d2,d4
        cmp.l   d3,d4
        bhs.s   .wider
        move.l  d3,d4
.wider: add.l   #REC_SIDE-1,d4                  ; D4 its unit: so many of those
        divu.l  #REC_SIDE,d4
        cmp.l   #$FFFF,d4
        bhi     .none
        fmove.d rec_unit,fp0
        fdiv.l  d4,fp0
        fmove.d fp0,rec_k
        fmove.l #REC_FREE,fp0
        fdiv.l  d4,fp0
        fmove.d fp0,rec_m
        divu.l  d4,d2
        addq.l  #1,d2
        divu.l  d4,d3
        addq.l  #1,d3
        move.l  #REC_MAX,d1
        move.l  d2,d5
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d5,d2
        move.l  d0,rec_pic
        beq     .none
        move.l  d0,a1
        add.l   #REC_MAX-64,d0
        move.l  d0,rec_end
        move.l  #"N68V",(a1)+
        move.w  #1,(a1)+
        move.w  #LAYERS,(a1)+
        move.w  d2,(a1)+
        move.w  d3,(a1)+
        move.w  d2,rec_w
        move.w  d3,rec_h
        move.w  d4,(a1)+
        clr.w   (a1)+
        clr.l   (a1)+
        move.l  rec_stamp,(a1)+
        clr.l   (a1)+
        clr.l   (a1)+
        lea     rec_inks,a0
        moveq   #LAYERS-1,d0
.ink:   move.l  (a0)+,(a1)+
        dbf     d0,.ink
        move.l  a1,rec_at
        clr.l   rec_open
        clr.w   rec_edged
        clr.w   rec_full
        move.w  #2,recording
        bsr     rec_draw
        clr.w   recording
        tst.w   rec_full
        bne.s   .freed
        move.l  rec_at,a1
        clr.w   (a1)+                           ; (V_END)
        move.l  rec_pic,a0
        move.l  a1,d0
        sub.l   a0,d0
        move.l  d0,VH_BYTES(a0)
        bra.s   .done
.freed: move.l  rec_pic,a0
        rom     ROM_MEMFREE
.none:  moveq   #0,d0
.done:  clr.w   recording
        bsr     back_view2
        tst.l   d0
        movem.l (sp)+,d1-d7/a1-a6
        rts

; All of it drawn, as it is on paper
rec_draw:
        tst.l   rec_chosen
        bne.s   .items
        bsr     draw_hatches
.items: move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  tst.l   rec_chosen
        beq.s   .all
        tst.w   IT_CHOSEN(a0)
        beq.s   .not
.all:   bsr     shown
        beq.s   .not
        bsr     draw_item
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        rts

; seg's, while recording: the line ln, st_half to each side of it
rec_seg:
        cmp.w   #3,recording                    ; (for a DXF: draft_dxfout.i)
        blo.s   .picture
        jmp     dw_seg
.picture:
        movem.l d0-d5/a0-a1,-(sp)
        cmp.w   #1,recording
        beq     rec_reach
        fmove.d st_half,fp0
        fadd.x  fp0,fp0
        fmul.d  rec_k,fp0
        fmove.l fp0,d1                          ; D1 how wide
        tst.l   d1
        bne.s   .wide
        moveq   #1,d1
.wide:  bsr     rec_ink                         ; D0 what and its colour, a word each
        or.l    #V_LINE<<16,d0
        bra.s   rec_line
; fill_edge's: the line ln an edge
rec_edge:
        movem.l d0-d5/a0-a1,-(sp)
        cmp.w   #1,recording
        beq     rec_reach
        move.w  #1,rec_edged
        move.l  #V_EDGE<<16,d0
        moveq   #0,d1
rec_line:
        lea     ln,a0
        bsr     rec_point
        move.l  d2,d3                           ; from D3 to D4
        bsr     rec_point
        move.l  d2,d4
        cmp.l   d3,d4
        beq.s   .done
        move.l  rec_at,a1
        cmp.l   rec_end,a1
        bhs.s   .full
        move.l  rec_open,d5                     ; on from the last one, if it is one like it
        beq.s   .new
        move.l  d5,a0
        cmp.l   VR_KIND(a0),d0
        bne.s   .new
        cmp.w   VR_WIDE(a0),d1
        bne.s   .new
        cmp.l   -4(a1),d3
        bne.s   .new
        cmp.w   #REC_POINTS,VR_N(a0)
        bhs.s   .new
        addq.w  #1,VR_N(a0)
        move.l  d4,(a1)+
        bra.s   .put
.new:   move.l  a1,rec_open
        move.l  d0,(a1)+
        move.w  d1,(a1)+
        move.w  #2,(a1)+
        move.l  d3,(a1)+
        move.l  d4,(a1)+
.put:   move.l  a1,rec_at
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts
.full:  move.w  #1,rec_full
        bra.s   .done
; … or only how far it goes
rec_reach:
        lea     ln,a0
        moveq   #2-1,d0
.end:   fmove.d (a0)+,fp0
        fmove.d (a0)+,fp1
        fmove.x fp0,fp2
        fsub.d  st_half,fp2
        fcmp.d  rec_l,fp2
        fbge    .left
        fmove.d fp2,rec_l
.left:  fadd.d  st_half,fp0
        fcmp.d  rec_r,fp0
        fble    .right
        fmove.d fp0,rec_r
.right: fmove.x fp1,fp2
        fsub.d  st_half,fp2
        fcmp.d  rec_t,fp2
        fbge    .top
        fmove.d fp2,rec_t
.top:   fadd.d  st_half,fp1
        fcmp.d  rec_b,fp1
        fble    .bot
        fmove.d fp1,rec_b
.bot:   dbf     d0,.end
        movem.l (sp)+,d0-d5/a0-a1
        rts

; The point at A0 (+) → D2 its two words in the picture
rec_point:
        fmove.d (a0)+,fp0
        fsub.d  rec_l,fp0
        fmul.d  rec_k,fp0
        fadd.d  rec_m,fp0
        fmove.l fp0,d2
        swap    d2
        fmove.d (a0)+,fp0
        fsub.d  rec_t,fp0
        fmul.d  rec_k,fp0
        fadd.d  rec_m,fp0
        fmove.l fp0,d5
        move.w  d5,d2
        rts

; st_ramp's colour → D0 its number: the layer's
rec_ink:
        move.l  st_ramp,d0
        sub.l   #layer_ramps,d0
        divu.w  #17,d0
        and.l   #LAYERS-1,d0
        rts

; fill's: what the edges since the last one go round is filled
rec_fill:
        movem.l d0/a1,-(sp)
        cmp.w   #2,recording
        bne.s   .done
        tst.w   rec_edged
        beq.s   .done
        clr.w   rec_edged
        clr.l   rec_open
        move.l  rec_at,a1
        cmp.l   rec_end,a1
        bhs.s   .full
        bsr.s   rec_ink
        or.l    #V_FILL<<16,d0
        move.l  d0,(a1)+
        clr.l   (a1)+
        move.l  a1,rec_at
.done:  movem.l (sp)+,d0/a1
        rts
.full:  move.w  #1,rec_full
        bra.s   .done

; wipe's: from D1, D2 on, D3 × D4, nothing there again
rec_wipe:
        movem.l d0-d5/a0-a1,-(sp)
        cmp.w   #2,recording
        bne.s   .done
        move.l  rec_at,a1
        cmp.l   rec_end,a1
        bhs.s   .done
        clr.l   rec_open
        move.l  #V_CLEAR<<16,(a1)+
        move.l  #2,(a1)+
        move.l  d1,d0
        move.l  d2,d5
        bsr.s   .corner
        add.l   d3,d0
        add.l   d4,d5
        bsr.s   .corner
        move.l  a1,rec_at
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts
; The place D0, D5 → (A1)+, on the picture
.corner:
        fmove.l d0,fp0
        fsub.d  rec_l,fp0
        move.w  rec_w,d1
        bsr.s   .side
        fmove.l d5,fp0
        fsub.d  rec_t,fp0
        move.w  rec_h,d1
.side:  fmul.d  rec_k,fp0
        fadd.d  rec_m,fp0
        fmove.l fp0,d2
        tst.l   d2
        bpl.s   .low
        moveq   #0,d2
.low:   and.l   #$FFFF,d1
        cmp.l   d1,d2
        bls.s   .high
        move.l  d1,d2
.high:  move.w  d2,(a1)+
        rts

; ── Copied ───────────────────────────────────────────────────────────────────

; Cmd+X: copied, and taken away
cut:    bsr     how_many
        beq     beep_none
        bsr     copy_out
        bne     beep_none
        jmp     delete

; Cmd+C: what is chosen, or if nothing is all that is shown, on the scrap: a drawing to paste here, with its
; picture for Folio, Show and Write (scrap.n68d), and pixels for Paint (scrap.n68i)
copy:   bsr.s   copy_out
        bne     beep_none
        move.l  #txt_copied,msg
        jmp     redraw
beep_none:
        jsr     beep
        jmp     redraw

; → Z set if it was
copy_out:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  #txt_notcopied,msg
        bsr     how_many
        move.l  d0,d5                           ; D5 what is chosen (0: what is shown)
        move.l  count,d1
        beq     .not
        lsl.l   #5,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .not
        move.l  d0,a4                           ; A4 the items, D6 how many
        moveq   #0,d6
        move.l  a4,a1
        move.l  items,a0
        move.l  count,d3
.item:  tst.l   d5
        beq.s   .all
        tst.w   IT_CHOSEN(a0)
        beq.s   .next
.all:   bsr     shown
        beq.s   .next
        move.l  a0,a2
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a2)+,(a1)+
        dbf     d0,.copy
        clr.w   IT_CHOSEN-IT_SIZE(a1)
        addq.l  #1,d6
.next:  lea     IT_SIZE(a0),a0
        subq.l  #1,d3
        bne.s   .item
        rom     ROM_WAITVBL                     ; (the frames since the start: never the same twice)
        addq.l  #1,d0
        move.l  d0,doc_stamp
        move.l  items,-(sp)                     ; they alone are the drawing meanwhile
        move.l  count,-(sp)
        move.w  base_kind,-(sp)
        move.l  base_x,-(sp)
        move.l  base_y,-(sp)
        move.l  a4,items
        move.l  d6,count
        clr.w   base_kind
        clr.l   base_x
        clr.l   base_y
        moveq   #1,d7
        tst.l   d6
        beq.s   .back
        lea     txt_scrapdoc,a0
        jsr     write_doc
        bne.s   .back
        moveq   #0,d0
        move.l  doc_stamp,d1
        bsr     make_picture
        beq.s   .back
        bsr.s   copy_pixels
        moveq   #0,d7
        rom     ROM_MEMFREE
.back:  move.l  (sp)+,base_y
        move.l  (sp)+,base_x
        move.w  (sp)+,base_kind
        move.l  (sp)+,count
        move.l  (sp)+,items
        clr.l   doc_stamp
        move.l  a4,a0
        rom     ROM_MEMFREE
        tst.l   d7
        bne.s   .not
        clr.l   msg
        clr.l   paste_n
        moveq   #0,d0
        bra.s   .done
.not:   moveq   #1,d0
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The picture A0 in NovaOS's colours, for Paint: what is not there see-through. "DRAF" and its stamp before its
; pixels say that it is a drawing's
copy_pixels:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a4
        moveq   #0,d6                           ; D6 × D7 pixels
        move.w  VH_W(a4),d6
        moveq   #0,d7
        move.w  VH_H(a4),d7
        moveq   #0,d0
        move.w  VH_UNIT(a4),d0
        mulu.l  #COPY_PPM,d0
        mulu.l  d0,d6
        divu.l  #UNIT,d6
        mulu.l  d0,d7
        divu.l  #UNIT,d7
        move.l  d6,d0                           ; its longer side, if it is too long
        cmp.l   d7,d0
        bhs.s   .longer
        move.l  d7,d0
.longer:
        cmp.l   #COPY_SIDE,d0
        bls.s   .fits
        mulu.l  #COPY_SIDE,d6
        divu.l  d0,d6
        mulu.l  #COPY_SIDE,d7
        divu.l  d0,d7
.fits:  tst.l   d6
        bne.s   .wide
        moveq   #1,d6
.wide:  tst.l   d7
        bne.s   .high
        moveq   #1,d7
.high:  move.l  d6,d5                           ; D5 so many
        mulu.l  d7,d5
        move.l  d5,d1
        add.l   #COPY_HEAD,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .none
        move.l  d0,a3
        lea     COPY_HEAD(a3),a1
        move.l  d6,d0
        move.l  d7,d1
        move.l  a4,a0
        bsr     vec_draw
        beq     .free
        bsr     vec_screen
        move.l  d5,d1
        bsr     vec_map
        move.l  a3,a1
        move.l  #"N68I",(a1)+
        move.w  #1,(a1)+
        move.w  #IMGF_INDEXED,(a1)+
        move.w  d6,(a1)+
        move.w  d7,(a1)+
        move.w  #1,(a1)+
        clr.l   (a1)+
        clr.w   (a1)+
        move.l  #COPY_HEAD,(a1)+
        move.l  d5,(a1)+
        move.l  d5,(a1)+
        move.l  #"DRAF",(a1)+
        move.l  VH_STAMP(a4),(a1)+
        lea     txt_scrappic,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .free
        move.l  d0,d3
        move.l  d3,d1
        move.l  a3,a0
        move.l  d5,d2
        add.l   #COPY_HEAD,d2
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
        clr.l   HOST+HOST_ARG0                  ; (the text copied before it is not what Cmd+V means now)
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
.free:  move.l  a3,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0-d7/a0-a6
        rts
COPY_HEAD       equ     40

; Cmd+V: what was copied, here or in another drawing, put on this one and chosen: a step of the grid along and
; down for each time, or in the middle of what is seen if it would not be seen there
paste:  movem.l d0-d7/a0-a6,-(sp)
        lea     txt_scrapdoc,a0
        jsr     read_doc
        bne     .nothing
        move.l  a1,a3                           ; A3 it, D3 its items
        move.l  d1,d3
        beq     .empty
        move.l  count,d0
        add.l   d3,d0
        cmp.l   #ITEMS_MAX,d0
        bhi     .full
        move.l  texts_n,d2                      ; D2 where its letters go
        move.l  d2,d0
        add.l   d6,d0
        cmp.l   #TEXTS_MAX-ED_MAX-8,d0
        bhi     .full
        tst.l   d7
        beq.s   .fonts
        jsr     take_fonts
.fonts: move.l  d0,texts_n
        move.l  texts,a0
        add.l   d2,a0
        bra.s   .lnext
.letter:
        move.b  (a5)+,(a0)+
.lnext: subq.l  #1,d6
        bpl.s   .letter
        move.l  a3,a0                           ; how far it goes
        add.l   #DOC_HEAD,a0
        move.l  d3,d0
.choose:
        move.w  #1,IT_CHOSEN(a0)
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .placed
        add.l   d2,IT_X3(a0)
.placed:
        lea     IT_SIZE(a0),a0
        subq.l  #1,d0
        bne.s   .choose
        move.l  items,a5
        move.l  count,d6
        add.l   #DOC_HEAD,a3
        move.l  a3,items
        move.l  d3,count
        moveq   #2,d0
        bsr     extents
        move.l  a5,items
        move.l  d6,count
        addq.l  #1,paste_n
        move.l  grid,d4                         ; D4, D5 how far
        muls.l  paste_n,d4
        move.l  d4,d5
        neg.l   d5
        move.l  ex_l,d0
        add.l   d4,d0
        cmp.l   gr_r,d0
        bge.s   .middle
        move.l  ex_r,d0
        add.l   d4,d0
        cmp.l   gr_l,d0
        ble.s   .middle
        move.l  ex_b,d0
        add.l   d5,d0
        cmp.l   gr_t,d0
        bge.s   .middle
        move.l  ex_t,d0
        add.l   d5,d0
        cmp.l   gr_b,d0
        bgt.s   .there
.middle:
        move.l  gr_l,d0
        add.l   gr_r,d0
        sub.l   ex_l,d0
        sub.l   ex_r,d0
        asr.l   #1,d0
        bsr     sum_grid
        move.l  d0,d4
        move.l  gr_b,d0
        add.l   gr_t,d0
        sub.l   ex_b,d0
        sub.l   ex_t,d0
        asr.l   #1,d0
        bsr     sum_grid
        move.l  d0,d5
.there: jsr     choose_none
        jsr     more_groups
        move.l  a3,a0
.item:  jsr     move_item
        jsr     one_more
        lea     IT_SIZE(a0),a0
        subq.l  #1,d3
        bne.s   .item
        clr.w   tool
        clr.w   n
        clr.l   msg
        sub.l   #DOC_HEAD,a3
        bsr.s   .free
        jsr     changed
        jsr     ticks
        bra.s   .done
.free:  move.l  a3,a0
        rom     ROM_MEMFREE
        rts
.full:  bsr.s   .free
        move.l  #txt_full,msg
        bra.s   .beep
.empty: bsr.s   .free
.nothing:
        move.l  #txt_nopaste,msg
.beep:  jsr     beep
.done:  movem.l (sp)+,d0-d7/a0-a6
        jmp     redraw

        data
        even
rec_ppm:        dc.d    20.0                    ; a pixel is so many hundredths of a millimetre (rec_unit)
rec_unit:       dc.d    5.0
rec_inks:       dc.l    $000000,$CC0000,$0033BF,$009940,$CC6600,$993399,$009980,$666666 ; the layers' colours
txt_scrapdoc:   dc.b    "/system/scrap.n68d",0
txt_scrappic:   dc.b    "/system/scrap.n68i",0
txt_copied:     dc.b    "Copied: paste it here, or in Folio, Show, Write or Paint",0
txt_notcopied:  dc.b    "There is nothing to copy",0
txt_nopaste:    dc.b    "There is nothing to paste: copy something in a drawing first",0
        even

        bss
        even
rec_l:          ds.l    2                       ; how far it goes, in pixels
rec_r:          ds.l    2
rec_t:          ds.l    2
rec_b:          ds.l    2
rec_k:          ds.l    2                       ; a pixel in the picture's units, and what is free
rec_m:          ds.l    2
rec_chosen:     ds.l    1
rec_stamp:      ds.l    1
rec_pic:        ds.l    1
rec_at:         ds.l    1
rec_end:        ds.l    1
rec_open:       ds.l    1                       ; the line that goes on, 0 none
doc_stamp:      ds.l    1
paste_n:        ds.l    1                       ; pasted so many times since it was copied
rec_w:          ds.w    1
rec_h:          ds.w    1
recording:      ds.w    1
rec_edged:      ds.w    1
rec_full:       ds.w    1
        text
