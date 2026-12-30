; printout.s — pages of dots sent to the printer chosen, whichever it is: 9 or 24 pins (216 rows and 240
; columns an inch, in three passes), a laser printer (300 dots an inch) or one with four toners.
;
;   po_ready    what printer it is: po_dpi pixels an inch, po_laser, po_colour
;   po_begin    D0 ≠ 0: its pages lie. A printout begins: po_w × po_h the pixels of a page (8 by 10
;               inches, or 10 by 8), a byte each in the page's buffer, row after row
;   po_sized    the same, with nothing sent: for dots among a printout's letters (po_look and po_send, then
;               po_fed how far down the paper is, in rows)
;   po_page     A0 = the page: 0 white, else an ink's number, from 1 on; then the paper is fed out
;   po_hook     0, or a routine of the program's that po_send calls before each strike and once after the last: D7 the
;               row the paper is to be fed to next, D5 where it is; what it prints itself up to there, it feeds the
;               paper for (→ D5 where it is then; all else as it was)
;   po_end      A0 = the printout's name → D0 = what an event answers so that the Printer shows it (A0
;               its path), or −1 if it was not printed
;
; po_inks, the program's: four bytes an ink (black, cyan, magenta, yellow), from ink 1 on: 0 none of that
; toner, 1 all of it, $80 every other dot. Other printers print every ink black.

PO_LINE         equ     3000                    ; a line's columns at most

po_ready:
        move.l  d0,-(sp)
        clr.w   po_laser
        clr.w   po_colour
        move.l  #216,po_dpi
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .done
        btst    #6,d0                           ; (PRN_LASER)
        beq.s   .done
        move.w  #1,po_laser
        move.l  #300,po_dpi
        btst    #5,d0                           ; (and PRN_24PIN: PRN_COLOUR)
        beq.s   .done
        move.w  #1,po_colour
.done:  move.l  (sp)+,d0
        rts

po_begin:
        movem.l d0-d3/a0-a1,-(sp)
        lea     po_c_upright,a0
        tst.l   d0
        beq.s   .way
        lea     po_c_lying,a0
.way:   move.l  d0,d3
        moveq   #6,d0
        bsr     po_bytes
        move.l  d3,d0
        bsr.s   po_sized
        movem.l (sp)+,d0-d3/a0-a1
        rts

po_sized:
        movem.l d0-d3/a0-a1,-(sp)
        moveq   #8,d1
        moveq   #10,d2
        move.l  d0,d3
        beq.s   .size
        exg     d1,d2
.size:  mulu.l  po_dpi,d1
        move.l  d1,po_w
        mulu.l  po_dpi,d2
        move.l  d2,po_h
        lea     po_cols,a0                      ; each pixel's column on the printer
        moveq   #0,d0
.pixel: move.l  d0,d1
        tst.w   po_laser
        bne.s   .put
        mulu.w  #10,d1                          ; (ten columns for nine pixels)
        tst.l   d3
        bne.s   .lying
        addq.l  #8,d1
        divu.w  #9,d1
        and.l   #$FFFF,d1
        move.l  d0,d2                           ; … one of nine has two
        divu.w  #9,d2
        swap    d2
        tst.w   d2
        bne.s   .put
        or.w    #$8000,d1
        bra.s   .put
.lying: addq.l  #4,d1                           ; (a page that lies: each pixel its own row of the pins)
        divu.w  #9,d1
.put:   move.w  d1,(a0)+
        addq.l  #1,d0
        cmp.l   po_w,d0
        blo.s   .pixel
        movem.l (sp)+,d0-d3/a0-a1
        rts

po_page:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,po_pix
        bsr     po_look
        tst.w   po_colour
        bne.s   .toners
        lea     po_dots,a0                      ; every ink black
        moveq   #1,d0
        moveq   #64-1,d1
        clr.b   (a0)+
.black: move.b  d0,(a0)+
        dbf     d1,.black
        bsr     po_send
        bra.s   .out
.toners:
        moveq   #0,d4                           ; D4 the toner, D5 any sent
        moveq   #0,d5
.toner: lea     po_dots,a0
        lea     po_inks,a1
        lea     po_used+1,a2
        clr.b   (a0)+
        moveq   #0,d2                           ; D2 is there anything in it?
        moveq   #PO_INKS-1,d1
.ink:   move.b  (a1,d4.l),d0
        move.b  d0,(a0)+
        and.b   (a2)+,d0
        or.b    d0,d2
        addq.l  #4,a1
        dbf     d1,.ink
        tst.b   d2
        beq.s   .next
        lea     po_buf,a0
        move.l  a0,a1
        tst.w   d5
        beq.s   .first
        move.b  #27,(a1)+                       ; the sheet from its top again
        move.b  #'<',(a1)+
.first: moveq   #1,d5
        move.b  #27,(a1)+
        move.b  #'r',(a1)+
        lea     po_c_inks,a2
        move.b  (a2,d4.l),(a1)+
        move.l  a1,d0
        sub.l   a0,d0
        bsr     po_bytes
        bsr     po_send
.next:  addq.l  #1,d4
        cmp.l   #4,d4
        blo.s   .toner
.out:   lea     po_c_ff,a0
        moveq   #1,d0
        bsr     po_bytes
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Which rows have ink (po_rows), and which inks there are (po_used: $FF)
po_look:
        movem.l d0-d3/a0-a2,-(sp)
        lea     po_used,a2
        moveq   #(PO_INKS/4),d0
.clear: clr.l   (a2)+
        dbf     d0,.clear
        lea     po_used,a2
        lea     po_rows,a1
        move.l  po_pix,a0
        move.l  po_h,d2
.row:   move.l  po_w,d3
        lsr.l   #2,d3
        clr.b   (a1)
.four:  tst.l   (a0)+
        beq.s   .none
        st      (a1)
        moveq   #0,d1
        move.b  -4(a0),d1
        st      (a2,d1.l)
        move.b  -3(a0),d1
        st      (a2,d1.l)
        move.b  -2(a0),d1
        st      (a2,d1.l)
        move.b  -1(a0),d1
        st      (a2,d1.l)
.none:  subq.l  #1,d3
        bne.s   .four
        addq.l  #1,a1
        subq.l  #1,d2
        bne.s   .row
        movem.l (sp)+,d0-d3/a0-a2
        rts

; The page's dots of the inks in po_dots: strikes of eight rows, the paper fed to each
po_send:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #0,d5                           ; D5 where the paper is
        moveq   #0,d7                           ; D7 the strike's first row
        moveq   #0,d6                           ; D6 the pass
.strike:
        bsr     .between
        lea     po_buf,a5
        lea     5(a5),a4                        ; A4 its columns, cleared
        move.l  a4,a0
        move.w  #(PO_LINE/4),d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        moveq   #0,d4                           ; D4 the row of it (0 the top: bit 7)
        moveq   #0,d3                           ; D3 any dots
.row:   move.l  d4,d0
        tst.w   po_laser
        bne.s   .step
        mulu.w  #3,d0
.step:  add.l   d7,d0
        cmp.l   po_h,d0
        bhs.s   .rowed
        lea     po_rows,a0
        tst.b   (a0,d0.l)
        beq.s   .rowed
        bsr     .dots
.rowed: addq.l  #1,d4
        cmp.l   #8,d4
        blo.s   .row
        tst.l   d3
        beq     .next
        move.l  d7,d1                           ; the paper there
        sub.l   d5,d1
        move.l  d7,d5
.feed:  tst.l   d1
        ble.s   .there
        move.l  d1,d0
        cmp.l   #240,d0
        bls.s   .some
        move.l  #240,d0
.some:  sub.l   d0,d1
        lea     po_small,a0
        move.b  #27,(a0)
        move.b  #'J',1(a0)
        tst.w   po_laser
        beq.s   .pins
        move.b  #'+',1(a0)
.pins:  move.b  d0,2(a0)
        moveq   #3,d0
        bsr     po_bytes
        bra.s   .feed
.there: lea     PO_LINE(a4),a2                  ; its columns, without the blank ones at its end
.trim:  tst.b   -(a2)
        beq.s   .trim
        addq.l  #1,a2
        move.l  a2,d0
        sub.l   a4,d0
        move.b  #27,(a5)
        move.b  #'*',1(a5)
        move.b  #3,2(a5)
        tst.w   po_laser
        beq.s   .kind
        move.b  #30,2(a5)
.kind:  move.b  d0,3(a5)
        lsr.w   #8,d0
        move.b  d0,4(a5)
        move.b  #13,(a2)+
        move.l  a2,d0
        sub.l   a5,d0
        move.l  a5,a0
        bsr     po_bytes
.next:  tst.w   po_laser
        beq.s   .passes
        addq.l  #8,d7
        bra.s   .on
.passes:
        addq.l  #1,d7                           ; three passes, a row lower each: then the next 24
        addq.l  #1,d6
        cmp.l   #3,d6
        blo.s   .on
        moveq   #0,d6
        add.l   #21,d7
.on:    cmp.l   po_h,d7
        blo     .strike
        bsr     .between
        move.l  d5,po_fed
        movem.l (sp)+,d0-d7/a0-a6
        rts
.between:
        move.l  po_hook,d0                      ; (the program's own, between them)
        beq.s   .alone
        move.l  d0,a0
        jsr     (a0)
.alone: rts
; Row D0's dots into the columns A4, the bit 7 − D4 of each; D3 set if there were any
.dots:  movem.l d0-d2/d4-d7/a0-a3,-(sp)
        moveq   #0,d6
        move.w  d0,d6                           ; D6 for every other dot: half the row, so that a line
        lsr.w   #1,d6                           ;   that slants has as many as any other
        move.l  po_pix,a0
        mulu.l  po_w,d0
        add.l   d0,a0
        lea     po_cols,a1
        lea     po_dots,a3
        move.l  #$80,d2
        lsr.l   d4,d2                           ; D2 its bit
        moveq   #0,d5                           ; D5 the pixel
.four:  tst.l   (a0)+
        beq.s   .white
        subq.l  #4,a0
        moveq   #4-1,d1
.px:    moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .no
        move.b  (a3,d0.l),d0
        beq.s   .no
        bpl.s   .dot
        move.l  d5,d0
        add.l   d6,d0
        btst    #0,d0
        beq.s   .no
.dot:   moveq   #1,d3
        moveq   #0,d0
        move.w  (a1,d5.l*2),d0
        bclr    #15,d0
        beq.s   .one
        or.b    d2,1(a4,d0.l)
.one:   or.b    d2,(a4,d0.l)
.no:    addq.l  #1,d5
        dbf     d1,.px
        bra.s   .fours
.white: addq.l  #4,d5
.fours: cmp.l   po_w,d5
        blo.s   .four
        movem.l (sp)+,d0-d2/d4-d7/a0-a3
        rts

; D0 bytes at A0 to the printer
po_bytes:
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        rts

po_end: move.l  a0,HOST+HOST_ARG0
        move.l  #po_path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .none
        lea     po_path,a0                      ; its .prn beside the PDF
.end:   tst.b   (a0)+
        bne.s   .end
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        lea     po_path,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts
.none:  moveq   #-1,d0
        rts

po_c_upright:   dc.b    27,"~",0,0,27,"@"       ; (a printout's start: how its pages are laid out)
po_c_lying:     dc.b    27,"~",1,0,27,"@"
po_c_inks:      dc.b    0,2,1,4                 ; ESC r's: black, cyan, magenta, yellow
po_c_ff:        dc.b    12
        even

        bss
        even
po_dpi:         ds.l    1
po_w:           ds.l    1
po_h:           ds.l    1
po_pix:         ds.l    1
po_fed:         ds.l    1
po_hook:        ds.l    1
po_laser:       ds.w    1
po_colour:      ds.w    1
po_cols:        ds.w    PO_LINE
po_rows:        ds.b    PO_LINE
po_dots:        ds.b    68
po_used:        ds.b    256+4
po_path:        ds.b    256
po_small:       ds.b    4
po_buf:         ds.b    PO_LINE+24
        even
        text
