; draft_text.i — Draft's letters: from the outline fonts of system/fonts (.n68o), at any size and turned
; any way, as lines like all else that is drawn: pressed, chosen and measured by them, or filled.
;
;   get_font       D0 = a font (its number in fams), D1 = its looks (bit 0 bold, 1 italic) → A0 its file
;   letters        A0 = a text: its letters' edges given to em_to, from tx_x, tx_y on
;   letters_filled the same, the letters filled in st_ramp
;   walk_text      A5 = an item that is a text: either, as em_draw says
;   word           A0 = a text, its middle at FP0, FP1, D0 its size in hundredths of a millimetre of paper
;
; A font's file: "N68O", … 8.w how far up and 10.w down its letters go, 14.w how many; from 16 eight
; bytes a letter (its code.w, its width.w, its outline's place.l): the box, then 1 move, 2 line, 3 curve,
; 0 the end, each with its points, in thousandths of the size.

; ── The fonts ────────────────────────────────────────────────────────────────

; Those of system/fonts put into fams after Sans and Serif, unless they are there (their numbers stay)
list_fonts:
        movem.l d0-d2/d7/a0-a2,-(sp)
        tst.w   nfams
        bne.s   .begun
        lea     txt_sans,a0
        bsr     add_fam
        lea     txt_serif,a0
        bsr     add_fam
.begun: moveq   #0,d7
.entry: move.l  #fonts_folder,HOST+HOST_ARG0
        move.l  d7,HOST+HOST_ARG1
        move.l  #dir_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        addq.l  #1,d7
        tst.l   dir_ent
        bmi.s   .entry
        lea     dir_ent+8,a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #6,a1                           ; A1 where its .n68o would be
        move.l  a1,d0
        sub.l   a0,d0
        ble.s   .entry
        cmp.l   #FAM_NAME-1,d0
        bhi.s   .entry
        lea     txt_n68o,a2
        bsr     .ends
        bne.s   .entry
        clr.b   (a1)
        subq.l  #5,a1                           ; (a bold one is its upright one's)
        cmp.l   a0,a1
        blo.s   .named
        lea     txt_bold_end,a2
        bsr     .ends
        beq.s   .entry
.named: bsr     add_fam
        bra.s   .entry
.done:  movem.l (sp)+,d0-d2/d7/a0-a2
        rts
; Are the letters at A1 those of A2 (small ones)? → Z set
.ends:  move.l  a1,-(sp)
.each:  move.b  (a2)+,d2
        beq.s   .same
        move.b  (a1)+,d1
        cmp.b   #'A',d1
        blo.s   .small
        cmp.b   #'Z',d1
        bhi.s   .small
        or.b    #$20,d1
.small: cmp.b   d1,d2
        beq.s   .each
.same:  move.l  (sp)+,a1
        tst.b   d2
        rts

; The font named A0 among fams, put there if it is not → D0 its number (0, Sans, if there is no room)
add_fam:
        movem.l d1-d3/a1-a3,-(sp)
        lea     fams,a1
        moveq   #0,d0
.look:  cmp.w   nfams,d0
        bhs.s   .new
        move.l  a0,a2
        move.l  a1,a3
.same:  move.b  (a2)+,d1
        cmp.b   (a3)+,d1
        bne.s   .next
        tst.b   d1
        bne.s   .same
        bra.s   .done
.next:  lea     FAM_NAME(a1),a1
        addq.l  #1,d0
        bra.s   .look
.new:   cmp.w   #NFONTS,d0
        bhs.s   .full
        move.l  a0,a2
        moveq   #FAM_NAME-2,d2
.copy:  move.b  (a2)+,(a1)+
        dbeq    d2,.copy
        clr.b   (a1)
        addq.w  #1,nfams
        bra.s   .done
.full:  moveq   #0,d0
.done:  movem.l (sp)+,d1-d3/a1-a3
        rts

; Font D0 as it is called in a menu → A0
fam_label:
        lea     txt_sans_n,a0
        tst.w   d0
        beq.s   .done
        lea     txt_serif_n,a0
        cmp.w   #1,d0
        beq.s   .done
        lea     fams,a0
        move.l  d0,-(sp)
        mulu.w  #FAM_NAME,d0
        add.l   d0,a0
        move.l  (sp)+,d0
.done:  rts

; Font D0 with the looks D1 → A0 its file, read the first time (no bold one: the upright; not there:
; Sans; not even that: 0)
get_font:
        movem.l d0-d5/a1-a3,-(sp)
        and.l   #$FFFF,d0
        and.l   #1,d1
        cmp.w   #NFONTS,d0
        blo.s   .try
        moveq   #0,d0
.try:   move.l  d0,d2
        add.l   d2,d2
        add.l   d1,d2
        lea     font_files,a2
        lea     (a2,d2.l*4),a2                  ; A2 where its file's place is: 0 not looked for, 1 not there
        move.l  (a2),d2
        beq.s   .read
        cmp.l   #1,d2
        bne     .have
.other: tst.l   d1
        beq.s   .plain
        moveq   #0,d1
        bra.s   .try
.plain: moveq   #0,d2
        tst.l   d0
        beq     .have
        moveq   #0,d0
        bra.s   .try
.read:  move.l  #1,(a2)
        lea     line2,a1                        ; /system/fonts/name(_bold).n68o
        lea     fonts_folder,a0
        bsr     append
        move.b  #'/',(a1)+
        move.l  d0,d2
        mulu.w  #FAM_NAME,d2
        lea     fams,a0
        add.l   d2,a0
        bsr     append
        tst.l   d1
        beq.s   .upright
        lea     txt_bold_end,a0
        bsr     append
.upright:
        lea     txt_n68o,a0
        bsr     append
        movem.l d0-d1,-(sp)
        move.l  #FONT_MAX,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d3
        beq.s   .failed
        lea     line2,a0
        move.l  d3,a1
        move.l  #FONT_MAX,d1
        rom     ROM_LOAD
        move.l  d3,a0
        cmp.l   #24,d0
        blt.s   .free
        cmp.l   #"N68O",(a0)
        bne.s   .free
        moveq   #0,d4                           ; (its table inside it)
        move.w  14(a0),d4
        lsl.l   #3,d4
        add.l   #16,d4
        cmp.l   d0,d4
        bhi.s   .free
        move.l  d3,(a2)
        bra.s   .failed
.free:  rom     ROM_MEMFREE
.failed:
        movem.l (sp)+,d0-d1
        bra     .try
.have:  move.l  d2,a0
        movem.l (sp)+,d0-d5/a1-a3
        rts

; ── Letters ──────────────────────────────────────────────────────────────────

; The code of the letter at A4 → D0, A4 after it (0 at the end, A4 still there)
utf8:   moveq   #0,d0
        move.b  (a4)+,d0
        bne.s   .some
        subq.l  #1,a4
        rts
.some:  cmp.b   #$80,d0
        blo.s   .done
        movem.l d1-d2,-(sp)
        moveq   #1,d2                           ; how many more
        cmp.b   #$E0,d0
        blo.s   .two
        moveq   #2,d2
        cmp.b   #$F0,d0
        blo.s   .three
        moveq   #3,d2
        and.b   #$07,d0
        bra.s   .more
.three: and.b   #$0F,d0
        bra.s   .more
.two:   and.b   #$1F,d0
.more:  move.b  (a4),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1                         ; (cut short: what there is)
        bne.s   .last
        lsl.l   #6,d0
        move.b  (a4)+,d1
        and.l   #$3F,d1
        or.l    d1,d0
        subq.l  #1,d2
        bne.s   .more
.last:  movem.l (sp)+,d1-d2
.done:  rts

; The letter of the code D0 in tx_font → A2 its eight bytes, or those of ? (Z set: neither)
find_letter:
        movem.l d0-d2,-(sp)
.again: move.l  tx_font,a2
        move.w  14(a2),d1
        lea     16(a2),a2
        moveq   #0,d2
        bra.s   .next
.each:  move.w  (a2),d2
        cmp.l   d2,d0
        beq.s   .found
        addq.l  #8,a2
.next:  dbf     d1,.each
        cmp.l   #'?',d0
        beq.s   .none
        moveq   #'?',d0
        bra.s   .again
.found: moveq   #1,d1
        movem.l (sp)+,d0-d2                     ; (the flags kept)
        rts
.none:  moveq   #0,d1
        movem.l (sp)+,d0-d2
        rts

; How wide the text A0 is in tx_font: its widest line → D0, in thousandths of its size
text_units:
        movem.l d1-d2/a2/a4,-(sp)
        move.l  a0,a4
        moveq   #0,d1
        moveq   #0,d2
.char:  bsr     utf8
        tst.l   d0
        beq.s   .line
        cmp.l   #10,d0
        beq.s   .line
        bsr     find_letter
        beq.s   .char
        moveq   #0,d0
        move.w  2(a2),d0
        add.l   d0,d1
        bra.s   .char
.line:  cmp.l   d2,d1
        bls.s   .narrow
        move.l  d1,d2
.narrow:
        moveq   #0,d1
        tst.l   d0
        bne.s   .char
        move.l  d2,d0
        movem.l (sp)+,d1-d2/a2/a4
        rts

; How wide the line that begins at A4 is in tx_font → D0, in thousandths of its size
line_units:
        movem.l d1/a2/a4,-(sp)
        moveq   #0,d1
.char:  bsr     utf8
        tst.l   d0
        beq.s   .end
        cmp.l   #10,d0
        beq.s   .end
        bsr     find_letter
        beq.s   .char
        moveq   #0,d0
        move.w  2(a2),d0
        add.l   d0,d1
        bra.s   .char
.end:   move.l  d1,d0
        movem.l (sp)+,d1/a2/a4
        rts

; Where that line begins → tx_pen: at the text's place, or half its width to the left of it (tx_middle)
line_pen:
        clr.l   tx_pen
        tst.w   tx_middle
        beq.s   .done
        move.l  d0,-(sp)
        bsr.s   line_units
        lsr.l   #1,d0
        neg.l   d0
        move.l  d0,tx_pen
        move.l  (sp)+,d0
.done:  rts

; … and its first line, A4 all its lines → tx_down: as far over the place as the last one is under it
first_line:
        clr.l   tx_down
        tst.w   tx_middle
        beq.s   .done
        movem.l d0/a4,-(sp)
        move.l  #716/2,d0                       ; (half as high as a capital)
.byte:  tst.b   (a4)
        beq.s   .end
        cmp.b   #10,(a4)+
        bne.s   .byte
        sub.l   #LEADING/2,d0
        bra.s   .byte
.end:   move.l  d0,tx_down
        movem.l (sp)+,d0/a4
.done:  rts

; The text A0 in tx_font (tx_slant: italic): its letters' edges to em_to as lines, the first line's
; baseline from tx_x, tx_y, tx_k pixels for a thousandth of the size, turned by tx_cos, tx_sin; tx_ex,
; tx_ey (and tx_tx, tx_ty at the letters' top) are where a letter after it would be
letters:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a4
        bsr.s   line_pen
        bsr.s   first_line
        clr.w   tx_open
        fmove.d tx_k,fp0                        ; a curve in more lines the larger it is
        fmul.d  c_curve,fp0
        fcmp.d  c_curves,fp0
        fblt    .few
        fmove.d c_curves,fp0
.few:   fmove.l fp0,d0
        addq.l  #2,d0
        move.l  d0,tx_steps
.char:  bsr     utf8
        tst.l   d0
        beq     .end
        cmp.l   #10,d0
        bne.s   .letter
        add.l   #LEADING,tx_down
        bsr     line_pen
        bra.s   .char
.letter:
        bsr     find_letter
        beq.s   .char
        move.l  a2,-(sp)
        move.l  tx_font,a3
        add.l   4(a2),a3
        addq.l  #8,a3                           ; (past its box)
        tst.w   tx_fill
        beq.s   .cmd
        bsr     fill_begin
.cmd:   move.w  (a3)+,d0
        cmp.w   #1,d0
        beq.s   .move
        cmp.w   #2,d0
        beq.s   .line
        cmp.w   #3,d0
        beq.s   .curve
        bsr     .close
        tst.w   tx_fill
        beq.s   .unfilled
        bsr     fill
.unfilled:
        move.l  (sp)+,a2
        moveq   #0,d0
        move.w  2(a2),d0
        add.l   d0,tx_pen
        bra     .char
.move:  bsr     .close
        bsr     .point
        fmove.d fp0,tx_sx
        fmove.d fp1,tx_sy
        fmove.d fp0,tx_cx
        fmove.d fp1,tx_cy
        move.w  #1,tx_open
        bra.s   .cmd
.line:  bsr     .point
        bsr     .to
        bra.s   .cmd
.curve: move.l  tx_cx,tx_px                     ; from P by Q to E, t from 0 to 1 in tx_steps
        move.l  tx_cx+4,tx_px+4
        move.l  tx_cy,tx_py
        move.l  tx_cy+4,tx_py+4
        bsr     .point
        fmove.d fp0,tx_qx
        fmove.d fp1,tx_qy
        bsr     .point
        fmove.d fp0,tx_rx
        fmove.d fp1,tx_ry
        moveq   #1,d7
.step:  fmove.l d7,fp2
        fdiv.l  tx_steps,fp2                    ; FP2 t, FP3 1 − t
        fmove.d one,fp3
        fsub.x  fp2,fp3
        fmove.x fp3,fp4                         ; FP4 (1 − t)², FP5 2t(1 − t), FP6 t²
        fmul.x  fp4,fp4
        fmove.x fp2,fp5
        fmul.x  fp3,fp5
        fadd.x  fp5,fp5
        fmove.x fp2,fp6
        fmul.x  fp6,fp6
        fmove.d tx_px,fp0
        fmul.x  fp4,fp0
        fmove.d tx_qx,fp7
        fmul.x  fp5,fp7
        fadd.x  fp7,fp0
        fmove.d tx_rx,fp7
        fmul.x  fp6,fp7
        fadd.x  fp7,fp0
        fmove.d tx_py,fp1
        fmul.x  fp4,fp1
        fmul.d  tx_qy,fp5
        fadd.x  fp5,fp1
        fmul.d  tx_ry,fp6
        fadd.x  fp6,fp1
        bsr     .to
        addq.l  #1,d7
        cmp.l   tx_steps,d7
        bls     .step
        bra     .cmd
.end:   moveq   #0,d0
        moveq   #0,d1
        bsr     .turned
        fmove.d fp0,tx_ex
        fmove.d fp1,tx_ey
        moveq   #0,d0
        move.l  #760,d1
        bsr     .turned
        fmove.d fp0,tx_tx
        fmove.d fp1,tx_ty
        movem.l (sp)+,d0-d7/a0-a6
        rts
; Back to where the contour began
.close: tst.w   tx_open
        beq.s   .closed
        fmove.d tx_sx,fp0
        fmove.d tx_sy,fp1
        bsr.s   .to
        clr.w   tx_open
.closed:
        rts
; A line on to FP0, FP1
.to:    move.l  tx_cx,ln
        move.l  tx_cx+4,ln+4
        move.l  tx_cy,ln+8
        move.l  tx_cy+4,ln+12
        fmove.d fp0,ln+16
        fmove.d fp1,ln+24
        fmove.d fp0,tx_cx
        fmove.d fp1,tx_cy
        move.l  em_to,a1
        jsr     (a1)
        rts
; The next of the outline's points (A3) in pixels → FP0, FP1
.point: move.w  (a3)+,d0
        ext.l   d0
        move.w  (a3)+,d1
        ext.l   d1
        tst.w   tx_slant
        beq.s   .turned
        move.l  d1,d2                           ; (italic: 13/64 aside for each up)
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.turned:
        add.l   tx_pen,d0
        sub.l   tx_down,d1
        fmove.l d0,fp2
        fmul.d  tx_k,fp2
        fmove.l d1,fp3
        fmul.d  tx_k,fp3
        fmove.x fp2,fp0
        fmul.d  tx_cos,fp0
        fmove.x fp3,fp1
        fmul.d  tx_sin,fp1
        fsub.x  fp1,fp0
        fadd.d  tx_x,fp0
        fmul.d  tx_sin,fp2
        fmul.d  tx_cos,fp3
        fadd.x  fp3,fp2
        fmove.d tx_y,fp1
        fsub.x  fp2,fp1
        rts

letters_filled:
        move.l  em_to,-(sp)
        move.l  #fill_edge,em_to
        move.w  #1,tx_fill
        bsr     letters
        clr.w   tx_fill
        move.l  (sp)+,em_to
        rts

; ── A letter filled ──────────────────────────────────────────────────────────

fill_begin:
        clr.l   fe_n
        move.l  #fe_edges,fe_at
        fmove.d c_flat,fp0
        fmove.d fp0,fe_left
        fmove.d fp0,fe_top
        fneg.x  fp0,fp0
        fmove.d fp0,fe_right
        fmove.d fp0,fe_bot
        rts

; em_to: the line ln an edge of what is to be filled
fill_edge:
        tst.w   recording
        bne     rec_edge
        movem.l d0/a0,-(sp)
        fmove.d ln,fp0
        fmove.d ln+8,fp1
        fmove.d ln+16,fp2
        fmove.d ln+24,fp3
        fcmp.x  fp1,fp3
        fbeq    .done                           ; (level: no edge)
        moveq   #1,d0
        fbgt    .down
        moveq   #-1,d0
        fmove.x fp0,fp4
        fmove.x fp2,fp0
        fmove.x fp4,fp2
        fmove.x fp1,fp4
        fmove.x fp3,fp1
        fmove.x fp4,fp3
.down:  cmp.l   #FE_MAX,fe_n
        bhs     .done
        move.l  fe_at,a0
        fmove.d fp0,(a0)+
        fmove.d fp1,(a0)+
        fmove.d fp3,(a0)+
        fmove.x fp2,fp4
        fsub.x  fp0,fp4
        fmove.x fp3,fp5
        fsub.x  fp1,fp5
        fdiv.x  fp5,fp4
        fmove.d fp4,(a0)+
        move.l  d0,(a0)+
        clr.l   (a0)+
        move.l  a0,fe_at
        addq.l  #1,fe_n
        fcmp.d  fe_top,fp1                      ; how far it goes each way
        fbge    .top
        fmove.d fp1,fe_top
.top:   fcmp.d  fe_bot,fp3
        fble    .bot
        fmove.d fp3,fe_bot
.bot:   fcmp.x  fp0,fp2
        fbge    .sides
        fmove.x fp0,fp4
        fmove.x fp2,fp0
        fmove.x fp4,fp2
.sides: fcmp.d  fe_left,fp0
        fbge    .left
        fmove.d fp0,fe_left
.left:  fcmp.d  fe_right,fp2
        fble    .done
        fmove.d fp2,fe_right
.done:  movem.l (sp)+,d0/a0
        rts

; What the edges go round filled in st_ramp's colours, as seg draws: each row four times, each time how
; much of a pixel is to the right of each edge added up along it
fill:   tst.w   recording
        bne     rec_fill
        movem.l d0-d7/a0-a6,-(sp)
        tst.l   fe_n
        beq     .out
        fmove.d fe_left,fp0                     ; D4 its first column, D5 after its last, within the clip
        fcmp.l  clip_r,fp0
        fbge    .out
        fmove.d fe_right,fp1
        fcmp.l  clip_l,fp1
        fble    .out
        move.l  clip_l,d4
        fcmp.l  d4,fp0
        fble    .fromclip
        fmove.l fp0,d4
        subq.l  #1,d4
        cmp.l   clip_l,d4
        bge.s   .fromclip
        move.l  clip_l,d4
.fromclip:
        move.l  clip_r,d5
        fcmp.l  d5,fp1
        fbge    .toclip
        fmove.l fp1,d5
        addq.l  #2,d5
        cmp.l   clip_r,d5
        ble.s   .toclip
        move.l  clip_r,d5
.toclip:
        fmove.d fe_top,fp0                      ; D6, D7 its rows
        fcmp.l  clip_b,fp0
        fbge    .out
        fmove.d fe_bot,fp1
        fcmp.l  clip_t,fp1
        fble    .out
        move.l  clip_t,d6
        fcmp.l  d6,fp0
        fble    .topclip
        fmove.l fp0,d6
        subq.l  #1,d6
        cmp.l   clip_t,d6
        bge.s   .topclip
        move.l  clip_t,d6
.topclip:
        move.l  clip_b,d7
        fcmp.l  d7,fp1
        fbge    .botclip
        fmove.l fp1,d7
        addq.l  #2,d7
        cmp.l   clip_b,d7
        ble.s   .botclip
        move.l  clip_b,d7
.botclip:
        move.l  d5,d3
        sub.l   d4,d3
        ble     .out
        move.l  d3,fe_wide
        lea     fe_acc,a1
        addq.l  #1,d3
.clear: clr.l   (a1)+
        subq.l  #1,d3
        bpl.s   .clear
        lea     rows,a4
        sub.l   a5,a5
        tst.w   st_over
        bne.s   .over
        lea     dark,a5
.over:  move.l  st_ramp,a6
.row:   cmp.l   d7,d6
        bge     .out
        fmove.l d6,fp7
        fadd.d  c_eighth,fp7
        moveq   #4-1,d3
.sub:   lea     fe_edges,a0
        move.l  fe_n,d2
.edge:  fcmp.d  8(a0),fp7
        fblt    .skip
        fcmp.d  16(a0),fp7
        fbge    .skip
        fmove.x fp7,fp0
        fsub.d  8(a0),fp0
        fmul.d  24(a0),fp0
        fadd.d  (a0),fp0
        fsub.l  d4,fp0                          ; where it is, from the first column
        moveq   #0,d0
        ftst.x  fp0
        fble    .at
        move.l  fe_wide,d0
        swap    d0
        fcmp.l  fe_wide,fp0
        fbge    .at
        fmul.d  c65536,fp0
        fmove.l fp0,d0
.at:    move.l  d0,d1
        clr.w   d1
        swap    d1
        lea     fe_acc,a1
        lea     (a1,d1.l*4),a1
        and.l   #$FFFF,d0                       ; the pixel it is in: less by what is to its left
        lsr.l   #2,d0
        move.l  #16384,d1
        sub.l   d0,d1
        tst.l   32(a0)
        bpl.s   .plus
        neg.l   d0
        neg.l   d1
.plus:  add.l   d1,(a1)+
        add.l   d0,(a1)
.skip:  lea     FE_SIZE(a0),a0
        subq.l  #1,d2
        bne     .edge
        fadd.d  c_quarter,fp7
        dbf     d3,.sub
        move.l  (a4,d6.l*4),a2                  ; the row, from what there is up to each pixel
        add.l   d4,a2
        lea     fe_acc,a1
        move.l  fe_wide,d2
        moveq   #0,d0
.px:    add.l   (a1),d0
        clr.l   (a1)+
        move.l  d0,d1
        beq.s   .next
        bpl.s   .pos
        neg.l   d1
.pos:   add.l   #2048,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        cmp.l   #16,d1
        bls.s   .most
        moveq   #16,d1
.most:  move.b  (a6,d1.l),d1
        beq.s   .next
        move.l  a5,d3
        beq.s   .put
        moveq   #0,d3
        move.b  (a2),d3
        move.b  (a5,d3.l),d3
        and.l   #$FF,d1
        cmp.b   (a5,d1.l),d3
        bhs.s   .next
.put:   move.b  d1,(a2)
.next:  addq.l  #1,a2
        subq.l  #1,d2
        bne.s   .px
        clr.l   (a1)+
        addq.l  #1,d6
        bra     .row
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts

; ── Texts on the drawing ─────────────────────────────────────────────────────

; Item A0's text → A0
text_at:
        move.l  d0,-(sp)
        move.l  IT_X3(a0),d0
        lea     ed_buf,a0                       ; (−1: the one being written)
        bmi.s   .done
        move.l  texts,a0
        add.l   d0,a0
.done:  movem.l (sp)+,d0
        rts

; Item A5, a text, ready for letters → A0 its text, Z set if there is no font
text_ready:
        movem.l d0-d1,-(sp)
        move.w  IT_Y3+2(a5),d0
        move.w  IT_Y3(a5),d1
        bsr     get_font
        move.l  a0,tx_font
        beq     .none
        clr.w   tx_slant
        btst    #1,d1
        beq.s   .upright
        move.w  #1,tx_slant
.upright:
        clr.w   tx_middle
        cmp.b   #S_MIDDLE,IT_STYLE(a5)
        bne.s   .begins
        move.w  #1,tx_middle
.begins:
        move.l  IT_X1(a5),d0
        bsr     to_sx
        fmove.d fp0,tx_x
        move.l  IT_Y1(a5),d0
        bsr     to_sy
        fmove.d fp0,tx_y
        fmove.l IT_X2(a5),fp0                   ; a tenth of a point is 0.0352777 millimetres
        fmul.d  c_point,fp0
        fmul.d  v_ppm,fp0
        fmove.d fp0,tx_k
        fmove.l IT_Y2(a5),fp1
        fdiv.d  c_radians,fp1
        fcos.x  fp1,fp0
        fmove.d fp0,tx_cos
        fsin.x  fp1,fp0
        fmove.d fp0,tx_sin
        move.l  a5,a0
        bsr     text_at
        moveq   #1,d0
.none:  movem.l (sp)+,d0-d1                     ; (the flags kept)
        rts

; How far along its baseline item A0, a text, goes: its end → D1, D2 on the drawing
text_end:
        movem.l d0/a0/a5,-(sp)
        move.l  a0,a5
        movem.l IT_X1(a5),d1-d2
        bsr     text_ready
        beq     text_none
        bsr     text_units
        fmove.l d0,fp0
        bsr.s   .size
        tst.w   tx_middle                       ; (from its middle)
        beq.s   .all
        fmul.d  half,fp0
.all:   fmove.x fp0,fp1
        fmul.d  tx_cos,fp0
        fmul.d  tx_sin,fp1
        bra.s   text_place
.size:  fmul.l  IT_X2(a5),fp0                   ; thousandths of its size, in hundredths of a millimetre
        fmul.d  c_unit,fp0
        moveq   #0,d0
        move.w  den,d0
        fmul.l  d0,fp0
        rts
; … and its first letter's top, as high as a capital
text_top:
        movem.l d0/a0/a5,-(sp)
        move.l  a0,a5
        movem.l IT_X1(a5),d1-d2
        bsr     text_ready
        beq.s   text_none
        fmove.d c_capital,fp0
        fmul.l  IT_X2(a5),fp0
        fmul.d  c_unit,fp0
        moveq   #0,d0
        move.w  den,d0
        fmul.l  d0,fp0
        fmove.x fp0,fp1
        fmul.d  tx_sin,fp0
        fneg.x  fp0,fp0
        fmul.d  tx_cos,fp1
text_place:
        fadd.l  d1,fp0
        fmove.l fp0,d1
        fadd.l  d2,fp1
        fmove.l fp1,d2
text_none:
        movem.l (sp)+,d0/a0/a5
        rts

walk_text:
        bsr     text_ready
        beq.s   .out
        tst.w   em_draw
        beq     letters
        bra     letters_filled
.out:   rts

; The text A0 in Sans, its middle at FP0, FP1, D0 its size in hundredths of a millimetre of paper, in
; st_ramp → D1 how wide it is in pixels; Z set (nothing drawn) if there is no font
word:   movem.l d0/d2/a0-a1,-(sp)
        fmove.d fp0,tx_x
        fmove.d fp1,tx_y
        bsr     word_width
        beq.s   .none
        fmove.l d1,fp0
        fmul.d  half,fp0
        fneg.x  fp0,fp0
        fadd.d  tx_x,fp0
        fmove.d fp0,tx_x
        fmove.d tx_k,fp0
        fmul.d  c_middle,fp0                    ; (half as high as a capital)
        fadd.d  tx_y,fp0
        fmove.d fp0,tx_y
        fmove.d one,fp0
        fmove.d fp0,tx_cos
        fmove.d zero,fp0
        fmove.d fp0,tx_sin
        bsr     letters_filled
        moveq   #1,d0
.none:  movem.l (sp)+,d0/d2/a0-a1
        rts
word_width:
        movem.l d0/d2/a0-a1,-(sp)
        move.l  a0,a1
        fmove.l d0,fp0
        fmul.d  v_ppm,fp0
        fdiv.d  c_100000,fp0
        fmove.d fp0,tx_k
        clr.w   tx_middle
        clr.w   tx_slant
        moveq   #0,d0
        moveq   #0,d1
        bsr     get_font
        move.l  a0,tx_font
        beq.s   .none
        move.l  a1,a0
        bsr     text_units
        fmove.l d0,fp0
        fmul.d  tx_k,fp0
        fmove.l fp0,d1
        moveq   #1,d0
.none:  movem.l (sp)+,d0/d2/a0-a1
        rts

; D1, D2 a place, D3 × D4 pixels: paper there again
wipe:   tst.w   recording
        bne     rec_wipe
        movem.l d0-d5/a0-a1,-(sp)
        add.l   d1,d3
        add.l   d2,d4
        cmp.l   clip_l,d1
        bge.s   .left
        move.l  clip_l,d1
.left:  cmp.l   clip_r,d3
        ble.s   .right
        move.l  clip_r,d3
.right: cmp.l   clip_t,d2
        bge.s   .top
        move.l  clip_t,d2
.top:   cmp.l   clip_b,d4
        ble.s   .bot
        move.l  clip_b,d4
.bot:   sub.l   d1,d3
        ble.s   .out
        moveq   #0,d0
        tst.w   printing
        bne.s   .white
        move.l  #C_PAPER,d0
.white: lea     rows,a0
.row:   cmp.l   d4,d2
        bge.s   .out
        move.l  (a0,d2.l*4),a1
        add.l   d1,a1
        move.l  d3,d5
.px:    move.b  d0,(a1)+
        subq.l  #1,d5
        bne.s   .px
        addq.l  #1,d2
        bra.s   .row
.out:   movem.l (sp)+,d0-d5/a0-a1
        rts

; ── Written ──────────────────────────────────────────────────────────────────

; The text tool pressed at cur_x, cur_y: a text begins there
begin_text:
        bsr     end_text
        move.l  cur_x,ed_x
        move.l  cur_y,ed_y
        clr.w   ed_middle
        clr.l   ed_angle
        clr.b   ed_buf
        clr.l   ed_n
        move.w  #1,writing
        rts

; The one text chosen written on; Z set if there is one
edit_text:
        movem.l d0-d1/a0-a2,-(sp)
        bsr     chosen_one
        bne     .none
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bne     .none
        move.l  a0,a2
        move.l  a0,d0
        sub.l   items,d0
        lsr.l   #5,d0
        move.l  d0,ed_item
        move.l  IT_X1(a2),ed_x
        move.l  IT_Y1(a2),ed_y
        move.l  IT_Y2(a2),ed_angle
        clr.w   ed_middle
        cmp.b   #S_MIDDLE,IT_STYLE(a2)
        bne.s   .begins
        move.w  #1,ed_middle
.begins:
        move.l  IT_X2(a2),tx_size
        move.l  IT_Y3(a2),tx_look
        bsr     text_at
        lea     ed_buf,a1
        bsr     append
        sub.l   #ed_buf,a1
        move.l  a1,ed_n
        clr.w   IT_CHOSEN(a2)
        move.w  #2,writing
        move.w  #1,stale
        cmp.w   d0,d0
.none:  movem.l (sp)+,d0-d1/a0-a2
        rts

; What is being written, as an item → A0
text_ghost:
        lea     ghost,a0
        move.b  #T_TEXT,IT_TYPE(a0)
        clr.b   IT_STYLE(a0)
        tst.w   ed_middle
        beq.s   .begins
        move.b  #S_MIDDLE,IT_STYLE(a0)
.begins:
        clr.w   IT_CHOSEN(a0)
        move.l  ed_x,IT_X1(a0)
        move.l  ed_y,IT_Y1(a0)
        move.l  tx_size,IT_X2(a0)
        move.l  ed_angle,IT_Y2(a0)
        move.l  #-1,IT_X3(a0)
        move.l  tx_look,IT_Y3(a0)
        clr.l   IT_LAYER(a0)
        move.b  cur_layer+1,IT_LAYER(a0)
        cmp.w   #2,writing                      ; (one there was: where it is)
        bne.s   .new
        move.l  a1,-(sp)
        move.l  ed_item,d0
        lsl.l   #5,d0
        move.l  items,a1
        move.b  IT_LAYER(a1,d0.l),IT_LAYER(a0)
        move.l  (sp)+,a1
.new:   rts

; Written: on the drawing (nothing written: no text; an old one emptied is gone)
end_text:
        tst.w   writing
        beq     .not
        movem.l d0-d3/a0-a2,-(sp)
        move.w  writing,d3
        clr.w   writing
        move.w  #1,stale
        cmp.w   #2,d3
        beq.s   .old
        tst.b   ed_buf
        beq.s   .done
        bsr     text_ghost
        bsr     keep_text
        bmi.s   .full
        move.l  d0,IT_X3(a0)
        bsr     add_item
        bra.s   .done
.old:   move.l  ed_item,d0
        cmp.l   count,d0
        bhs.s   .done
        lsl.l   #5,d0
        move.l  items,a2
        add.l   d0,a2
        tst.b   ed_buf
        beq.s   .gone
        bsr     keep_text
        bmi.s   .full
        move.l  d0,IT_X3(a2)
        move.l  tx_size,IT_X2(a2)
        move.l  tx_look,IT_Y3(a2)
        bsr     changed
        bra.s   .done
.gone:  moveq   #0,d0
        bsr     choose_all
        move.w  #1,IT_CHOSEN(a2)
        bsr     delete
        bra.s   .done
.full:  move.l  #txt_full,msg
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a2
.not:   rts

; ed_buf put among the texts → D0 where (N set: no room). They are never taken away, so that what is
; undone finds its own
keep_text:
        movem.l a0-a1,-(sp)
        move.l  texts_n,d0
        cmp.l   #TEXTS_MAX-ED_MAX-8,d0
        bhi.s   .full
        move.l  texts,a1
        add.l   d0,a1
        lea     ed_buf,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        sub.l   texts,a1
        move.l  a1,texts_n
        tst.l   d0
        bra.s   .done
.full:  moveq   #-1,d0
.done:  movem.l (sp)+,a0-a1
        rts

; A key while a text is written (D1 the letter, D2 the key, D3 those held)
write_key:
        cmp.l   #$E0,d2                         ; (Cmd, Shift … by themselves)
        bhs     none
        btst    #3,d3
        beq.s   .plain
        cmp.l   #KEY_B,d2                       ; (its looks: it goes on)
        beq     flip_bold
        cmp.l   #KEY_I,d2
        beq     flip_italic
        bsr     end_text
        bra     command
.plain: cmp.l   #KEY_ESC,d2
        beq     .drop
        cmp.l   #27,d1
        beq     .drop
        cmp.l   #KEY_RETURN,d2
        beq.s   .return
        cmp.l   #KEY_ENTER,d2
        beq.s   .return
        cmp.l   #13,d1
        beq.s   .return
        cmp.l   #KEY_BACKSPACE,d2
        beq.s   .back
        cmp.l   #32,d1
        blo     none
        cmp.l   #127,d1
        beq     none
.put:   move.l  ed_n,d0
        cmp.l   #ED_MAX-6,d0
        bhs     nothing
        lea     ed_buf,a1
        add.l   d0,a1
        bsr.s   .utf8
        clr.b   (a1)
        sub.l   #ed_buf,a1
        move.l  a1,ed_n
        bra     redraw
.return:
        btst    #0,d3                           ; (Shift: another line)
        beq.s   .end
        moveq   #10,d1
        bra.s   .put
.end:   bsr     end_text
        bra     redraw
.back:  move.l  ed_n,d0
        beq     nothing
        lea     ed_buf,a0
.byte:  subq.l  #1,d0
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1                         ; (a letter of several bytes: all of them)
        bne.s   .cut
        tst.l   d0
        bne.s   .byte
.cut:   clr.b   (a0,d0.l)
        move.l  d0,ed_n
        bra     redraw
.drop:  clr.w   writing
        move.w  #1,stale
        bra     redraw
; The code D1 at A1
.utf8:  cmp.l   #$80,d1
        blo.s   .one
        cmp.l   #$800,d1
        blo.s   .two
        cmp.l   #$10000,d1
        bhs.s   .none
        move.l  d1,d0
        lsr.l   #8,d0
        lsr.l   #4,d0
        or.b    #$E0,d0
        move.b  d0,(a1)+
        move.l  d1,d0
        lsr.l   #6,d0
        and.b   #$3F,d0
        bra.s   .last
.two:   move.l  d1,d0
        lsr.l   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a1)+
        bra.s   .end2
.last:  or.b    #$80,d0
        move.b  d0,(a1)+
.end2:  and.b   #$3F,d1
        or.b    #$80,d1
.one:   move.b  d1,(a1)+
.none:  rts

; The looks or the size chosen (D0 what tx_look is to be, D1 tx_size): for the texts to come, the one being
; written and those chosen
set_look:
        movem.l d0-d3/a0,-(sp)
        move.l  d0,tx_look
        move.l  d1,tx_size
        moveq   #0,d3
        move.l  items,a0
        move.l  count,d2
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .not
        move.l  d0,IT_Y3(a0)
        move.l  d1,IT_X2(a0)
        moveq   #1,d3
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d2
        bpl.s   .item
        tst.l   d3
        beq.s   .done
        bsr     changed
.done:  bsr     ticks
        movem.l (sp)+,d0-d3/a0
        rts

; Is it texts that the band's first choice is about: the tool's, one written, or the one chosen? → Z
; clear; the one chosen has its looks and size put in tx_look and tx_size
about_texts:
        movem.l d0/a0,-(sp)
        cmp.w   #T_TEXT,tool
        beq.s   .yes
        tst.w   writing
        bne.s   .yes
        bsr     chosen_one
        bne.s   .no
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .no
        move.l  IT_Y3(a0),tx_look
        move.l  IT_X2(a0),tx_size
.yes:   moveq   #1,d0
        movem.l (sp)+,d0/a0
        rts
.no:    moveq   #0,d0
        movem.l (sp)+,d0/a0
        rts
