; Controls: an app, a program NovaOS runs in a window of its own.
;
; NovaOS loads it into the window's room and calls its event routine with what happens: the
; window opened, its contents to be drawn, a press in them, a frame gone, the window closed.
; Its controls are a form, controls.form (as the form designer lays them out): the ROM draws
; them (ROM_FORMDRAW) with their values, a long for each control's id, and says which one was
; pressed (ROM_FORMHIT). It answers APP_REDRAW to be drawn again.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o controls.app controls.s

        include "nova68.i"

W               equ     240                     ; its contents' size (its form's)
H               equ     130
ID_PRESS        equ     1                       ; its controls' ids, as its form has them
ID_LOUD         equ     2
ID_CHOICE       equ     3
ID_VOLUME       equ     4
ID_COUNT        equ     5

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    0                               ; its icon: NovaOS's for apps
        dc.l    0                               ; no menu of its own
        dc.l    0                               ; nothing kept for it
        dc.l    0                               ; its window keeps its size

; D0 = what happened, D1, D2 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_OPEN,d0
        bne.s   .none
        move.l  #500,volume                     ; opened: where things start
        move.l  #1,chosen
.none:  moveq   #0,d0
        rts

; ── Its contents drawn: its form, with its values ───────────────────────────

draw:   lea     line,a1                         ; "Pressed 3 times", the count's text
        lea     txt_pressed,a0
        bsr     copy
        move.l  count,d0
        bsr     digits
        lea     txt_times,a0
        bsr     copy
        clr.b   (a1)
        move.l  #line,count_text
        lea     form,a0
        lea     values,a1
        moveq   #0,d1                           ; (no field with the cursor)
        rom     ROM_FORMDRAW
        moveq   #0,d0
        rts

; ── A press at D1, D2: the control there ────────────────────────────────────

press:  lea     form,a0
        rom     ROM_FORMHIT                     ; → its id, and in the upper word the part
        cmp.w   #ID_PRESS,d0                    ; the button: counted
        bne.s   .notbutton
        addq.l  #1,count
        bra.s   redraw
.notbutton:
        cmp.w   #ID_LOUD,d0                     ; the box: ticked, or not
        bne.s   .notcheck
        eor.l   #1,loud
        bra.s   redraw
.notcheck:
        cmp.w   #ID_CHOICE,d0                   ; a segment: chosen
        bne.s   .notseg
        swap    d0
        and.l   #$FFFF,d0
        move.l  d0,chosen
        bra.s   redraw
.notseg:
        cmp.w   #ID_VOLUME,d0                   ; the slider: its value where it was pressed
        bne.s   nothing
        swap    d0
        and.l   #$FFFF,d0
        move.l  d0,volume
redraw: moveq   #APP_REDRAW,d0
        rts
nothing:
        moveq   #0,d0
        rts

; The button held after a press: on the slider, its value follows the pointer
drag:   lea     form,a0
        rom     ROM_FORMHIT
        cmp.w   #ID_VOLUME,d0
        beq.s   press
        bra.s   nothing

; ── Text ────────────────────────────────────────────────────────────────────

; The text A0 to A1, without its zero; A1 after it
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

; D0 (0–65535 × 10) in digits to A1; A1 after them
digits: movem.l d0-d2/a2,-(sp)
        lea     digit_end,a2
        moveq   #0,d2
.div:   divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(a2)
        clr.w   d0
        swap    d0
        addq.w  #1,d2
        tst.l   d0
        bne.s   .div
        subq.w  #1,d2
.copy:  move.b  (a2)+,(a1)+
        dbf     d2,.copy
        movem.l (sp)+,d0-d2/a2
        rts

        data

title:          dc.b    "Controls",0
txt_pressed:    dc.b    "Pressed ",0
txt_times:      dc.b    " times",0
        even
form:           incbin  "controls.form"         ; its controls (the form designer's)
        even

        bss

values:                                         ; a long for each id, as its form has them:
press_text:     ds.l    1                       ; 1 the button: its text (0: the form's)
loud:           ds.l    1                       ; 2 ticked
chosen:         ds.l    1                       ; 3 the segment chosen
volume:         ds.l    1                       ; 4 the slider, 0–1000
count_text:     ds.l    1                       ; 5 the count, as text
count:          ds.l    1
line:           ds.b    40
digits_buf:     ds.b    12
digit_end:
