; Calculator: an app, a program NovaOS runs in a window of its own (see the manual's Apps).
;
; Whole numbers, + − × ÷, pressed or typed: the digits, + - * x / and =, Return for =,
; Backspace takes the last digit away, Esc or C clears. A small app to start your own from:
; its header, its event routine, drawing with the ROM's controls, presses and keys.
;
; Build:  double-click calculator.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../../sdk -o calculator.app calculator.s

        include "nova68.i"

W               equ     178                     ; its contents' size
H               equ     198
SHOW_X          equ     12                      ; the number shown
SHOW_Y          equ     12
SHOW_W          equ     154
SHOW_H          equ     30
KEYS_X          equ     12                      ; the buttons: 4 × 4 …
KEYS_Y          equ     56
BUTTON_W        equ     34                      ; … each this large …
BUTTON_H        equ     28
STEP_X          equ     40                      ; … this far apart
STEP_Y          equ     34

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
        sub.l   a0,a0                           ; opened: the theme's colours, and 0
        rom     ROM_GUITHEME
        move.l  d0,theme
        bsr     clear
.none:  moveq   #0,d0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   lea     empty,a0                        ; the number, at the right of a field
        moveq   #SHOW_X,d1
        moveq   #SHOW_Y,d2
        move.l  #SHOW_W,d3
        moveq   #SHOW_H,d4
        moveq   #-1,d5
        rom     ROM_GUIFIELD
        bsr     shown                           ; → A0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  #SHOW_X+SHOW_W-8,d1
        sub.l   d0,d1
        moveq   #SHOW_Y+10,d2
        move.l  theme,a1
        moveq   #0,d3
        move.b  TH_TEXT(a1),d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT

        moveq   #0,d7                           ; the buttons
.button:
        move.l  d7,d0
        bsr     place                           ; → D1, D2
        moveq   #BUTTON_W,d3
        moveq   #BUTTON_H,d4
        lea     labels,a0
        move.l  d7,d0
        add.l   d0,d0
        add.l   d0,a0
        moveq   #0,d5
        cmp.b   #'=',(a0)                       ; = on the accent
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUIBUTTON
        addq.l  #1,d7
        cmp.l   #16,d7
        blo.s   .button
        moveq   #0,d0
        rts

; Button D0 (0–15) → D1, D2: its top left
place:  move.l  d0,d1
        and.l   #3,d1
        mulu.w  #STEP_X,d1
        add.l   #KEYS_X,d1
        move.l  d0,d2
        lsr.l   #2,d2
        mulu.w  #STEP_Y,d2
        add.l   #KEYS_Y,d2
        rts

; ── Pressed, and typed ──────────────────────────────────────────────────────

press:  move.l  d1,d5                           ; the button there, if one is
        move.l  d2,d6
        moveq   #0,d7
.find:  move.l  d7,d0
        bsr     place
        moveq   #BUTTON_W,d3
        moveq   #BUTTON_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        addq.l  #1,d7
        cmp.l   #16,d7
        blo.s   .find
        moveq   #0,d0
        rts
.hit:   lea     actions,a0
        moveq   #0,d1
        move.b  (a0,d7.l),d1
        bra     act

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
empty:      dc.b    0
txt_error:  dc.b    "Error",0
labels:     dc.b    "7",0,"8",0,"9",0,"/",0
            dc.b    "4",0,"5",0,"6",0,"x",0
            dc.b    "1",0,"2",0,"3",0,"-",0
            dc.b    "C",0,"0",0,"=",0,"+",0
actions:    dc.b    "789/456*123-C0=+"
            even

        bss

theme:      ds.l    1                           ; the theme's colours
value:      ds.l    1                           ; the number shown
sum:        ds.l    1                           ; the one before it
op:         ds.l    1                           ; what is done with them: + - * /, or 0
fresh:      ds.l    1                           ; a digit starts a new number
error:      ds.l    1                           ; ÷ 0
number:     ds.b    16
number_end:
