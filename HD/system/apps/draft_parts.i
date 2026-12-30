; draft_parts.i — Draft: the box of parts. A part is a drawing of its own (.n68d) in a folder of
; /system/parts, a kind; those of one kind are shown at the right while the tool Parts is taken, a picture
; of each. One is taken out by a press or dragged to its place, turned and mirrored on the way there; what
; is chosen in the drawing can be kept as a part, in the kind Own.
;
;   open_box       the kinds and the parts of one read, their pictures drawn
;   draw_box       the box in the window
;   box_press      a press in it
;   hold_part      D0 = one of them: in the hand
;   place_part     … put at cur_x, cur_y
;   keep_part      what is chosen kept as a part, held at cur_x, cur_y
;
; In a part's file the place it is held by is at 24 and 28 of the head (0, 0: its lower left corner), and
; 10.w = 1 says that it is a sign, as large on the paper whatever the scale is; else it is as large as it is.

BOX_W           equ     160                     ; the box: at the window's right, a choice of kind, and …
BOX_Y           equ     (BAND_H+28)             ; … from here down …
ROW_H           equ     36                      ; … so high a part, with …
PIC_W           equ     44                      ; … its picture
PIC_H           equ     30
KINDS_MAX       equ     16
KIND_NAME       equ     24
PARTS_MAX       equ     100
PART_NAME       equ     36

; ── The box opened ───────────────────────────────────────────────────────────

; Its kinds (folders) read, and the parts of the one it was at last → Z set if there is a box
open_box:
        movem.l d0-d2/a0-a2,-(sp)
        clr.l   part_n
        clr.l   kinds_n
        moveq   #0,d2
.entry: lea     txt_parts,a0
        move.l  d2,d0
        bsr     dir_entry
        ble.s   .all
        addq.l  #1,d2
        tst.l   dir_ent                         ; (folders only: they come first)
        bpl.s   .all
        cmp.l   #KIND_NAME-1,d0
        bhi.s   .entry
        move.l  kinds_n,d0
        cmp.l   #KINDS_MAX,d0
        bhs.s   .all
        addq.l  #1,kinds_n
        bsr     kind_name
        move.l  a0,a1
        lea     dir_ent+8,a0
        bsr     append
        cmp.b   #'/',-1(a1)                     ; (a folder's name ends with one)
        bne.s   .entry
        clr.b   -(a1)
        bra.s   .entry
.all:   tst.l   kinds_n
        beq.s   .none
        moveq   #0,d0                           ; the one last seen, by its name (else the first)
.look:  bsr     kind_name
        lea     kind_is,a1
        bsr     same_name
        beq.s   .found
        addq.l  #1,d0
        cmp.l   kinds_n,d0
        blo.s   .look
        moveq   #0,d0
        clr.l   box_top
.found: bsr     read_kind
        movem.l (sp)+,d0-d2/a0-a2
        cmp.w   d0,d0
        rts
.none:  move.l  #txt_nobox,msg
        bsr     beep
        movem.l (sp)+,d0-d2/a0-a2
        move.w  #0,ccr
        rts

; Entry D0 of the folder A0 → dir_ent, D0 its name's length, or 0 (or less) and the flags: no more
dir_entry:
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #dir_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        rts

; Kind D0's name → A0
kind_name:
        move.l  d0,-(sp)
        mulu.w  #KIND_NAME,d0
        lea     kinds_of,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Are A0 and A1 the same? → Z set
same_name:
        movem.l d0/a0-a1,-(sp)
.each:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .done
        tst.b   d0
        bne.s   .each
.done:  movem.l (sp)+,d0/a0-a1                  ; (the flags kept)
        rts

; Kind D0 is the one shown: its menu, its parts, how large they are, and their pictures one under another
read_kind:
        movem.l d0-d7/a0-a6,-(sp)
        move.w  d0,kind
        bsr     kind_name
        lea     kind_is,a1
        bsr     append
        lea     pop_kinds,a2                    ; the menu
        moveq   #0,d0
.kind:  move.w  #M_KIND,d1
        add.w   d0,d1
        cmp.w   kind,d0
        bne.s   .other
        or.w    #MENU_CHECKED,d1
.other: move.w  d1,(a2)+
        bsr     kind_name
        move.l  a0,(a2)+
        addq.l  #1,d0
        cmp.l   kinds_n,d0
        blo.s   .kind
        move.w  #-1,(a2)
        clr.l   part_n
        clr.l   parts_n
        tst.l   box_pic
        bne.s   .room
        move.l  #PARTS_MAX*PIC_W*PIC_H,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,box_pic
        beq     .done
.room:  move.l  box_pic,a0                      ; paper
        move.l  #(PARTS_MAX*PIC_W*PIC_H)/4-1,d0
.white: move.l  #$FFFFFFFF,(a0)+
        subq.l  #1,d0
        bpl.s   .white
        moveq   #0,d7
.entry: lea     line,a1                         ; the folder
        lea     txt_parts,a0
        bsr     append
        move.b  #'/',(a1)+
        lea     kind_is,a0
        bsr     append
        lea     line,a0
        move.l  d7,d0
        bsr     dir_entry
        ble.s   .done
        addq.l  #1,d7
        tst.l   dir_ent
        bmi.s   .entry
        subq.l  #5,d0                           ; its name without .n68d
        ble.s   .entry
        cmp.l   #PART_NAME-1,d0
        bhi.s   .entry
        lea     dir_ent+8,a0
        add.l   d0,a0
        lea     kinds,a1                        ; (".n68d")
        bsr     same_name
        bne.s   .entry
        clr.b   (a0)
        move.l  parts_n,d0
        cmp.l   #PARTS_MAX,d0
        bhs.s   .done
        bsr     part_name
        move.l  a0,a1
        lea     dir_ent+8,a0
        bsr     append
        addq.l  #1,parts_n
        bra     .entry
.done:  bsr.s   sort_parts
        moveq   #0,d0
.part:  cmp.l   parts_n,d0
        bhs.s   .shown
        bsr     picture
        beq.s   .good
        subq.l  #1,parts_n                      ; (damaged, or nothing in it: not there)
        move.l  d0,d1
        bsr     part_name
        lea     PART_NAME(a0),a1
        bra.s   .cnext
.close: moveq   #(PART_NAME/4)-1,d2
.byte:  move.l  (a1)+,(a0)+
        dbf     d2,.byte
        addq.l  #1,d1
.cnext: cmp.l   parts_n,d1
        blo.s   .close
        bra.s   .part
.good:  addq.l  #1,d0
        bra.s   .part
.shown: movem.l (sp)+,d0-d7/a0-a6
        rts

; Their names in order, the numbers in them as numbers: M6, M8, M10
sort_parts:
        movem.l d0-d2/a0-a2,-(sp)
        moveq   #1,d2
.next:  cmp.l   parts_n,d2                      ; each moved up past those that come after it
        bhs.s   .done
        move.l  d2,d1
.up:    move.l  d1,d0
        subq.l  #1,d0
        bsr     part_name
        lea     PART_NAME(a0),a1
        bsr.s   .after
        ble.s   .there
        moveq   #(PART_NAME/4)-1,d0
.swap:  move.l  (a0),a2
        move.l  (a1),(a0)+
        move.l  a2,(a1)+
        dbf     d0,.swap
        subq.l  #1,d1
        bne.s   .up
.there: addq.l  #1,d2
        bra.s   .next
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts
; Does A0 come after A1? → the flags: greater if so
.after: movem.l d0-d1/a0-a1,-(sp)
.each:  move.b  (a0),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .letter
        move.b  (a1),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .letter
        bsr.s   .number
        move.l  d0,d1
        exg     a0,a1
        bsr.s   .number
        exg     a0,a1
        cmp.l   d0,d1
        beq.s   .each
        bra.s   .said
.letter:
        moveq   #0,d0
        moveq   #0,d1
        move.b  (a0)+,d0
        beq.s   .end
        move.b  (a1)+,d1
        cmp.w   d1,d0
        beq.s   .each
        bra.s   .said
.end:   tst.b   (a1)                            ; (the shorter one first)
        beq.s   .said
        moveq   #-1,d0
        tst.l   d0
.said:  movem.l (sp)+,d0-d1/a0-a1               ; (the flags kept)
        rts
; The number at A0 → D0, A0 after it
.number:
        move.l  d1,-(sp)
        moveq   #0,d0
        moveq   #0,d1
.digit: move.b  (a0),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .read
        mulu.l  #10,d0
        add.l   d1,d0
        addq.l  #1,a0
        bra.s   .digit
.read:  move.l  (sp)+,d1
        rts

; Part D0's name → A0; its file's path → A0
part_name:
        move.l  d0,-(sp)
        mulu.w  #PART_NAME,d0
        lea     parts_of,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts
part_path:
        move.l  a1,-(sp)
        lea     file_path,a1
        lea     txt_parts,a0
        bsr     append
        move.b  #'/',(a1)+
        lea     kind_is,a0
        bsr     append
        move.b  #'/',(a1)+
        bsr.s   part_name
        bsr     append
        lea     kinds,a0
        bsr     append
        lea     file_path,a0
        move.l  (sp)+,a1
        rts

; ── A part's file as if it were the drawing ──────────────────────────────────

; Part D0's file read → as read_doc gives it, its fonts numbered as here, all in it chosen
read_part:
        movem.l d0/a0,-(sp)
        bsr.s   part_path
        jsr     read_doc
        bne.s   .done
        tst.l   d1
        beq.s   .empty
        tst.l   d7
        beq.s   .plain
        jsr     take_fonts
.plain: lea     DOC_HEAD(a1),a0
        move.l  d1,d0
.item:  move.w  #1,IT_CHOSEN(a0)
        move.b  cur_layer+1,IT_LAYER(a0)
        lea     IT_SIZE(a0),a0
        subq.l  #1,d0
        bne.s   .item
        cmp.w   d0,d0
.done:  movem.l (sp)+,d0/a0                     ; (the flags kept)
        rts
.empty: move.l  a1,a0
        move.l  d1,-(sp)
        rom     ROM_MEMFREE
        move.l  (sp)+,d1
        move.w  #0,ccr
        bra.s   .done

; items, count, texts and den are those of the file A1 (D1 items, A5 its letters) …
on_file:
        move.l  items,sw_items
        move.l  count,sw_count
        move.l  texts,sw_texts
        move.w  den,sw_den
        move.l  a1,items
        add.l   #DOC_HEAD,items
        move.l  d1,count
        move.l  a5,texts
        move.w  8(a1),den
        rts
; … or the part's in the hand …
on_hand:
        move.l  items,sw_items
        move.l  count,sw_count
        move.l  texts,sw_texts
        move.w  den,sw_den
        move.l  part,items
        move.l  part_n,count
        rts
; … and the drawing's again
off_it: move.l  sw_items,items
        move.l  sw_count,count
        move.l  sw_texts,texts
        move.w  sw_den,den
        rts

; Part D0's picture in box_pic, and its size in part_w, part_h → Z set if there is one
picture:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  d0,d5
        bsr     read_part
        bne     .none
        bsr     on_file
        move.l  a1,a4                           ; A4 the file
        moveq   #S_CENTRE,d1                    ; (how large: its centre lines are not of it)
        bsr     .but
        moveq   #2,d0
        bsr     extents
        bne.s   .size
        moveq   #-1,d1                          ; (nothing else in it)
        bsr     .but
        moveq   #2,d0
        bsr     extents
.size:  lea     part_w,a2
        move.l  ex_r,d0
        sub.l   ex_l,d0
        bsr     .tenths
        move.l  d0,(a2,d5.l*4)
        lea     part_h,a2
        move.l  ex_t,d0
        sub.l   ex_b,d0
        bsr     .tenths
        move.l  d0,(a2,d5.l*4)
        moveq   #-1,d1                          ; all of it in the picture, in its middle
        bsr     .but
        moveq   #1,d0
        bsr     extents
        bsr     keep_view2
        move.l  ex_r,d2
        sub.l   ex_l,d2
        bne.s   .wide
        moveq   #1,d2
.wide:  move.l  ex_t,d3
        sub.l   ex_b,d3
        bne.s   .high
        moveq   #1,d3
.high:  fmove.d c_picw,fp0
        fdiv.l  d2,fp0
        fmove.d c_pich,fp1
        fdiv.l  d3,fp1
        fcmp.x  fp1,fp0
        fble    .least
        fmove.x fp1,fp0
.least: fmove.d fp0,v_scale
        fmove.l ex_l,fp1
        fadd.l  ex_r,fp1
        fmul.d  half,fp1
        fmul.x  fp0,fp1
        fneg.x  fp1,fp1
        fadd.l  #PIC_W/2,fp1
        fmove.d fp1,v_ox
        fmove.l ex_b,fp1
        fadd.l  ex_t,fp1
        fmul.d  half,fp1
        fmul.x  fp0,fp1
        fadd.l  #PIC_H/2,fp1
        fmove.d fp1,v_oy
        moveq   #0,d0
        move.w  den,d0
        mulu.l  #UNIT,d0
        fmul.l  d0,fp0
        fmove.d fp0,v_ppm
        clr.l   clip_l
        clr.l   clip_t
        move.l  #PIC_W,clip_r
        move.l  #PIC_H,clip_b
        move.l  d5,d0
        mulu.w  #PIC_W*PIC_H,d0
        move.l  box_pic,a0
        add.l   d0,a0
        moveq   #PIC_W,d1
        moveq   #PIC_H,d2
        bsr     target
        bsr     draw_hatches
        move.l  items,a0
        move.l  count,d6
.item:  clr.b   IT_LAYER(a0)                    ; (black, and so small that no line is a thick one)
        tst.b   IT_STYLE(a0)
        bne.s   .thin
        move.b  #S_THIN,IT_STYLE(a0)
.thin:  bsr     draw_item
        lea     IT_SIZE(a0),a0
        subq.l  #1,d6
        bne.s   .item
        bsr     back_view2
        bsr     off_it
        move.l  a4,a0
        rom     ROM_MEMFREE
        moveq   #0,d0
.none:  movem.l (sp)+,d0-d7/a0-a6
        rts
; All its items chosen but those drawn with the line D1
.but:   move.l  items,a0
        move.l  count,d0
.each:  move.b  IT_STYLE(a0),d2
        ext.w   d2
        cmp.w   d1,d2
        sne     d2
        ext.w   d2
        move.w  d2,IT_CHOSEN(a0)
        lea     IT_SIZE(a0),a0
        subq.l  #1,d0
        bne.s   .each
        rts
; D0 to whole tenths of a millimetre
.tenths:
        addq.l  #5,d0
        divu.l  #10,d0
        mulu.l  #10,d0
        rts

; ── The box shown ────────────────────────────────────────────────────────────

; Is it? How far to the right the drawing's view goes then → view_r
box_wide:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.l  win_w,d1
        cmp.w   #T_PART,tool
        bne.s   .not
        cmp.l   #VIEW_X+BOX_W+60,d1             ; (a window too narrow for it)
        blt.s   .not
        moveq   #1,d0
        sub.l   #BOX_W,d1
.not:   move.l  d1,view_r
        cmp.w   box_shown,d0
        beq.s   .same
        move.w  d0,box_shown
        move.w  #1,stale
        tst.w   seen_whole                      ; (seen whole: still so, beside it)
        beq.s   .same
        move.w  #1,unfit
.same:  movem.l (sp)+,d0-d1
        rts

; How high its rows are seen → D0; how much further down they go → D1 (0 at least)
box_room:
        move.l  clip_b,d0
        sub.l   #BOX_Y,d0
        move.l  parts_n,d1
        mulu.w  #ROW_H,d1
        sub.l   d0,d1
        bpl.s   .more
        moveq   #0,d1
.more:  rts

draw_box:
        tst.w   box_shown
        beq     .not
        movem.l d0-d7/a0-a4,-(sp)
        move.l  view_r,d1
        moveq   #BAND_H,d2
        move.l  #BOX_W,d3
        move.l  clip_b,d4
        sub.l   d2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #1,d3
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     kind_is,a0
        move.l  view_r,d1
        addq.l  #6,d1
        moveq   #BAND_H+4,d2
        move.l  #BOX_W-11,d3
        moveq   #POP_H,d4
        rom     ROM_GUIPOPUP
        bsr.s   box_room                        ; (no further down than there is something)
        cmp.l   box_top,d1
        bhs.s   .within
        move.l  d1,box_top
.within:
        move.l  view_r,d1
        addq.l  #1,d1
        move.l  #BOX_Y,d2
        move.l  win_w,d3
        subq.l  #8,d3
        move.l  clip_b,d4
        rom     ROM_GFXCLIP
        moveq   #0,d7
        tst.l   parts_n
        bne.s   .row
        lea     txt_empty,a0
        move.l  view_r,d1
        add.l   #10,d1
        move.l  #BOX_Y+8,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     .drawn
.row:   move.l  d7,d6                           ; D6 its top
        mulu.w  #ROW_H,d6
        add.l   #BOX_Y,d6
        sub.l   box_top,d6
        cmp.l   #BOX_Y-ROW_H,d6
        ble     .next
        cmp.l   clip_b,d6
        bge     .drawn
        moveq   #C_TEXT,d3                      ; A3, A4 its colours
        moveq   #C_TEXTDIM,d4
        tst.l   part_n
        beq.s   .plain
        cmp.l   part_i,d7
        bne.s   .plain
        move.l  view_r,d1                       ; (the one in the hand)
        addq.l  #1,d1
        move.l  d6,d2
        move.l  #BOX_W-9,d3
        moveq   #ROW_H,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        move.l  #C_PAPER,d3
        move.l  d3,d4
.plain: move.l  d3,a3
        move.l  d4,a4
        move.l  d7,d0                           ; its picture, the rows of it that are seen
        mulu.w  #PIC_W*PIC_H,d0
        move.l  box_pic,a0
        add.l   d0,a0
        moveq   #0,d5
.line:  move.l  d6,d2
        addq.l  #3,d2
        add.l   d5,d2
        cmp.l   #BOX_Y,d2
        blt.s   .unseen
        cmp.l   clip_b,d2
        bge.s   .pictured
        mulu.l  cv_bpl,d2
        add.l   cv_base,d2
        add.l   view_r,d2
        addq.l  #5,d2
        move.l  d2,a1
        moveq   #(PIC_W/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        bra.s   .lined
.unseen:
        lea     PIC_W(a0),a0
.lined: addq.l  #1,d5
        cmp.l   #PIC_H,d5
        blo.s   .line
.pictured:
        move.l  d7,d0                           ; its name, and how large it is under it
        bsr     part_name
        move.l  view_r,d1
        add.l   #PIC_W+11,d1
        move.l  d6,d2
        addq.l  #7,d2
        move.l  a3,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     line,a1
        move.l  d7,d0
        bsr     put_size
        clr.b   (a1)
        lea     line,a0
        move.l  view_r,d1
        add.l   #PIC_W+11,d1
        move.l  d6,d2
        add.l   #20,d2
        move.l  a4,d3
        rom     ROM_GFXTEXT
.next:  addq.l  #1,d7
        cmp.l   parts_n,d7
        blo     .row
.drawn: jsr     rom_noclip
        bsr     box_bar                         ; how far down it is
        beq.s   .done
        move.l  d0,d6
        move.l  d1,d7
        move.l  win_w,d1
        subq.l  #7,d1
        move.l  #BOX_Y,d2
        moveq   #6,d3
        move.l  clip_b,d4
        sub.l   d2,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        move.l  d6,d2
        move.l  d7,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0-a4
.not:   rts

; Part D0's size at A1: 900 × 2000
put_size:
        movem.l d0/d2/a0,-(sp)
        move.l  d0,d2
        lea     part_w,a0
        move.l  (a0,d2.l*4),d0
        jsr     put_mm
        lea     txt_by,a0
        bsr     append
        lea     part_h,a0
        move.l  (a0,d2.l*4),d0
        jsr     put_mm
        movem.l (sp)+,d0/d2/a0
        rts

; The bar that tells how far down the rows are: D0 its top, D1 its height; Z set if all are seen
box_bar:
        movem.l d2-d4,-(sp)
        bsr     box_room
        tst.l   d1
        beq.s   .done
        move.l  d1,d3                           ; D3 what is not seen, D2 what is
        move.l  d0,d2
        move.l  d2,d4                           ; as large a part of the way as is seen of them
        mulu.l  d2,d4
        add.l   d2,d3
        divu.l  d3,d4
        sub.l   d2,d3
        cmp.l   #14,d4
        bge.s   .least
        moveq   #14,d4
.least: move.l  d2,d0
        sub.l   d4,d0
        mulu.l  box_top,d0
        divu.l  d3,d0
        add.l   #BOX_Y,d0
        move.l  d4,d1
.done:  movem.l (sp)+,d2-d4                     ; (the flags kept)
        rts

; ── The box pressed ──────────────────────────────────────────────────────────

; At D1, D2: the kind, the bar, or a part, which is in the hand then
box_press:
        cmp.l   #BOX_Y,d2
        bge.s   .rows
        clr.w   held
        lea     pop_kinds,a0
        move.l  #APP_POPUP,d0
        rts
.rows:  move.l  win_w,d0
        sub.l   #9,d0
        cmp.l   d0,d1
        blt.s   .part
        move.w  #D_SCROLL,doing
        bra.s   box_drag
.part:  move.l  d2,d0
        sub.l   #BOX_Y,d0
        add.l   box_top,d0
        divu.w  #ROW_H,d0
        and.l   #$FFFF,d0
        cmp.l   parts_n,d0
        bhs     .none
        bsr     hold_part
        move.w  #D_PART,doing
.none:  jmp     redraw

; The bar held at at_y: the rows so far down
box_drag:
        bsr     box_room
        tst.l   d1
        beq.s   .done
        move.l  at_y,d2
        sub.l   #BOX_Y+7,d2
        bpl.s   .low
        moveq   #0,d2
.low:   sub.l   #14,d0
        ble.s   .done
        cmp.l   d0,d2
        ble.s   .high
        move.l  d0,d2
.high:  mulu.l  d1,d2
        divu.l  d0,d2
        move.l  d2,box_top
.done:  jmp     redraw

; The wheel over it, D1 down (or up)
box_wheel:
        moveq   #ROW_H,d2
        tst.l   d1
        bpl.s   .down
        neg.l   d2
.down:  bsr     box_room
        add.l   box_top,d2
        bpl.s   .low
        moveq   #0,d2
.low:   cmp.l   d1,d2
        ble.s   .high
        move.l  d1,d2
.high:  move.l  d2,box_top
        jmp     redraw

; An arrow while it is open: up and down the next part, left and right the next kind
box_arrow:
        move.l  part_i,d0
        cmp.l   #KEY_DOWN,d2
        bne.s   .up
        addq.l  #1,d0
        tst.l   part_n                          ; (none in the hand: the first)
        bne.s   .part
        moveq   #0,d0
        bra.s   .part
.up:    cmp.l   #KEY_UP,d2
        bne.s   .kind
        subq.l  #1,d0
        tst.l   part_n
        bne.s   .part
        moveq   #0,d0
.part:  cmp.l   parts_n,d0
        bhs     .none
        bsr     hold_part
        move.l  part_i,d0                       ; seen
        mulu.w  #ROW_H,d0
        cmp.l   box_top,d0
        bge.s   .under
        move.l  d0,box_top
.under: move.l  d0,d2
        bsr     box_room
        add.l   #ROW_H,d2
        sub.l   d0,d2
        cmp.l   box_top,d2
        ble.s   .seen
        move.l  d2,box_top
.seen:  jmp     redraw
.kind:  moveq   #0,d0
        move.w  kind,d0
        cmp.l   #KEY_RIGHT,d2
        bne.s   .left
        addq.l  #1,d0
        bra.s   .take
.left:  cmp.l   #KEY_LEFT,d2
        bne.s   .none
        subq.l  #1,d0
.take:  cmp.l   kinds_n,d0
        blo.s   take_kind
.none:  jmp     nothing

; Kind D0 of the menu
take_kind:
        clr.l   box_top
        bsr     read_kind
        jmp     redraw

; ── A part in the hand ───────────────────────────────────────────────────────

; Part D0 taken: in part (part_n of them), its places from where it is held, its letters among the texts
hold_part:
        movem.l d0-d7/a0-a6,-(sp)
        clr.l   part_n
        move.l  d0,part_i
        bsr     read_part
        bne     .gone
        move.l  a1,a4
        move.w  10(a1),part_sign
        moveq   #1,d5                           ; D5 so many times as large: a sign as large on the paper
        tst.w   part_sign
        beq.s   .real
        move.w  den,d5
.real:  move.l  texts_n,d3                      ; D3 where its letters go
        move.l  d3,d0
        add.l   d6,d0
        cmp.l   #TEXTS_MAX-ED_MAX-8,d0
        bhi     .full
        move.l  d0,texts_n
        move.l  texts,a0
        add.l   d3,a0
        move.l  a5,a2
        bra.s   .lnext
.letter:
        move.b  (a2)+,(a0)+
.lnext: subq.l  #1,d6
        bpl.s   .letter
        movem.l 24(a1),d6-d7                    ; D6, D7 where it is held
        move.l  d6,d0
        or.l    d7,d0
        bne.s   .there
        bsr     on_file
        moveq   #2,d0
        bsr     extents
        bsr     off_it
        move.l  ex_l,d6
        move.l  ex_b,d7
.there: move.l  part,a2
        lea     DOC_HEAD(a4),a0
        move.l  d1,d2
.item:  move.l  a2,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        movem.l d4-d5/a0,-(sp)
        move.l  a2,a0
        move.l  d6,d4
        neg.l   d4
        move.l  d7,d0
        neg.l   d0
        exg     d0,d5                           ; (D5 how far up, D0 how many times as large)
        jsr     move_item
        bsr     .larger
        movem.l (sp)+,d4-d5/a0
        cmp.b   #T_TEXT,IT_TYPE(a2)
        bne.s   .next
        add.l   d3,IT_X3(a2)
.next:  lea     IT_SIZE(a2),a2
        subq.l  #1,d2
        bne.s   .item
        move.l  d1,part_n
        move.l  part_i,d2                       ; larger than the sheet: said
        jsr     sheet_size
        lea     part_w,a0
        move.l  (a0,d2.l*4),d3
        mulu.l  d5,d3
        cmp.l   d0,d3
        bhi.s   .large
        lea     part_h,a0
        move.l  (a0,d2.l*4),d3
        mulu.l  d5,d3
        cmp.l   d1,d3
        bls.s   .free
.large: move.l  #txt_larger,msg
        bra.s   .free
.full:  move.l  #txt_full,msg
        bsr     beep
.free:  move.l  a4,a0
        rom     ROM_MEMFREE
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.gone:  move.l  #txt_nopart,msg
        bsr     beep
        bra.s   .done
; Item A0 D0 times as large, from 0, 0
.larger:
        cmp.l   #1,d0
        beq.s   .same
        movem.l d1-d2/a1,-(sp)
        moveq   #6-1,d2                         ; (its points; a circle's centre and radius; where a text is)
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        bne.s   .text
        moveq   #3-1,d2
.text:  cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .arrow
        moveq   #2-1,d2
.arrow: cmp.b   #T_ARROW,IT_TYPE(a0)
        bne.s   .place
        moveq   #5-1,d2
.place: lea     IT_X1(a0),a1
.each:  move.l  (a1),d1
        muls.l  d0,d1
        move.l  d1,(a1)+
        dbf     d2,.each
        movem.l (sp)+,d1-d2/a1
.same:  rts

; The scale is another: a sign in the hand as large on the paper
part_scaled:
        cmp.w   #T_PART,tool
        bne.s   .done
        tst.l   part_n
        beq.s   .done
        tst.w   part_sign
        beq.s   .done
        move.l  d0,-(sp)
        move.l  part_i,d0
        bsr     hold_part
        move.l  (sp)+,d0
.done:  rts

; It over the drawing where the pointer is
part_over:
        movem.l d4-d6/a0-a2,-(sp)
        tst.w   inside
        beq.s   .done
        move.l  part,a2
        move.l  part_n,d6
        bra.s   .next
.item:  jsr     copy_item                       ; (into moved)
        lea     moved,a0
        move.l  cur_x,d4
        move.l  cur_y,d5
        jsr     move_item
        lea     ramp_ghost,a1
        bsr     draw_as
        lea     IT_SIZE(a2),a2
.next:  subq.l  #1,d6
        bpl.s   .item
.done:  movem.l (sp)+,d4-d6/a0-a2
        rts

; It put at cur_x, cur_y, on the layer drawn on; several things together: a group
place_part:
        movem.l d0/d4-d6/a0-a2,-(sp)
        clr.b   typed
        move.l  part_n,d6
        beq.s   .none
        move.l  count,d0
        add.l   d6,d0
        cmp.l   #ITEMS_MAX,d0
        bhi.s   .full
        jsr     more_groups
        move.l  part,a2
        move.l  cur_x,d4
        move.l  cur_y,d5
        lea     moved,a0
.item:  jsr     copy_item
        jsr     move_item
        clr.w   IT_CHOSEN(a0)
        move.b  cur_layer+1,IT_LAYER(a0)
        clr.b   IT_GROUP(a0)
        cmp.l   #1,part_n
        beq.s   .alone
        move.b  #1,IT_GROUP(a0)                 ; (one_more gives it one of its own)
.alone: jsr     one_more
        lea     IT_SIZE(a2),a2
        subq.l  #1,d6
        bne.s   .item
        jsr     changed
        bra.s   .done
.none:  move.l  #txt_h_part,msg
        bra.s   .beep
.full:  move.l  #txt_full,msg
.beep:  bsr     beep
.done:  movem.l (sp)+,d0/d4-d6/a0-a2
        rts

; It turned a quarter against the clock, mirrored left to right, turned by D0 hundredths of a degree;
; about where it is held
part_quarter:
        bsr     on_hand
        moveq   #0,d4
        moveq   #0,d5
        bsr     quarter_items
        bra.s   part_turned
part_mirror:
        bsr     on_hand
        moveq   #0,d4
        moveq   #0,d7
        bsr     mirror_items
        bra.s   part_turned
part_turn:
        bsr     round_angle
        move.l  d0,d7
        bsr     on_hand
        fmove.d zero,fp0
        fmove.d fp0,tu_x
        fmove.d fp0,tu_y
        bsr     turn_items
part_turned:
        move.l  count,part_n                    ; (a rectangle is four lines now)
        bsr     off_it
        jmp     redraw

; ── One of one's own ─────────────────────────────────────────────────────────

; What is chosen is to be a part: its name asked for, and then where it is held (T_HOLD)
ask_part:
        bsr     how_many
        bne.s   .some
        move.l  #txt_nochosen,msg
        bsr     beep
        jmp     redraw
.some:  lea     txt_none,a0
        moveq   #ASK_PART,d0
        bra     ask
part_named:
        tst.b   ask_buf
        beq     .no
        lea     ask_buf,a0
        lea     own_name,a1
        bsr     append
        move.w  #T_HOLD,tool
        clr.w   n
        jmp     redraw
.no:    jmp     nothing

; What is chosen kept in the kind Own, held at cur_x, cur_y: in the middle of a sheet as this one, so that
; it is a drawing to open too
keep_part:
        movem.l d0-d7/a0-a6,-(sp)
        clr.w   tool
        bsr     how_many
        beq     .done
        move.l  d0,d6                           ; D6 how many
        lea     file_path,a1                    ; its path
        lea     txt_own_path,a0
        bsr     append
        lea     own_name,a0
        bsr     append
        lea     kinds,a0
        bsr     append
        lea     file_path,a0                    ; (one of that name there is?)
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .new
        move.l  d0,d1
        rom     ROM_CLOSE
        lea     txt_replace,a0
        lea     txt_replace_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        cmp.l   #1,d0
        bne     .done
.new:   move.l  #txt_parts,HOST+HOST_ARG0       ; (the folders, if they are not there)
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        move.l  #txt_own_folder,HOST+HOST_ARG0
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        move.l  d6,d1
        lsl.l   #5,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .full
        move.l  d0,a4                           ; A4 its items
        moveq   #1,d0
        bsr     extents
        jsr     sheet_size
        sub.l   ex_l,d0                         ; D4, D5 as far as to the sheet's middle
        sub.l   ex_r,d0
        asr.l   #1,d0
        move.l  d1,d5
        bsr     sum_grid
        move.l  d0,d4
        move.l  d5,d0
        sub.l   ex_b,d0
        sub.l   ex_t,d0
        asr.l   #1,d0
        bsr     sum_grid
        move.l  d0,d5
        move.l  items,a2
        move.l  a4,a3
        move.l  count,d3
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a2)
        beq.s   .not
        move.l  a2,a0
        move.l  a3,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.l  a3,a0
        jsr     move_item
        clr.w   IT_CHOSEN(a0)
        clr.b   IT_LAYER(a0)
        move.l  a1,a3
.not:   lea     IT_SIZE(a2),a2
.next:  subq.l  #1,d3
        bpl.s   .item
        move.l  items,-(sp)                     ; it alone is the drawing while it is written
        move.l  count,-(sp)
        move.w  cur_layer,-(sp)
        move.w  base_kind,-(sp)
        move.l  base_x,-(sp)
        move.l  base_y,-(sp)
        move.l  a4,items
        move.l  d6,count
        clr.w   cur_layer
        clr.w   base_kind
        add.l   cur_x,d4
        move.l  d4,base_x
        add.l   cur_y,d5
        move.l  d5,base_y
        lea     file_path,a0
        jsr     write_doc
        sne     d7
        move.l  (sp)+,base_y
        move.l  (sp)+,base_x
        move.w  (sp)+,base_kind
        move.w  (sp)+,cur_layer
        move.l  (sp)+,count
        move.l  (sp)+,items
        move.l  a4,a0
        rom     ROM_MEMFREE
        tst.b   d7
        bne.s   .beep                           ; (write_doc has said why)
        lea     txt_own,a0                      ; the box opened where it is
        lea     kind_is,a1
        bsr     append
        clr.l   box_top
        moveq   #T_PART,d0
        jsr     take_tool
        move.l  #txt_kept,msg
        bra.s   .done
.full:  move.l  #txt_notsaved,msg
.beep:  bsr     beep
.done:  jsr     ticks
        movem.l (sp)+,d0-d7/a0-a6
        rts
