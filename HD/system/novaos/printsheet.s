; Print's sheet (ROM_PRINTASK, through PrintHook): what an app asks before it prints. A window of
; NovaOS's own in the middle of the screen, as an app's alert is: the printer (a list that drops
; down of the three there are, by the names on them: pressed and let go on one, or clicked and one
; clicked), the pages (all of them, the one shown where the app says which, or from one to
; another), the copies, the paper (a laser printer has its sheets) and which way the page lies (an
; app that prints its pages itself has them as they are set up in it).
; The app waits: NovaOS only follows the pointer and draws until Print (Return) or Cancel (Esc).
; Print: the printer chosen is set (HOST_PRNPAPER: the Printer's own, a laser printer on its
; sheets, pins after it on fan-fold paper again), and the pages and copies are given to the app
; (its six bytes, where it prints them itself) or to the printer, for the printout sent next
; (HOST_PRNPAGES).
; Preview is as Print, but that the printout is only looked at (PRN_PREVIEW): the Printer shows all of it at
; once, and prints it if its Print is pressed.

PS_W            equ     444                     ; its inside
PS_H            equ     210
PS_LX           equ     16                      ; the rows' names …
PS_SX           equ     96                      ; … and what is chosen
PS_POPW         equ     232                     ; the printer: its name, and the list that drops down
PS_DROW         equ     18                      ; … a row of it
PS_PRINTERS     equ     4                       ; … and how many there are
PS_PW           equ     52                      ; All, This, From
PS_Y1           equ     16                      ; the rows
PS_Y2           equ     46
PS_Y3           equ     76
PS_Y4           equ     106                     ; (the paper)
PS_Y5           equ     136                     ; (which way the page lies)
PS_PPW          equ     70                      ; Green bar, White, Sheets
PS_LW           equ     80                      ; Portrait, Landscape
PS_ROW          equ     20
PS_BW           equ     20                      ; a number: fewer, the number, more
PS_NW           equ     28
PS_STEP         equ     ((2*PS_BW)+PS_NW)
PS_BTN_W        equ     82                      ; Print, Cancel
PS_BTN_H        equ     22
PS_BTN_X        equ     (PS_W-(2*(PS_BTN_W+8))-8)
PS_BTN_Y        equ     (PS_H-PS_BTN_H-12)
PS_COPIES       equ     99

; ROM_PRINTASK's: D1 = the pages (0: not known), D2 = the page shown (0: none), A1 = 0 or six
; bytes for the first page, the last (0: to the end) and the copies → D0 = 1 print, 0 not
nos_print:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a1,ps_answer
        and.l   #$FFFF,d1
        cmp.w   #999,d1
        bls.s   .count
        move.w  #999,d1
.count: move.w  d1,ps_count
        and.l   #$FFFF,d2
        tst.w   d1                              ; (the page shown: one of its pages)
        beq.s   .which
        cmp.w   d1,d2
        bls.s   .which
        moveq   #0,d2
.which: move.w  d2,ps_shown
        moveq   #1,d0                           ; (the printer: nothing left asked of it)
        move.l  d0,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  d0,HOST+HOST_ARG2
        move.l  #HOST_PRNPAGES,HOST+HOST_CMD
        move.l  #-1,HOST+HOST_ARG0              ; the printer as it is set
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bpl.s   .set
        moveq   #0,d0
.set:   move.l  d0,ps_cfg
        clr.w   ps_printer
        btst    #5,d0
        beq.s   .not24
        move.w  #1,ps_printer
.not24: btst    #6,d0
        beq.s   .pins
        move.w  #2,ps_printer
        btst    #5,d0                           ; (both: the colour laser printer)
        beq.s   .pins
        move.w  #3,ps_printer
.pins:  move.w  d0,d1                           ; the paper (after a laser printer's sheets: fan-fold), upright or lying
        and.w   #15,d1
        cmp.w   #2,ps_printer
        blo.s   .paper
        moveq   #0,d1
.paper: move.w  d1,ps_paper
        lsr.w   #4,d0
        and.w   #1,d0
        move.w  d0,ps_land
        clr.w   ps_preview
        clr.w   ps_pages
        move.w  #1,ps_from
        move.w  #1,ps_to
        tst.w   ps_count
        beq.s   .one
        move.w  ps_count,ps_to
.one:   move.w  #1,ps_copies
        clr.w   ps_pressed
        clr.w   ps_drop
        move.w  #1,ps_held                      ; (the mouse's button: let go first)
        moveq   #1,d7                           ; the answer (no window to be had: printed as it is)
        moveq   #ALERT_PRINT,d1
        move.w  #PS_W+2,d2
        move.w  #PS_H+TITLE_H+1,d3
        jsr     new_alert
        jsr     front
        bmi     .apply
        jsr     win_ptr
        move.l  a0,a4                           ; its window
        jsr     render_window
        st      dirty
.drain: tst.l   INP+INP_KEY                     ; (keys pressed before it: not its answer)
        bne.s   .drain
.loop:  rom     ROM_WAITVBL
        addq.l  #1,frame
        jsr     mouse_place
        jsr     power_poll                      ; (the power button: kept for the main loop)
.chars: tst.l   INP+INP_CHAR                    ; (typed: not the app's)
        bne.s   .chars
.key:   move.l  INP+INP_KEY,d0
        beq.s   .mouse
        bpl.s   .key                            ; (let go: no matter)
        and.l   #$FFFF,d0
        moveq   #1,d7
        cmp.w   #KEY_RETURN,d0
        beq     .answered
        cmp.w   #KEY_ENTER,d0
        beq     .answered
        moveq   #0,d7
        cmp.w   #KEY_ESC,d0
        bne.s   .key
        tst.w   ps_drop                         ; (Esc with the list down: the list away)
        beq     .answered
        clr.w   ps_drop
        bsr     .redraw
        bra.s   .key
.mouse: move.w  mouse_x,d5                      ; the pointer in the sheet
        sub.w   W_X(a4),d5
        subq.w  #1,d5
        ext.l   d5
        move.w  mouse_y,d6
        sub.w   W_Y(a4),d6
        sub.w   #TITLE_H,d6
        ext.l   d6
        tst.w   ps_drop                         ; the list down: its row under the pointer lit
        beq.s   .btn
        bsr     ps_row_at
        cmp.w   ps_hover,d0
        beq.s   .btn
        move.w  d0,ps_hover
        bsr     .redraw
.btn:   btst    #0,INP+INP_MOUSE_BTN+1
        beq.s   .up
        tst.w   ps_held
        bne     .shown                          ; (held: the press was before)
        move.w  #1,ps_held
        tst.w   ps_drop                         ; the list down: a row pressed is the printer, anywhere else it goes
        beq.s   .closed
        bsr     ps_row_at
        bmi.s   .away
        move.w  d0,ps_printer
.away:  clr.w   ps_drop
        bsr     .redraw
        bra     .shown
.closed:
        tst.l   d6                              ; (its close button, in the title bar: Cancel)
        bpl.s   .inside
        cmp.l   #-TITLE_H,d6
        blt     .shown
        cmp.l   #26,d5
        bhs     .shown
        moveq   #0,d7
        bra     .answered
.inside:
        bsr     ps_press
        bsr     .redraw
        bra.s   .shown
.up:    tst.w   ps_held
        beq.s   .shown
        clr.w   ps_held
        tst.w   ps_drop                         ; let go with the list down: on a row, that printer (pressed, drawn
        beq.s   .let                            ; down to it, let go); elsewhere it stays down, for a click
        bsr     ps_row_at
        bmi.s   .shown
        move.w  d0,ps_printer
        clr.w   ps_drop
        bsr     .redraw
        bra.s   .shown
.let:   move.w  ps_pressed,d4
        beq.s   .shown
        clr.w   ps_pressed
        bsr     ps_button_at                    ; let go over the button pressed: its answer
        cmp.w   d4,d0
        bne.s   .shown
        moveq   #1,d7
        cmp.w   #1,d0
        beq.s   .answered
        cmp.w   #3,d0                           ; (Preview: sent as for Print, and only looked at)
        seq     ps_preview
        beq.s   .answered
        moveq   #0,d7
        bra.s   .answered
.shown: tst.w   dirty
        beq.s   .still
        clr.w   dirty
        jsr     compose
.still: jsr     draw_pointer
        bra     .loop
.redraw:
        move.l  a4,a0
        jsr     render_window
        st      dirty
        rts
.answered:
        move.l  a3,-(sp)                        ; closed, the screen without it
        move.l  a4,a3
        jsr     win_num
        jsr     close_window
        move.l  (sp)+,a3
        clr.w   dirty
        jsr     compose
        jsr     draw_pointer
        jsr     let_go                          ; (the click was the sheet's)
.apply: tst.w   d7
        beq.s   .none
        bsr     ps_apply
        jsr     soon_busy                       ; (its pages are drawn and sent now)
.none:  move.l  calling,d0                      ; the app's canvas as it was
        beq.s   .out
        move.l  d0,a3
        jsr     app_canvas
.out:   moveq   #0,d0
        move.w  d7,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; A window that waited for its answer is away (the sheet, an app's alert): the mouse's button, still held where its
; close button was pressed, is let go before anything else, so that the press is not one on what was under it
let_go: btst    #0,INP+INP_MOUSE_BTN+1
        beq.s   .done
        rom     ROM_WAITVBL
        addq.l  #1,frame
        jsr     mouse_place
        jsr     draw_pointer
        jsr     power_poll
        bra.s   let_go
.done:  tst.w   INP+INP_MOUSE_CLICKS            ; (and not seen as a short click later)
        tst.w   INP+INP_MOUSE_PRESSED
        clr.w   buttons
        rts

; Print: the printer chosen set, the pages and copies given
ps_apply:
        movem.l d0-d3/a0,-(sp)
        move.l  ps_cfg,d0                       ; nine pins, 24, or a laser printer (the colour one: both
        move.l  d0,d1                           ; of them, PRN_COLOUR) and its sheets
        and.l   #$FFFFFF90,d1
        tst.l   ps_answer                       ; (upright or lying: an app's own pages are as they are)
        bne.s   .lies
        and.l   #$FFFFFFFF-PRN_LANDSCAPE,d1
        tst.w   ps_land
        beq.s   .lies
        or.l    #PRN_LANDSCAPE,d1
.lies:  cmp.w   #1,ps_printer
        bne.s   .not24
        or.l    #PRN_24PIN,d1
.not24: cmp.w   #2,ps_printer
        blo.s   .pins
        or.l    #PRN_LASER,d1
        cmp.w   #3,ps_printer
        bne.s   .sheets
        or.l    #PRN_24PIN,d1
.sheets:
        addq.l  #2,d1
        bra.s   .kind
.pins:  or.w    ps_paper,d1
.kind:  cmp.l   d0,d1
        beq.s   .same
        move.l  d1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
.same:  moveq   #1,d0                           ; the pages: all, the one shown, or from … to
        moveq   #0,d1
        tst.w   ps_pages
        beq.s   .ranged
        move.w  ps_shown,d0
        move.w  d0,d1
        cmp.w   #1,ps_pages
        beq.s   .ranged
        move.w  ps_from,d0
        move.w  ps_to,d1
.ranged:
        moveq   #0,d2
        move.w  ps_copies,d2
        move.l  ps_answer,d3
        beq.s   .host
        move.l  d3,a0                           ; the app prints them itself (all that it sends: once)
        move.w  d0,(a0)+
        move.w  d1,(a0)+
        move.w  d2,(a0)
        moveq   #1,d0
        moveq   #0,d1
        moveq   #1,d2
.host:  tst.b   ps_preview
        beq.s   .real
        or.l    #PRN_PREVIEW,d2
.real:  move.l  d0,HOST+HOST_ARG0               ; the printer does, of what is sent next
        move.l  d1,HOST+HOST_ARG1
        move.l  d2,HOST+HOST_ARG2
        move.l  #HOST_PRNPAGES,HOST+HOST_CMD
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Printer D0's name → A0
ps_name:
        move.l  d0,-(sp)
        lea     txt_ps_names,a0
        tst.w   d0
        beq.s   .done
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bne.s   .skip
.done:  move.l  (sp)+,d0
        rts

; The list's row at D5, D6 → D0 (0–2), or −1 (N set)
ps_row_at:
        movem.l d1-d4,-(sp)
        moveq   #PS_SX,d1
        moveq   #PS_Y1+PS_ROW+1,d2
        move.l  #PS_POPW,d3
        moveq   #PS_PRINTERS*PS_DROW,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .none
        move.l  d6,d0
        sub.l   d2,d0
        divu.w  #PS_DROW,d0
        ext.l   d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d4
        tst.w   d0
        rts

; The pages' segments → A0 their labels, D0 how many, D5 the one chosen
ps_which:
        lea     txt_ps_three,a0
        moveq   #3,d0
        moveq   #0,d5
        move.w  ps_pages,d5
        tst.w   ps_shown
        bne.s   .done
        lea     txt_ps_two,a0                   ; (no page shown: All, From)
        moveq   #2,d0
        tst.w   d5
        beq.s   .done
        moveq   #1,d5
.done:  rts

; → D1 where From's number is (To's: PS_STEP+28 on)
ps_from_x:
        move.l  d0,-(sp)
        move.l  a0,-(sp)
        move.l  d5,-(sp)
        bsr.s   ps_which
        mulu.w  #PS_PW,d0
        moveq   #PS_SX+12,d1
        add.l   d0,d1
        move.l  (sp)+,d5
        move.l  (sp)+,a0
        move.l  (sp)+,d0
        rts

; The sheet drawn, on its window A3's inside
ps_draw:
        movem.l d0-d7/a0-a2,-(sp)
        jsr     app_canvas
        lea     txt_ps_printer,a0               ; the printer
        moveq   #PS_Y1,d2
        bsr     .name
        move.w  ps_printer,d0
        bsr     ps_name
        moveq   #PS_SX,d1
        moveq   #PS_Y1,d2
        move.l  #PS_POPW,d3
        moveq   #PS_ROW,d4
        rom     ROM_GUIPOPUP
        lea     txt_ps_pages,a0                 ; the pages
        moveq   #PS_Y2,d2
        bsr     .name
        bsr     ps_which
        moveq   #PS_SX,d1
        moveq   #PS_Y2,d2
        moveq   #PS_PW,d3
        moveq   #PS_ROW,d4
        rom     ROM_GUISEGMENTS
        bsr     ps_from_x
        moveq   #PS_Y2,d2
        moveq   #0,d0
        move.w  ps_from,d0
        bsr     ps_step_draw
        add.l   #PS_STEP+8,d1
        lea     txt_ps_to,a0
        moveq   #PS_Y2+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        add.l   #20,d1
        moveq   #PS_Y2,d2
        moveq   #0,d0
        move.w  ps_to,d0
        bsr     ps_step_draw
        lea     txt_ps_copies,a0                ; the copies
        moveq   #PS_Y3,d2
        bsr     .name
        moveq   #PS_SX,d1
        moveq   #PS_Y3,d2
        moveq   #0,d0
        move.w  ps_copies,d0
        bsr     ps_step_draw
        lea     txt_ps_paper,a0                 ; the paper: a laser printer has its sheets
        moveq   #PS_Y4,d2
        bsr     .name
        cmp.w   #2,ps_printer
        blo.s   .papers
        lea     txt_ps_sheets,a0
        moveq   #PS_Y4,d2
        bsr     .fixed
        bra.s   .way
.papers:
        lea     txt_ps_papers,a0
        moveq   #PS_SX,d1
        moveq   #PS_Y4,d2
        moveq   #PS_PPW,d3
        moveq   #PS_ROW,d4
        moveq   #0,d5
        move.w  ps_paper,d5
        rom     ROM_GUISEGMENTS
.way:   lea     txt_ps_page,a0                  ; which way the page lies
        move.l  #PS_Y5,d2
        bsr     .name
        tst.l   ps_answer
        beq.s   .ways
        lea     txt_ps_asset,a0                 ; (the app's own pages: as they are set up in it)
        move.l  #PS_Y5,d2
        bsr     .fixed
        bra.s   .btns
.ways:  lea     txt_ps_ways,a0
        moveq   #PS_SX,d1
        move.l  #PS_Y5,d2
        moveq   #PS_LW,d3
        moveq   #PS_ROW,d4
        moveq   #0,d5
        move.w  ps_land,d5
        rom     ROM_GUISEGMENTS
.btns:  lea     txt_ps_preview,a0               ; Preview, at the left
        moveq   #PS_LX,d1
        move.l  #PS_BTN_Y,d2
        moveq   #PS_BTN_W,d3
        moveq   #PS_BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_ps_print,a0                 ; Print, on the accent, and Cancel
        move.l  #PS_BTN_X,d1
        move.l  #PS_BTN_Y,d2
        moveq   #PS_BTN_W,d3
        moveq   #PS_BTN_H,d4
        moveq   #1,d5
        rom     ROM_GUIBUTTON
        lea     txt_ps_cancel,a0
        add.l   #PS_BTN_W+8,d1
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        tst.w   ps_drop                         ; the printers' list, down over the rows under it
        beq.s   .nodrop
        moveq   #PS_SX,d1
        moveq   #PS_Y1+PS_ROW,d2
        move.l  #PS_POPW,d3
        moveq   #(PS_PRINTERS*PS_DROW)+2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        moveq   #0,d7
.row:   move.w  d7,d0
        bsr     ps_name
        moveq   #PS_SX+1,d1
        moveq   #0,d2
        move.w  d7,d2
        mulu.w  #PS_DROW,d2
        add.l   #PS_Y1+PS_ROW+1,d2
        move.l  #PS_POPW-2,d3
        moveq   #PS_DROW,d4
        moveq   #0,d5
        cmp.w   ps_hover,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUILISTROW
        addq.w  #1,d7
        cmp.w   #PS_PRINTERS,d7
        blo.s   .row
.nodrop:
        movem.l (sp)+,d0-d7/a0-a2
        rts
; (what a row has that is not chosen here, A0, the row at D2)
.fixed: moveq   #PS_SX,d1
        addq.l  #6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts
; (a row's name A0, the row at D2)
.name:  moveq   #PS_LX,d1
        addq.l  #6,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; A number chosen, drawn at D1, D2: fewer, the number D0, more
ps_step_draw:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  d0,d7                           ; (kept: a call's answer comes in D0)
        lea     txt_ps_minus,a0
        moveq   #PS_BW,d3
        moveq   #PS_ROW,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        add.l   #PS_BW+PS_NW,d1
        lea     txt_ps_plus,a0
        rom     ROM_GUIBUTTON
        lea     ps_buf,a1                       ; the number, in the middle between them
        move.l  d7,d0
        jsr     put_number
        clr.b   (a1)
        move.l  d1,d6
        lea     ps_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d6,d1
        sub.l   #PS_NW,d1
        moveq   #PS_NW,d3
        sub.l   d0,d3
        asr.l   #1,d3
        add.l   d3,d1
        addq.l  #6,d2
        lea     ps_buf,a0
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d7/a0-a1
        rts

; … at D1, D2 pressed at D5, D6? → D0 −1 fewer, 1 more, 0 neither (Z set)
ps_step_hit:
        movem.l d1-d4,-(sp)
        moveq   #PS_BW,d3
        moveq   #PS_ROW,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .fewer
        add.l   #PS_BW+PS_NW,d1
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .done
        moveq   #1,d0
        bra.s   .done
.fewer: moveq   #-1,d0
.done:  movem.l (sp)+,d1-d4
        tst.l   d0
        rts

; The button at D5, D6 → D0 = 1 Print, 2 Cancel, 3 Preview, 0 none
ps_button_at:
        movem.l d1-d4,-(sp)
        move.l  #PS_BTN_X,d1
        move.l  #PS_BTN_Y,d2
        moveq   #PS_BTN_W,d3
        moveq   #PS_BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .done                           ; (1: Print)
        add.l   #PS_BTN_W+8,d1
        rom     ROM_GUIHIT
        add.l   d0,d0
        bne.s   .done
        moveq   #PS_LX,d1
        rom     ROM_GUIHIT
        mulu.w  #3,d0
.done:  movem.l (sp)+,d1-d4
        rts

; A page's number D0 kept among the pages (all it could have, where they are not known)
ps_page:
        move.l  d1,-(sp)
        move.w  #999,d1
        tst.w   ps_count
        beq.s   .most
        move.w  ps_count,d1
.most:  tst.w   d0
        bgt.s   .low
        moveq   #1,d0
.low:   cmp.w   d1,d0
        bls.s   .done
        move.w  d1,d0
.done:  move.l  (sp)+,d1
        rts

; The sheet pressed at D5, D6: what is chosen changed, or its button held (ps_pressed)
ps_press:
        movem.l d0-d4/a0,-(sp)
        moveq   #PS_SX,d1                       ; the printer: its list down, the one chosen lit
        moveq   #PS_Y1,d2
        move.l  #PS_POPW,d3
        moveq   #PS_ROW,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .which
        move.w  #1,ps_drop
        move.w  ps_printer,ps_hover
        bra     .done
.which: move.l  d5,-(sp)                        ; which pages
        bsr     ps_which
        move.l  (sp)+,d5
        move.l  d0,d3
        mulu.w  #PS_PW,d3
        moveq   #PS_SX,d1
        moveq   #PS_Y2,d2
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .from
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #PS_PW,d0
        tst.w   ps_shown                        ; (no page shown: All, From)
        bne.s   .three
        add.w   d0,d0
.three: move.w  d0,ps_pages
        bra     .done
.from:  bsr     ps_from_x                       ; from: the last no earlier
        moveq   #PS_Y2,d2
        bsr     ps_step_hit
        beq.s   .to
        add.w   ps_from,d0
        bsr     ps_page
        move.w  d0,ps_from
        cmp.w   ps_to,d0
        bls.s   .ranged
        move.w  d0,ps_to
        bra.s   .ranged
.to:    add.l   #PS_STEP+28,d1                  ; to: the first no later
        bsr     ps_step_hit
        beq.s   .copies
        add.w   ps_to,d0
        bsr     ps_page
        move.w  d0,ps_to
        cmp.w   ps_from,d0
        bhs.s   .ranged
        move.w  d0,ps_from
.ranged:
        move.w  #2,ps_pages
        bra     .done
.copies:
        moveq   #PS_SX,d1                       ; the copies
        moveq   #PS_Y3,d2
        bsr     ps_step_hit
        beq.s   .paper
        add.w   ps_copies,d0
        bgt.s   .some
        moveq   #1,d0
.some:  cmp.w   #PS_COPIES,d0
        bls.s   .few
        moveq   #PS_COPIES,d0
.few:   move.w  d0,ps_copies
        bra     .done
.paper: cmp.w   #2,ps_printer                   ; the paper (pins alone have one to choose)
        bhs.s   .way
        moveq   #PS_SX,d1
        moveq   #PS_Y4,d2
        move.l  #3*PS_PPW,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .way
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #PS_PPW,d0
        move.w  d0,ps_paper
        bra.s   .done
.way:   tst.l   ps_answer                       ; which way the page lies (if the app does not see to it)
        bne.s   .btns
        moveq   #PS_SX,d1
        move.l  #PS_Y5,d2
        move.l  #2*PS_LW,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .btns
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #PS_LW,d0
        move.w  d0,ps_land
        bra.s   .done
.btns:  bsr     ps_button_at
        move.w  d0,ps_pressed
.done:  movem.l (sp)+,d0-d4/a0
        rts

txt_ps_title:   dc.b    "Print",0
txt_ps_printer: dc.b    "Printer",0
txt_ps_names:   dc.b    "Nova DMP-68 (9-pin dot matrix)",0     ; (the names on them, as the Printer shows them)
                dc.b    "Nova LQ-68 (24-pin dot matrix)",0
                dc.b    "Nova SLP-68 (laser, 300 dpi)",0
                dc.b    "Nova CLP-68 (colour laser)",0
txt_ps_pages:   dc.b    "Pages",0
txt_ps_three:   dc.b    "All",0,"This",0,"From",0,0
txt_ps_two:     dc.b    "All",0,"From",0,0
txt_ps_to:      dc.b    "to",0
txt_ps_copies:  dc.b    "Copies",0
txt_ps_paper:   dc.b    "Paper",0
txt_ps_papers:  dc.b    "Green bar",0,"White",0,"Sheets",0,0
txt_ps_sheets:  dc.b    "Its own sheets",0
txt_ps_page:    dc.b    "Page",0
txt_ps_ways:    dc.b    "Portrait",0,"Landscape",0,0
txt_ps_asset:   dc.b    "As it is laid out in the program",0
txt_ps_preview: dc.b    "Preview",0
txt_ps_print:   dc.b    "Print",0
txt_ps_cancel:  dc.b    "Cancel",0
txt_ps_minus:   dc.b    "-",0
txt_ps_plus:    dc.b    "+",0
        even
