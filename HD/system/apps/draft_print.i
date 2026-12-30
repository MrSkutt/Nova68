; draft_print.i — Draft printed: to scale, what is drawn in its true size on as many sheets as it
; takes, with marks to lay them by; or the whole sheet with its frame, as large as goes on one.

PR_LINE         equ     20320                   ; what a sheet holds: 8 by 10 inches, in hundredths of a
PR_PAGE         equ     25400                   ;   millimetre
PR_OVER         equ     1000                    ; so much of it is on the next sheet too
PR_MOST         equ     60                      ; sheets at most

print_scale:
        moveq   #0,d0
        bra.s   print_it
print_fit:
        moveq   #1,d0
print_it:
        move.w  d0,pr_fit
        bsr     print_plan
        beq     .empty
        move.l  pr_across,d1
        mulu.l  pr_down,d1
        cmp.l   #PR_MOST,d1
        bhi     .many
        move.l  d1,pr_sheets
        moveq   #0,d2
        lea     pr_from,a1
        rom     ROM_PRINTASK
        tst.l   d0
        beq.s   .not
        move.l  pr_sheets,d1                    ; the last asked for (0: to the end), and the first
        moveq   #0,d0
        move.w  pr_to,d0
        beq.s   .end
        cmp.l   d1,d0
        bhs.s   .end
        move.l  d0,d1
.end:   move.l  d1,pr_last
        moveq   #0,d0
        move.w  pr_from,d0
        subq.l  #1,d0
        bpl.s   .first
        moveq   #0,d0
.first: move.l  d0,pr_first
        cmp.l   d1,d0
        blo.s   .some
.not:   jmp     redraw
.some:  bsr     po_ready
        moveq   #0,d0
        move.w  pr_lying,d0
        bsr     po_begin
        move.l  po_w,d1
        mulu.l  po_h,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,pr_pix
        beq     .nomem
        bsr     print_ramps
        bsr     keep_view
        move.w  #1,printing
        moveq   #0,d6
        move.w  pr_copies,d6
        bne.s   .copy
        moveq   #1,d6
.copy:  move.l  pr_first,d7
.sheet: bsr     print_sheet
        addq.l  #1,d7
        cmp.l   pr_last,d7
        blo.s   .sheet
        subq.l  #1,d6
        bne.s   .copy
        clr.w   printing
        bsr     back_view
        bsr     make_dark
        move.l  pr_pix,a0
        rom     ROM_MEMFREE
        move.w  #1,stale
        lea     title_plain,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_title,a0
.named: bsr     po_end
        tst.l   d0
        bpl.s   .out
        move.l  #txt_noprinter,msg
        bra.s   .said
.out:   rts
.empty: move.l  #txt_noprint,msg
        bra.s   .said
.many:  move.l  #txt_manysheets,msg
        bra.s   .said
.nomem: move.l  #txt_nomemory,msg
.said:  bsr     beep
        jmp     redraw

; How it goes on the paper: pr_lying, pr_across × pr_down sheets, pr_x and pr_y (the first one's top
; left, on the drawing) → Z set if there is nothing to print
print_plan:
        moveq   #1,d0
        move.l  d0,pr_across
        move.l  d0,pr_down
        clr.w   pr_lying
        tst.w   pr_fit
        beq.s   .scale
        jsr     sheet_size
        cmp.l   d1,d0
        blt.s   .some
        move.w  #1,pr_lying
.some:  moveq   #1,d0
        rts
.scale: moveq   #0,d0
        bsr     extents
        beq     .none
        moveq   #0,d2
        move.w  den,d2
        move.l  ex_r,d0                         ; D3, D4 its size on paper, two millimetres free round it
        sub.l   ex_l,d0
        divu.l  d2,d0
        move.l  d0,d3
        add.l   #401,d3
        move.l  ex_t,d0
        sub.l   ex_b,d0
        divu.l  d2,d0
        move.l  d0,d4
        add.l   #401,d4
        move.l  #PR_LINE,d5                     ; upright, or lying if that takes fewer sheets
        move.l  #PR_PAGE,d6
        bsr     .sheets
        move.l  d0,pr_across
        move.l  d1,pr_down
        mulu.l  d0,d1
        move.l  d1,d7
        exg     d5,d6
        bsr     .sheets
        move.l  d0,d2
        mulu.l  d1,d2
        cmp.l   d7,d2
        bhi.s   .way
        blo.s   .lying
        cmp.l   d4,d3                           ; (as many: as it is wider or higher)
        ble.s   .way
.lying: move.l  d0,pr_across
        move.l  d1,pr_down
        move.w  #1,pr_lying
.way:   tst.w   pr_lying
        bne.s   .wayset
        exg     d5,d6                           ; D5 × D6 a sheet
.wayset:
        moveq   #0,d2
        move.w  den,d2
        move.l  pr_across,d0                    ; in the middle of them
        subq.l  #1,d0
        move.l  d5,d1
        sub.l   #PR_OVER,d1
        mulu.l  d1,d0
        add.l   d5,d0
        sub.l   d3,d0
        asr.l   #1,d0
        add.l   #200,d0
        muls.l  d2,d0
        neg.l   d0
        add.l   ex_l,d0
        move.l  d0,pr_x
        move.l  pr_down,d0
        subq.l  #1,d0
        move.l  d6,d1
        sub.l   #PR_OVER,d1
        mulu.l  d1,d0
        add.l   d6,d0
        sub.l   d4,d0
        asr.l   #1,d0
        add.l   #200,d0
        muls.l  d2,d0
        add.l   ex_t,d0
        move.l  d0,pr_y
        moveq   #1,d0
.none:  rts
; So many sheets of D5 × D6 for D3 × D4 → D0, D1
.sheets:
        move.l  d3,d0
        move.l  d5,d1
        bsr.s   .one
        move.l  d0,-(sp)
        move.l  d4,d0
        move.l  d6,d1
        bsr.s   .one
        move.l  d0,d1
        move.l  (sp)+,d0
        rts
.one:   sub.l   #PR_OVER,d1
        sub.l   #PR_OVER+1,d0
        bpl.s   .long
        moveq   #0,d0
.long:  divu.l  d1,d0
        addq.l  #1,d0
        rts

; Sheet D7 (from 0: along, then down) drawn and sent
print_sheet:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  pr_pix,a0                       ; white
        move.l  po_w,d0
        mulu.l  po_h,d0
        lsr.l   #4,d0
        moveq   #0,d1
.white: move.l  d1,(a0)+
        move.l  d1,(a0)+
        move.l  d1,(a0)+
        move.l  d1,(a0)+
        subq.l  #1,d0
        bne.s   .white
        move.l  pr_pix,a0
        move.l  po_w,d1
        move.l  po_h,d2
        bsr     target
        clr.l   clip_l
        clr.l   clip_t
        move.l  d1,clip_r
        move.l  d2,clip_b
        tst.w   pr_fit
        bne     .fit
        fmove.l po_dpi,fp0                      ; so many of its dots a hundredth of a millimetre drawn
        fdiv.d  c_inch,fp0
        moveq   #0,d0
        move.w  den,d0
        fdiv.l  d0,fp0
        fmove.d fp0,v_scale
        divul.l pr_across,d1:d7                 ; D1 along, D7 down
        move.l  d1,pr_col
        move.l  d7,pr_row
        move.l  #PR_LINE,d5
        move.l  #PR_PAGE,d6
        tst.w   pr_lying
        beq.s   .upright
        exg     d5,d6
.upright:
        sub.l   #PR_OVER,d5
        sub.l   #PR_OVER,d6
        mulu.l  d0,d5                           ; from sheet to sheet, on the drawing
        mulu.l  d0,d6
        mulu.l  d5,d1
        add.l   pr_x,d1
        fmove.l d1,fp0
        fmul.d  v_scale,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,v_ox
        mulu.l  d6,d7
        move.l  pr_y,d0
        sub.l   d7,d0
        fmove.l d0,fp0
        fmul.d  v_scale,fp0
        fmove.d fp0,v_oy
        bsr     .paper
        bra     .items
.fit:   jsr     sheet_size                      ; the whole sheet, in the middle
        fmove.l po_w,fp0
        fsub.d  two,fp0
        fmove.l d0,fp1
        fdiv.x  fp1,fp0
        fmove.l po_h,fp2
        fsub.d  two,fp2
        fmove.l d1,fp3
        fdiv.x  fp3,fp2
        fcmp.x  fp2,fp0
        fble    .narrow
        fmove.x fp2,fp0
.narrow:
        fmove.d fp0,v_scale
        fmove.l po_w,fp2
        fmul.x  fp0,fp1
        fsub.x  fp1,fp2
        fmul.d  half,fp2
        fmove.d fp2,v_ox
        fmove.l po_h,fp2
        fmul.x  fp0,fp3
        fadd.x  fp3,fp2
        fmul.d  half,fp2
        fmove.d fp2,v_oy
        bsr     .paper
        jsr     draw_frame
.items: bsr     draw_hatches
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  bsr     shown
        beq.s   .not
        bsr     draw_item
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        tst.w   pr_fit
        bne.s   .send
        cmp.l   #1,pr_sheets
        beq.s   .send
        bsr     print_marks
.send:  move.l  pr_pix,a0
        bsr     po_page
        movem.l (sp)+,d0-d7/a0-a6
        rts
.paper: fmove.d v_scale,fp0                     ; a millimetre of paper in dots
        moveq   #0,d0
        move.w  den,d0
        mulu.l  #UNIT,d0
        fmul.l  d0,fp0
        fmove.d fp0,v_ppm
        rts

; Several sheets: a cross where each lies over the next, half a centimetre in from its corners, and which
; one it is
print_marks:
        movem.l d0-d5/a0-a1,-(sp)
        move.l  #prn_ramps+17,st_ramp
        clr.l   st_dash
        fmove.d c_half4,fp0
        fadd.x  fp0,fp0
        fmove.d fp0,st_half
        move.l  po_dpi,d5                       ; D5 half a centimetre, D4 the arms
        mulu.l  #PR_OVER/2,d5
        divu.l  #2540,d5
        move.l  d5,d4
        lsr.l   #1,d4
        moveq   #4-1,d3
.corner:
        move.l  d5,d0
        btst    #0,d3
        beq.s   .left
        neg.l   d0
        add.l   po_w,d0
.left:  move.l  d5,d1
        btst    #1,d3
        beq.s   .top
        neg.l   d1
        add.l   po_h,d1
.top:   lea     ln,a0
        move.l  d0,d2
        sub.l   d4,d2
        bsr     .put
        move.l  d1,d2
        bsr     .put
        move.l  d0,d2
        add.l   d4,d2
        bsr     .put
        move.l  d1,d2
        bsr     .put
        bsr     seg
        lea     ln,a0
        move.l  d0,d2
        bsr     .put
        move.l  d1,d2
        sub.l   d4,d2
        bsr     .put
        move.l  d0,d2
        bsr     .put
        move.l  d1,d2
        add.l   d4,d2
        bsr     .put
        bsr     seg
        dbf     d3,.corner
        lea     line,a1                         ; Sheet 2 of 6: row 1, column 2
        lea     txt_sheet_no,a0
        bsr     append
        move.l  pr_row,d0
        mulu.l  pr_across,d0
        add.l   pr_col,d0
        addq.l  #1,d0
        bsr     put_num
        lea     txt_sheet_of,a0
        bsr     append
        move.l  pr_sheets,d0
        bsr     put_num
        lea     txt_sheet_row,a0
        bsr     append
        move.l  pr_row,d0
        addq.l  #1,d0
        bsr     put_num
        lea     txt_sheet_col,a0
        bsr     append
        move.l  pr_col,d0
        addq.l  #1,d0
        bsr     put_num
        clr.b   (a1)
        fmove.l po_w,fp0
        fmul.d  half,fp0
        fmove.l po_h,fp1
        fsub.l  d5,fp1
        move.l  #250,d0
        lea     line,a0
        bsr     word
        movem.l (sp)+,d0-d5/a0-a1
        rts
.put:   fmove.l d2,fp0
        fmove.d fp0,(a0)+
        rts

; prn_ramps: 17 bytes an ink, 0 for a white dot: a dot where half of it or more is covered
print_ramps:
        movem.l d0-d2/a0,-(sp)
        lea     prn_ramps,a0
        moveq   #0,d0
.ink:   moveq   #0,d1
.part:  moveq   #0,d2
        cmp.l   #8,d1
        blo.s   .put
        move.l  d0,d2
.put:   move.b  d2,(a0)+
        addq.l  #1,d1
        cmp.l   #17,d1
        blo.s   .part
        addq.l  #1,d0
        cmp.l   #PO_INKS,d0
        bls.s   .ink
        lea     dark,a0                         ; (over one another: the first layer's black last)
        clr.b   (a0)+
        moveq   #PO_INKS-1,d0
        moveq   #127,d1
.dark:  move.b  d1,(a0)+
        subq.l  #1,d1
        dbf     d0,.dark
        movem.l (sp)+,d0-d2/a0
        rts
