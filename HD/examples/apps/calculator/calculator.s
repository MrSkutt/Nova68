; Calculator: an app, a program NovaOS runs in a window of its own (see the manual's Apps).
;
; Whole numbers, + − × ÷, pressed or typed: the digits, + - * x / and =, Return for =,
; Backspace takes the last digit away, Esc or C clears. A small app to start your own from:
; its header, its event routine, its form (calculator.form, as the form designer lays it out:
; the ROM draws it and says which button was pressed), presses and keys.
;
; Build:  double-click calculator.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../../sdk -o calculator.app calculator.s

        include "nova68.i"

W               equ     178                     ; its contents' size (its form's)
H               equ     198
        include "calculator_form.i"             ; its controls' ids: the buttons 1–16, ID_SHOWN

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
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        bne.s   .none
        bsr     clear                           ; opened: 0
.none:  moveq   #0,d0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   bsr     shown                           ; the number, as the label's text
        move.l  a0,values+((ID_SHOWN-1)*4)
        lea     form,a0
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        moveq   #0,d0
        rts

; ── Pressed, and typed ──────────────────────────────────────────────────────

press:  lea     form,a0                         ; the button there, if one is
        rom     ROM_FORMHIT
        tst.w   d0
        beq.s   .none
        cmp.w   #16,d0
        bhi.s   .none
        lea     actions-1,a0                    ; (its id from 1)
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        bra     act
.none:  moveq   #0,d0
        rts

key:    tst.l   d1                              ; a character: as its button
        bne     act
        cmp.l   #KEY_RETURN,d2                  ; a key: Return or Enter is =, Backspace
        beq.s   .equals                         ; takes a digit away, Esc clears
        cmp.l   #KEY_ENTER,d2
        beq.s   .equals
        cmp.l   #KEY_ESC,d2
        beq.s   .clear
        cmp.l   #KEY_BACKSPACE,d2
        bne.s   .none
        tst.l   fresh
        bne.s   .none
        move.l  value,d0
        divs.l  #10,d0
        move.l  d0,value
        bra.s   .redraw
.equals:
        moveq   #'=',d1
        bra.s   act
.clear: moveq   #'C',d1
        bra.s   act
.none:  moveq   #0,d0
        rts
.redraw:
        moveq   #APP_REDRAW,d0
        rts

; The character D1 done: a digit, + - * x /, =, C → D0 = the answer
act:    cmp.l   #'0',d1
        blo.s   .notdigit
        cmp.l   #'9',d1
        bhi.s   .notdigit
        sub.l   #'0',d1
        tst.l   fresh                           ; a digit: a new number, or one more
        beq.s   .more
        clr.l   fresh
        clr.l   error
        move.l  d1,value
        bra     .redraw
.more:  move.l  value,d0
        cmp.l   #99999999,d0                    ; (nine digits at most)
        bgt     .redraw
        cmp.l   #-99999999,d0
        blt     .redraw
        muls.l  #10,d0
        tst.l   d0
        bpl.s   .plus
        neg.l   d1
.plus:  add.l   d1,d0
        move.l  d0,value
        bra     .redraw
.notdigit:
        cmp.b   #'x',d1                         ; × as *
        bne.s   .notx
        moveq   #'*',d1
.notx:  cmp.b   #'c',d1
        beq.s   .clear
        cmp.b   #'C',d1
        beq.s   .clear
        cmp.b   #'=',d1
        beq.s   .equals
        cmp.b   #'+',d1
        beq.s   .op
        cmp.b   #'-',d1
        beq.s   .op
        cmp.b   #'*',d1
        beq.s   .op
        cmp.b   #'/',d1
        beq.s   .op
        moveq   #0,d0
        rts
.clear: bsr     clear
        bra.s   .redraw
.op:    tst.l   op                              ; + − × ÷: the one before done first
        beq.s   .first
        tst.l   fresh
        bne.s   .first
        bsr     work
        bra.s   .then
.first: move.l  value,sum
.then:  move.l  d1,op
        move.l  #1,fresh
        bra.s   .redraw
.equals:
        tst.l   op
        beq.s   .redraw
        bsr     work
        clr.l   op
        move.l  #1,fresh
.redraw:
        moveq   #APP_REDRAW,d0
        rts

; sum (op) value → sum and value; ÷ 0 an error
work:   move.l  sum,d0
        move.l  value,d2
        move.l  op,d3
        cmp.b   #'+',d3
        bne.s   .notadd
        add.l   d2,d0
        bra.s   .done
.notadd:
        cmp.b   #'-',d3
        bne.s   .notsub
        sub.l   d2,d0
        bra.s   .done
.notsub:
        cmp.b   #'*',d3
        bne.s   .div
        muls.l  d2,d0
        bra.s   .done
.div:   tst.l   d2
        bne.s   .divide
        move.l  #1,error
        moveq   #0,d0
        bra.s   .done
.divide:
        divs.l  d2,d0
.done:  move.l  d0,sum
        move.l  d0,value
        rts

clear:  clr.l   value
        clr.l   sum
        clr.l   op
        clr.l   error
        move.l  #1,fresh
        rts

; → A0: the number shown (or Error), as text
shown:  lea     txt_error,a0
        tst.l   error
        bne.s   .done
        lea     number_end,a0
        clr.b   -(a0)
        move.l  value,d0
        move.l  d0,d2                           ; (its sign)
        bpl.s   .digit
        neg.l   d0
.digit: move.l  d0,d1                           ; the digits from the last
        divu.l  #10,d0
        move.l  d0,d3
        mulu.l  #10,d3
        sub.l   d3,d1
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        tst.l   d2
        bpl.s   .done
        move.b  #'-',-(a0)
.done:  rts

        data

title:      dc.b    "Calculator",0
txt_error:  dc.b    "Error",0
actions:    dc.b    "789/456*123-C0=+"          ; the buttons' ids 1–16: what each does
            even
form:       incbin  "calculator.form"           ; its controls (the form designer's)
            even

        bss

values:     ds.l    ID_SHOWN                    ; a long for each id: 17 the number's text
value:      ds.l    1                           ; the number shown
sum:        ds.l    1                           ; the one before it
op:         ds.l    1                           ; what is done with them: + - * /, or 0
fresh:      ds.l    1                           ; a digit starts a new number
error:      ds.l    1                           ; ÷ 0
number:     ds.b    16
number_end:
