; Calculator: an app, a program NovaOS runs in a window of its own (see the manual's Apps).
;
; A calculator to use: decimal numbers (the FPU's doubles, twelve digits shown, powers of ten for
; the very large and small), + − × ÷ with = (again: the same once more), %, √, x², 1/x, +/−, a
; memory (MC, MR, M+, M−), C clears all, CE the number typed, <- its last digit. Pressed, or typed:
; the digits, . or , + - * x / % =, Return for =, Backspace takes a digit away, Esc clears, Delete
; clears the number; Cmd+C copies the number shown, Cmd+V pastes one (NovaOS's Edit menu too).
;
; Its menu's Programmer (Cmd+2; Basic, Cmd+1, is the one above) is a calculator for who writes
; programs: whole numbers of 8, 16 or 32 bits, read in hex, decimal and binary at once (the lines
; HEX, DEC, BIN) and typed in the one of them that is pressed; AND, OR, XOR, NOT, shifts (x << y),
; rotations a bit at a time in the size chosen, MOD, and + − × ÷ on whole numbers. Typed: the
; digits (a–f in hex), + - * x / % & | ^ ~ < > =. Cmd+C copies it as an assembler reads it ($FF,
; %1010, 255), Cmd+V takes such a one. No higher than the basic one: the smallest screen has
; room for no more. Which of the two it is, with the base and the size, is what it is when opened
; again (/system/calculator.cfg).
;
; Its window is its form, calculator.form (the form designer's): the ROM draws it with its values
; (the number, what waits above it) and says which button was pressed; calculator_form.i names
; the buttons' ids.
;
; NovaOS's calculator, in system/apps: a double-click on it, or on it in the Dock (drag it there).
;
; Build:  double-click calculator.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../sdk -o calculator.app calculator.s

        include "nova68.i"
        include "calculator_form.i"             ; its controls' ids: ID_KEY7 … ID_SHOWN

W               equ     210                     ; its contents' size (its form's)
H               equ     270
DIGITS          equ     12                      ; the digits shown, at most
ENTRY_MAX       equ     DIGITS+3                ; a number typed: its digits, a point and a sign

; The programmer's: its contents' size, and where things are
PW              equ     306
PH              equ     267
P_PAD           equ     12
DISP_Y          equ     10                      ; the number, and what waits above it
DISP_W          equ     (PW-(2*P_PAD))
DISP_H          equ     40
READ_Y          equ     56                      ; HEX, DEC, BIN: a line each, pressed to type in it
READ_STEP       equ     12
READ_LABEL      equ     26                      ; (its name's place)
READ_X          equ     (P_PAD+READ_LABEL+8)
BITS_Y          equ     54                      ; 8, 16, 32: at the right of HEX and DEC
BITS_H          equ     20
BITS_W          equ     30
BITS_X          equ     (PW-P_PAD-(3*BITS_W))
KEYS_Y          equ     96                      ; six rows of six keys, as wide and as far apart as the
PKEY_W          equ     42                      ; basic one's
PKEY_H          equ     24
PKEY_STEP_X     equ     48
PKEY_STEP_Y     equ     27
K_MODE          equ     0                       ; what it is (kind): 1 the programmer's …
K_BASE          equ     1                       ; … 0 hex, 1 decimal, 2 binary …
K_BITS          equ     2                       ; … 0 32 bits, 1 16, 2 8
M_BASIC         equ     1                       ; its menu
M_PROG          equ     2
KEY_1           equ     $1E
KEY_2           equ     $1F

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    icon_pic                        ; its icon (make_assets.py draws it)
        dc.l    menu                            ; its menu: Basic, Programmer
        dc.l    0                               ; nothing kept with its window (what it is: its own file)
        dc.l    APPK_TOOLS                               ; its window keeps its size

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_MENU,d0
        beq     chosen
        cmp.l   #EV_OPEN,d0
        bne.s   none
        bsr     clear                           ; opened: 0, and what it was when last used
        bsr     p_clear
        bsr     read_kind
        bsr     p_size
        bsr     tick
        tst.b   kind+K_MODE                     ; (the programmer's: its size)
        bne     resize
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Its menu: Basic or Programmer (D1)
chosen: subq.l  #M_BASIC,d1
; D1 = 0 the basic one, 1 the programmer's: the number shown goes with it, whole in the programmer's
set_mode:
        cmp.l   #1,d1
        bhi     none
        cmp.b   kind+K_MODE,d1
        beq     none
        tst.b   d1
        beq.s   .basic
        tst.w   error
        bne.s   .zero
        bsr     current                         ; → FP0
        fintrz.x fp0,fp0
        fcmp.d  #4294967296.0,fp0               ; (what 32 bits hold, with a sign or without)
        fbge    .zero
        fcmp.d  #-2147483648.0,fp0
        fblt    .zero
        fcmp.d  #2147483648.0,fp0
        fblt    .whole
        fsub.d  #4294967296.0,fp0
.whole: fmove.l fp0,d0
        bra.s   .have
.zero:  moveq   #0,d0
.have:  move.b  d1,kind+K_MODE
        bsr     p_clear
        bsr     p_size
        and.l   mask,d0
        move.l  d0,pv
        bra.s   .set
.basic: move.b  d1,kind+K_MODE
        move.l  pv,d0
        bsr     clear
        fmove.l d0,fp0
        tst.l   d0
        bpl.s   .pos
        fadd.d  #4294967296.0,fp0               ; (without a sign)
.pos:   fmove.d fp0,value
.set:   bsr     tick
        bsr     save_kind
resize: move.l  #(W<<16)|H,a1                   ; its window the size of the one it is
        tst.b   kind+K_MODE
        beq.s   .ask
        move.l  #(PW<<16)|PH,a1
.ask:   move.l  #APP_RESIZE|APP_REDRAW,d0
        rts

; What it is (the kind, the base, the size) is kept in a file of its own, a digit each, and is what
; it is when opened again
save_kind:
        movem.l d0-d2/a0-a1,-(sp)
        lea     kind,a0
        lea     line,a1
        moveq   #2,d0
.digit: move.b  (a0)+,d1
        add.b   #'0',d1
        move.b  d1,(a1)+
        dbf     d0,.digit
        lea     txt_cfg,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done                           ; (not kept: no harm)
        move.l  d0,d1
        lea     line,a0
        moveq   #3,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; … read (none, or not as it writes it: the basic one, hex, 32 bits)
read_kind:
        movem.l d0-d1/a0-a1,-(sp)
        clr.l   kind
        lea     txt_cfg,a0
        lea     line,a1
        moveq   #3,d1
        rom     ROM_LOAD
        cmp.l   #3,d0
        bne.s   .done
        lea     line,a0
        move.b  (a0)+,d0
        sub.b   #'0',d0
        cmp.b   #1,d0
        bhi.s   .done
        move.b  (a0)+,d1
        sub.b   #'0',d1
        cmp.b   #2,d1
        bhi.s   .done
        move.b  (a0)+,d1
        sub.b   #'0',d1
        cmp.b   #2,d1
        bhi.s   .done
        lea     line,a0
        lea     kind,a1
        moveq   #2,d1
.digit: move.b  (a0)+,d0
        sub.b   #'0',d0
        move.b  d0,(a1)+
        dbf     d1,.digit
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The menu's tick: before the one it is
tick:   and.w   #$FFFF-MENU_CHECKED,mi_basic
        and.w   #$FFFF-MENU_CHECKED,mi_prog
        tst.b   kind+K_MODE
        bne.s   .prog
        or.w    #MENU_CHECKED,mi_basic
        rts
.prog:  or.w    #MENU_CHECKED,mi_prog
        rts

; ── Drawn: its form, the number and what waits as its labels' texts ─────────

draw:   tst.b   kind+K_MODE
        bne     p_draw
        bsr     show
        move.l  #shown,values+((ID_SHOWN-1)*4)
        move.l  #pending,values+((ID_PENDING-1)*4)
        lea     form,a0
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        bra     none

; The number shown (an error, the number typed, or its value) into shown; what waits into pending
show:   lea     shown,a1
        tst.w   error
        beq.s   .ok
        lea     txt_error,a0
        bsr     copy
        bra.s   .pending
.ok:    tst.w   entering
        beq.s   .value
        lea     entry,a0
        bsr     copy
        bra.s   .pending
.value: fmove.d value,fp0
        bsr     format
.pending:
        lea     pending,a1                      ; "M  12 +": the memory, and what waits
        clr.b   (a1)
        tst.w   has_mem
        beq.s   .nomem
        move.b  #'M',(a1)+
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        clr.b   (a1)
.nomem: move.w  op,d0
        beq.s   .done
        tst.w   error
        bne.s   .done
        fmove.d acc,fp0
        bsr     format
        move.b  #' ',(a1)+
        cmp.b   #'*',d0
        bne.s   .opchar
        moveq   #'x',d0
.opchar:
        move.b  d0,(a1)+
        clr.b   (a1)
.done:  rts

; ── Pressed, and typed ──────────────────────────────────────────────────────

press:  tst.b   kind+K_MODE
        bne     p_press
        lea     form,a0                         ; the button there, if one is
        rom     ROM_FORMHIT
        tst.w   d0
        beq     none
        cmp.w   #ID_EQUALS,d0
        bhi     none
        lea     actions-1,a0                    ; (its id from 1)
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        bra     act

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    btst    #3,d3                           ; Cmd: C copies, V pastes, 1 and 2 its two kinds
        beq.s   .plain
        tst.l   d1
        bne     none
        moveq   #0,d1
        cmp.l   #KEY_1,d2
        beq     set_mode
        moveq   #1,d1
        cmp.l   #KEY_2,d2
        beq     set_mode
        tst.b   kind+K_MODE
        bne.s   .pcmd
        cmp.l   #KEY_C,d2
        beq     copy_number
        cmp.l   #KEY_V,d2
        beq     paste_number
        bra     none
.pcmd:  cmp.l   #KEY_C,d2
        beq     p_copy
        cmp.l   #KEY_V,d2
        beq     p_paste
        bra     none
.plain: tst.b   kind+K_MODE
        bne     p_key
        tst.l   d1
        beq.s   .key
        cmp.l   #',',d1                         ; a character: as its button (, as .)
        bne.s   .notcomma
        moveq   #'.',d1
.notcomma:
        cmp.l   #'x',d1                         ; (x or X: ×)
        beq.s   .times
        cmp.l   #'X',d1
        bne.s   .typed
.times: moveq   #'*',d1
.typed: lea     typable,a0                      ; only those a button has
.find:  move.b  (a0)+,d0
        beq     none
        cmp.b   d0,d1
        bne.s   .find
        bra     act
.key:   moveq   #'=',d1                         ; a key: Return or Enter =, Backspace <-, Esc C,
        cmp.l   #KEY_RETURN,d2                  ; Delete CE
        beq     act
        cmp.l   #KEY_ENTER,d2
        beq     act
        moveq   #'B',d1
        cmp.l   #KEY_BACKSPACE,d2
        beq     act
        moveq   #'C',d1
        cmp.l   #KEY_ESC,d2
        beq     act
        moveq   #'E',d1
        cmp.l   #KEY_DELETE,d2
        beq     act
        bra     none

; The action D1 done (as actions names them) → D0 = the answer
act:    tst.w   error                           ; after an error: cleared first
        beq.s   .go
        bsr     clear
        cmp.b   #'C',d1
        beq     redraw
.go:    cmp.b   #'0',d1
        blo.s   .notdigit
        cmp.b   #'9',d1
        bls     digit
.notdigit:
        lea     handlers,a0
.find:  move.b  (a0)+,d0
        beq     none
        cmp.b   d0,d1
        beq.s   .found
        addq.l  #1,a0
        bra.s   .find
.found: moveq   #0,d0
        move.b  (a0),d0
        add.w   d0,d0
        add.w   d0,d0
        lea     routines,a0
        move.l  (a0,d0.w),a0
        jsr     (a0)
        bra     redraw

; ── Typing a number ─────────────────────────────────────────────────────────

; A digit (D1): a new number, or one more digit (twelve at most; a lone 0 replaced)
digit:  tst.w   entering
        bne.s   .more
        bsr     new_entry
.more:  lea     entry,a0
        cmp.b   #'-',(a0)
        bne.s   .unsigned
        addq.l  #1,a0
.unsigned:
        cmp.b   #'0',(a0)                       ; "0" alone: the digit instead
        bne.s   .count
        tst.b   1(a0)
        bne.s   .count
        move.b  d1,(a0)
        bra     redraw
.count: bsr     entry_digits                    ; → D0
        cmp.w   #DIGITS,d0
        bhs     redraw
        bsr     entry_end                       ; → A1
        move.b  d1,(a1)+
        clr.b   (a1)
        bra     redraw

; . : a point, once
point:  tst.w   entering
        bne.s   .more
        bsr     new_entry
.more:  lea     entry,a0
.find:  move.b  (a0)+,d0
        beq.s   .add
        cmp.b   #'.',d0
        beq.s   .done
        bra.s   .find
.add:   bsr     entry_end
        move.b  #'.',(a1)+
        clr.b   (a1)
.done:  rts

; A new number typed: "0"
new_entry:
        move.w  #$3000,entry                    ; ("0" and its end)
        move.w  #1,entering
        rts

; → D0: the digits of the number typed
entry_digits:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        lea     entry,a0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        cmp.b   #'0',d1
        blo.s   .byte
        cmp.b   #'9',d1
        bhi.s   .byte
        addq.w  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; → A1: the end (the 0) of the number typed
entry_end:
        lea     entry,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        rts

; <- : the last digit of the number typed out ("0" when none is left)
back:   tst.w   entering
        beq.s   .done
        bsr     entry_end
        cmp.l   #entry,a1
        beq.s   .zero
        clr.b   -(a1)
        tst.b   entry
        beq.s   .zero
        cmp.w   #$2D00,entry                    ; ("-" alone)
        bne.s   .done
.zero:  bsr     new_entry
.done:  rts

; CE: the number typed 0, what waits kept
clear_entry:
        bra.s   new_entry

; C: all cleared, but the memory
clear:  fmove.l #0,fp0
        fmove.d fp0,value
        fmove.d fp0,acc
        clr.w   op
        clr.w   last_op
        clr.w   entering
        clr.w   error
        rts

; +/− : the number's sign changed: the number typed's, or the one shown
negate: tst.w   entering
        beq.s   .value
        lea     entry,a0
        cmp.b   #'-',(a0)
        beq.s   .unsign
        cmp.w   #$3000,(a0)                     ; ("0" alone: no sign)
        beq.s   .done
        bsr     entry_end                       ; a - in front: all moved on by one
.right: move.b  -1(a1),(a1)
        subq.l  #1,a1
        cmp.l   #entry,a1
        bne.s   .right
        move.b  #'-',(a1)
        move.l  a1,a0
.find:  tst.b   (a0)+
        bne.s   .find
        clr.b   (a0)
        rts
.unsign:
        move.b  1(a0),(a0)+                     ; the - out: all moved back by one
        bne.s   .unsign
.done:  rts
.value: fmove.d value,fp0
        fneg.x  fp0,fp0
        bra     set_x

; ── Working ─────────────────────────────────────────────────────────────────

; → FP0: the number in hand: the one typed, or the one shown
current:
        tst.w   entering
        bne     parse
        fmove.d value,fp0
        rts

; + − × ÷ (D1): what waits done with the number in hand, then this one waits
operator:
        tst.w   op
        beq.s   .first
        tst.w   entering                        ; pressed again at once: only the operation changes
        beq.s   .set
        bsr     current
        move.w  op,d0
        bsr     apply                           ; → FP0
        bne.s   .done
        fmove.d fp0,acc
        bsr     set_x
        bra.s   .set
.first: bsr     current
        fmove.d fp0,acc
        bsr     set_x
.set:   move.w  d1,op
        clr.w   entering
        clr.w   last_op
.done:  rts

; = : what waits done; again: the last operation once more
equals: move.w  op,d0
        beq.s   .again
        bsr     current
        fmove.d fp0,last
        move.w  d0,last_op
        bsr     apply
        bne.s   .done
        clr.w   op
        bra     set_x
.again: move.w  last_op,d0
        beq.s   .typed
        bsr     current
        fmove.d fp0,acc
        fmove.d last,fp0
        bsr     apply
        bne.s   .done
        bra     set_x
.typed: tst.w   entering                        ; nothing waits: the number typed, as it is
        beq.s   .done
        bsr     parse
        bra     set_x
.done:  rts

; acc (operation D0) FP0 → FP0, Z set; ÷ 0, or too large: an error, Z clear
apply:  fmove.d acc,fp1
        cmp.b   #'+',d0
        bne.s   .notadd
        fadd.x  fp0,fp1
        bra.s   .done
.notadd:
        cmp.b   #'-',d0
        bne.s   .notsub
        fsub.x  fp0,fp1
        bra.s   .done
.notsub:
        cmp.b   #'*',d0
        bne.s   .div
        fmul.x  fp0,fp1
        bra.s   .done
.div:   ftst.x  fp0
        fbeq    fail
        fdiv.x  fp0,fp1
.done:  fmove.x fp1,fp0
        bra     check

; % : percent of what waits (+ −: of the number it adds to), else a hundredth
percent:
        bsr     current
        fdiv.l  #100,fp0
        move.w  op,d0
        cmp.b   #'+',d0
        beq.s   .of
        cmp.b   #'-',d0
        bne     set_x
.of:    fmul.d  acc,fp0
        bra     set_x

; √
root:   bsr     current
        ftst.x  fp0
        fblt    fail
        fsqrt.x fp0,fp0
        bra     set_x

; x²
square: bsr     current
        fmul.x  fp0,fp0
        bsr     check
        bne.s   .done
        bra     set_x
.done:  rts

; 1/x
inverse:
        bsr     current
        ftst.x  fp0
        fbeq    fail
        fmove.l #1,fp1
        fdiv.x  fp0,fp1
        fmove.x fp1,fp0
        bra     set_x

; The memory: MC, MR, M+, M−
mem_clear:
        fmove.l #0,fp0
        fmove.d fp0,mem
        clr.w   has_mem
        rts
mem_read:
        fmove.d mem,fp0
        bra     set_x
mem_plus:
        bsr     current
        fmove.x fp0,fp1
        fadd.d  mem,fp0
        bra.s   mem_put
mem_minus:
        bsr     current
        fmove.x fp0,fp1
        fneg.x  fp0,fp0
        fadd.d  mem,fp0
mem_put:
        fmove.d fp0,mem                         ; (the number in hand shown, as it is)
        ftst.x  fp0
        fsne    d0
        and.w   #1,d0
        move.w  d0,has_mem
        fmove.x fp1,fp0
        bra     set_x

; FP0 shown (no longer typed: value), unless it is too large: an error
set_x:  bsr     check
        bne.s   .done
        fmove.d fp0,value
        clr.w   entering
.done:  rts

; Z set if FP0 is a number that can be shown (one too small to be: 0); else an error, Z clear
check:  fmove.x fp0,fp1
        fabs.x  fp1,fp1
        fcmp.d  #1.0e99,fp1
        fbge    fail
        fbun    fail
        fcmp.d  #1.0e-99,fp1
        fbge    .shown
        fmove.l #0,fp0
.shown: cmp.w   d0,d0
        rts

; An error: ÷ 0, √ of less than 0, too large; cleared by the next press (Z clear)
fail:   move.w  #1,error
        clr.w   op
        clr.w   last_op
        clr.w   entering
        moveq   #1,d0
        rts

; ── Numbers as text ─────────────────────────────────────────────────────────

; The number typed (entry) → FP0
parse:  movem.l d0-d3/a0,-(sp)
        lea     entry,a0
        fmove.l #0,fp0
        moveq   #0,d2                           ; its decimals
        moveq   #0,d3                           ; past the point
        moveq   #0,d1
.byte:  move.b  (a0)+,d1
        beq.s   .end
        cmp.b   #'.',d1
        bne.s   .digit
        moveq   #1,d3
        bra.s   .byte
.digit: sub.b   #'0',d1
        bcs.s   .byte
        cmp.b   #9,d1
        bhi.s   .byte
        fmul.l  #10,fp0
        fadd.l  d1,fp0
        add.l   d3,d2
        bra.s   .byte
.end:   tst.l   d2
        beq.s   .whole
        fmove.l d2,fp1
        ftentox.x fp1,fp1
        fdiv.x  fp1,fp0
.whole: cmp.b   #'-',entry
        bne.s   .done
        fneg.x  fp0,fp0
.done:  movem.l (sp)+,d0-d3/a0
        rts

; FP0 as text at A1 (twelve digits at most, powers of ten for the very large and small), A1 at its 0
format: movem.l d0-d6/a0,-(sp)
        fmove.x fp2,-(sp)
        fmove.x fp3,-(sp)
        fmove.x fp0,fp2
        ftst.x  fp2
        fbne    .notzero
        move.b  #'0',(a1)+
        bra     .made
.notzero:
        fboge   .positive
        move.b  #'-',(a1)+
        fneg.x  fp2,fp2
.positive:
        flog10.x fp2,fp1                        ; e = floor(log10 v), m = round(v · 10^(11 − e))
        fintrz.x fp1,fp0
        fcmp.x  fp0,fp1
        fbge    .eok
        fsub.l  #1,fp0
.eok:   fmove.l fp0,d4
        moveq   #DIGITS-1,d0
        sub.l   d4,d0
        fmove.l d0,fp1
        ftentox.x fp1,fp1
        fmul.x  fp2,fp1
        fint.x  fp1,fp3
        fcmp.d  #1.0e12,fp3
        fblt    .mlow
        addq.l  #1,d4                           ; rounded up to 10^12
        fdiv.l  #10,fp3
        fint.x  fp3,fp3
        bra.s   .mok
.mlow:  fcmp.d  #1.0e11,fp3
        fbge    .mok
        subq.l  #1,d4
        fmul.l  #10,fp3
.mok:   lea     num_digits+DIGITS,a0            ; its twelve digits, the last first
        moveq   #DIGITS-1,d1
.dig:   fmove.x fp3,fp1
        fdiv.l  #10,fp1
        fintrz.x fp1,fp1
        fmove.x fp1,fp0
        fmul.l  #10,fp0
        fsub.x  fp0,fp3
        fmove.l fp3,d2
        add.b   #'0',d2
        move.b  d2,-(a0)
        fmove.x fp1,fp3
        dbf     d1,.dig
        moveq   #DIGITS,d6                      ; D6: those that count (no 0s at the end)
        lea     num_digits,a0
.trim:  cmp.b   #'0',-1(a0,d6.w)
        bne.s   .trimmed
        subq.w  #1,d6
        bra.s   .trim
.trimmed:
        lea     num_digits,a0
        cmp.l   #DIGITS,d4                      ; 10^12 and more, or less than 10^-6: 1.5E+20
        bge.s   .sci
        cmp.l   #-6,d4
        blt.s   .sci
        tst.l   d4
        bmi.s   .small
        move.l  d4,d0                           ; 1 ≤ v: e + 1 digits before the point
.ip:    move.b  (a0)+,(a1)+
        subq.w  #1,d6
        dbf     d0,.ip
        tst.w   d6
        ble.s   .made
        move.b  #'.',(a1)+
        subq.w  #1,d6
.fp:    move.b  (a0)+,(a1)+
        dbf     d6,.fp
        bra.s   .made
.small: move.b  #'0',(a1)+                      ; v < 1: 0.000ddd
        move.b  #'.',(a1)+
        move.l  d4,d0
        not.l   d0
        bra.s   .zt
.zl:    move.b  #'0',(a1)+
.zt:    dbf     d0,.zl
        subq.w  #1,d6
.sl:    move.b  (a0)+,(a1)+
        dbf     d6,.sl
        bra.s   .made
.sci:   move.b  (a0)+,(a1)+                     ; d.dddE+xx
        subq.w  #1,d6
        ble.s   .exp
        move.b  #'.',(a1)+
        subq.w  #1,d6
.sc:    move.b  (a0)+,(a1)+
        dbf     d6,.sc
.exp:   move.b  #'E',(a1)+
        move.b  #'+',(a1)+
        move.l  d4,d0
        bpl.s   .ep
        move.b  #'-',-1(a1)
        neg.l   d0
.ep:    divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
.made:  clr.b   (a1)
        fmove.x (sp)+,fp3
        fmove.x (sp)+,fp2
        movem.l (sp)+,d0-d6/a0
        rts

; Cmd+C: the number shown onto the clipboard
copy_number:
        bsr     show
        lea     shown,a0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq.s   .put
        addq.l  #1,d0
        bra.s   .len
.put:   move.l  #shown,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bra     none

; Cmd+V: a number from the clipboard, typed (its sign, digits and first point or comma; twelve digits)
paste_number:
        move.l  #clip,HOST+HOST_ARG0
        move.l  #63,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     none
        cmp.l   #63,d0
        bls.s   .cut
        moveq   #63,d0
.cut:   lea     clip,a0
        clr.b   (a0,d0.l)
        tst.w   error
        beq.s   .ok
        bsr     clear
.ok:    lea     entry,a1
        moveq   #0,d2                           ; its digits
        moveq   #0,d3                           ; a point taken
.byte:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'-',d0
        bne.s   .notminus
        cmp.l   #entry,a1
        bne.s   .byte
        move.b  d0,(a1)+
        bra.s   .byte
.notminus:
        cmp.b   #',',d0
        beq.s   .point
        cmp.b   #'.',d0
        bne.s   .notpoint
.point: tst.w   d3
        bne.s   .byte
        moveq   #1,d3
        move.b  #'.',(a1)+
        bra.s   .byte
.notpoint:
        cmp.b   #'0',d0
        blo.s   .byte
        cmp.b   #'9',d0
        bhi.s   .byte
        cmp.w   #DIGITS,d2
        bhs.s   .byte
        move.b  d0,(a1)+
        addq.w  #1,d2
        bra.s   .byte
.end:   clr.b   (a1)
        tst.w   d2
        bne.s   .typed
        bsr     new_entry                       ; (no digits: 0)
        bra     redraw
.typed: move.w  #1,entering
        bra     redraw

; ── The programmer's ────────────────────────────────────────────────────────
;
; A whole number of 8, 16 or 32 bits (pv, with no sign: what is above its size is cut off), typed
; and shown in the base chosen; what waits (pacc, pop) as the basic one's.

; All cleared
p_clear:
        clr.l   pv
        clr.l   pacc
        clr.w   pop
        clr.w   pent
        clr.w   perr
        rts

; The size chosen: its mask, and the numbers cut to it
p_size: movem.l d0-d1,-(sp)
        moveq   #-1,d0
        move.b  kind+K_BITS,d1
        beq.s   .set
        move.l  #$FFFF,d0
        subq.b  #1,d1
        beq.s   .set
        move.l  #$FF,d0
.set:   move.l  d0,mask
        and.l   d0,pv
        and.l   d0,pacc
        movem.l (sp)+,d0-d1
        rts

; → D0: the base chosen (16, 10, 2)
p_base: move.l  a0,-(sp)
        moveq   #0,d0
        move.b  kind+K_BASE,d0
        lea     bases,a0
        move.b  (a0,d0.w),d0
        move.l  (sp)+,a0
        rts

; → D0: the bits of the size chosen (32, 16, 8)
p_bits: moveq   #32,d0
        tst.b   kind+K_BITS
        beq.s   .done
        moveq   #16,d0
        cmp.b   #1,kind+K_BITS
        beq.s   .done
        moveq   #8,d0
.done:  rts

; Pressed at D1, D2: a size, a base, or a key
p_press:
        cmp.l   #BITS_X,d1                      ; 8, 16, 32
        blo.s   .lines
        cmp.l   #BITS_Y,d2
        blo.s   .lines
        cmp.l   #BITS_Y+BITS_H,d2
        bhs.s   .lines
        move.l  d1,d0
        sub.l   #BITS_X,d0
        divu.w  #BITS_W,d0
        cmp.w   #3,d0
        bhs     none
        moveq   #2,d1
        sub.b   d0,d1
        move.b  d1,kind+K_BITS
        bsr     p_size
        bsr     save_kind
        bra     redraw
.lines: move.l  d2,d0                           ; HEX, DEC, BIN: the line pressed is the one typed in
        sub.l   #READ_Y-1,d0
        bmi     none
        cmp.l   #3*READ_STEP,d0
        bhs.s   .keys
        cmp.l   #P_PAD,d1
        blo     none
        divu.w  #READ_STEP,d0
        move.b  d0,kind+K_BASE
        clr.w   pent                            ; (the next digit: a new number, in it)
        bsr     save_kind
        bra     redraw
.keys:  sub.l   #KEYS_Y,d2                      ; a key: its row and column, and in it (not between)
        bmi     none
        divu.w  #PKEY_STEP_Y,d2
        cmp.w   #6,d2
        bhs     none
        swap    d2
        cmp.w   #PKEY_H,d2
        bhs     none
        swap    d2
        sub.l   #P_PAD,d1
        bmi     none
        divu.w  #PKEY_STEP_X,d1
        cmp.w   #6,d1
        bhs     none
        swap    d1
        cmp.w   #PKEY_W,d1
        bhs     none
        swap    d1
        mulu.w  #6,d2
        add.w   d1,d2
        lea     p_keys,a0
        moveq   #0,d1
        move.b  (a0,d2.w),d1
        bra     p_act

; A character (D1), or a key (D1 = 0, D2)
p_key:  tst.l   d1
        beq.s   .key
        cmp.l   #'a',d1                         ; a–f: the hex digits
        blo.s   .notsmall
        cmp.l   #'f',d1
        bhi.s   .notsmall
        sub.l   #32,d1
.notsmall:
        cmp.l   #'x',d1                         ; (x or X: ×)
        beq.s   .times
        cmp.l   #'X',d1
        bne.s   .typed
.times: moveq   #'*',d1
.typed: lea     p_typable,a0                    ; only those a key has
.find:  move.b  (a0)+,d0
        beq     none
        cmp.b   d0,d1
        bne.s   .find
        bra     p_act
.key:   moveq   #'=',d1                         ; Return or Enter =, Backspace <-, Esc AC, Delete CE
        cmp.l   #KEY_RETURN,d2
        beq     p_act
        cmp.l   #KEY_ENTER,d2
        beq     p_act
        moveq   #'b',d1
        cmp.l   #KEY_BACKSPACE,d2
        beq     p_act
        moveq   #'c',d1
        cmp.l   #KEY_ESC,d2
        beq     p_act
        moveq   #'e',d1
        cmp.l   #KEY_DELETE,d2
        beq     p_act
        bra     none

; The action D1 done (as p_keys names them) → D0 = the answer
p_act:  tst.w   perr                            ; after an error: cleared first
        beq.s   .go
        bsr     p_clear
        cmp.b   #'c',d1
        beq     redraw
.go:    cmp.b   #'0',d1                         ; a digit
        blo.s   .notdigit
        cmp.b   #'9',d1
        bhi.s   .letter
        sub.b   #'0',d1
        bra.s   .digit
.letter:
        cmp.b   #'A',d1
        blo.s   .notdigit
        cmp.b   #'F',d1
        bhi.s   .notdigit
        sub.b   #'A'-10,d1
.digit: bsr     p_digit
        bra     redraw
.notdigit:
        cmp.b   #'z',d1                         ; 00, and FF
        bne.s   .notzero
        moveq   #0,d1
        bsr     p_digit
        moveq   #0,d1
        bsr     p_digit
        bra     redraw
.notzero:
        cmp.b   #'f',d1
        bne.s   .notff
        moveq   #15,d1
        bsr     p_digit
        moveq   #15,d1
        bsr     p_digit
        bra     redraw
.notff: lea     p_binary,a0                     ; what works on two numbers: it waits
.two:   move.b  (a0)+,d0
        beq.s   .one
        cmp.b   d0,d1
        bne.s   .two
        bsr     p_operator
        bra     redraw
.one:   move.l  pv,d0
        cmp.b   #'=',d1
        bne.s   .notequals
        bsr     p_equals
        bra     redraw
.notequals:
        cmp.b   #'c',d1                         ; AC
        bne.s   .notclear
        bsr     p_clear
        bra     redraw
.notclear:
        cmp.b   #'e',d1                         ; CE: the number typed 0
        bne.s   .notentry
        clr.l   pv
        move.w  #1,pent
        bra     redraw
.notentry:
        cmp.b   #'b',d1                         ; <- : its last digit away
        bne.s   .notback
        tst.w   pent
        beq     redraw
        move.l  d0,d1
        bsr     p_base
        divu.l  d0,d1
        move.l  d1,pv
        bra     redraw
.notback:
        cmp.b   #'~',d1                         ; NOT
        bne.s   .notnot
        not.l   d0
        bra.s   .put
.notnot:
        cmp.b   #'N',d1                         ; +/−: its two's complement
        bne.s   .notneg
        neg.l   d0
        bra.s   .put
.notneg:
        move.b  kind+K_BITS,d2                  ; ROL and ROR: a bit round, in its size
        cmp.b   #'l',d1
        bne.s   .notrol
        tst.b   d2
        beq.s   .roll
        subq.b  #1,d2
        beq.s   .rolw
        rol.b   #1,d0
        bra.s   .put
.rolw:  rol.w   #1,d0
        bra.s   .put
.roll:  rol.l   #1,d0
        bra.s   .put
.notrol:
        cmp.b   #'r',d1
        bne     none
        tst.b   d2
        beq.s   .rorl
        subq.b  #1,d2
        beq.s   .rorw
        ror.b   #1,d0
        bra.s   .put
.rorw:  ror.w   #1,d0
        bra.s   .put
.rorl:  ror.l   #1,d0
.put:   and.l   mask,d0
        move.l  d0,pv
        clr.w   pent
        bra     redraw

; A digit (D1, 0–15): a new number, or one more digit, if the base has it and the size holds it
p_digit:
        movem.l d0-d3,-(sp)
        and.l   #15,d1
        bsr     p_base                          ; → D0
        cmp.l   d0,d1
        bhs.s   .done
        tst.w   pent
        bne.s   .more
        clr.l   pv
        move.w  #1,pent
.more:  move.l  mask,d2                         ; (the most it may be before the digit: no overflow)
        sub.l   d1,d2
        divu.l  d0,d2
        move.l  pv,d3
        cmp.l   d2,d3
        bhi.s   .done
        mulu.l  d0,d3
        add.l   d1,d3
        move.l  d3,pv
.done:  movem.l (sp)+,d0-d3
        rts

; An operation of two numbers (D1): what waits done with the number in hand, then this one waits
p_operator:
        tst.w   pop
        beq.s   .first
        tst.w   pent                            ; pressed again at once: only the operation changes
        beq.s   .set
        bsr     p_apply
        bne.s   .done
.first: move.l  pv,pacc
.set:   move.w  d1,pop
        clr.w   pent
.done:  rts

; = : what waits done
p_equals:
        tst.w   pop
        beq.s   .typed
        bsr     p_apply
        bne.s   .done
        clr.w   pop
.typed: clr.w   pent
.done:  rts

; pacc (pop) pv → pv, in the size chosen, Z set; ÷ 0: an error, Z clear
p_apply:
        movem.l d0-d3,-(sp)
        move.l  pacc,d0
        move.l  pv,d2
        move.w  pop,d3
        cmp.b   #'+',d3
        bne.s   .notadd
        add.l   d2,d0
        bra     .done
.notadd:
        cmp.b   #'-',d3
        bne.s   .notsub
        sub.l   d2,d0
        bra     .done
.notsub:
        cmp.b   #'*',d3
        bne.s   .notmul
        mulu.l  d2,d0
        bra.s   .done
.notmul:
        cmp.b   #'&',d3
        bne.s   .notand
        and.l   d2,d0
        bra.s   .done
.notand:
        cmp.b   #'|',d3
        bne.s   .notor
        or.l    d2,d0
        bra.s   .done
.notor: cmp.b   #'^',d3
        bne.s   .notxor
        eor.l   d2,d0
        bra.s   .done
.notxor:
        cmp.b   #'<',d3                         ; x << y, x >> y: as many bits (32 or more: none left)
        bne.s   .notleft
        cmp.l   #32,d2
        bhs.s   .none
        lsl.l   d2,d0
        bra.s   .done
.notleft:
        cmp.b   #'>',d3
        bne.s   .divide
        cmp.l   #32,d2
        bhs.s   .none
        lsr.l   d2,d0
        bra.s   .done
.none:  moveq   #0,d0
        bra.s   .done
.divide:
        tst.l   d2                              ; ÷ and MOD: whole, with no sign
        beq.s   .fail
        moveq   #0,d1
        divul.l d2,d1:d0                        ; → D0 how many times, D1 what is left
        cmp.b   #'%',d3
        bne.s   .done
        move.l  d1,d0
.done:  and.l   mask,d0
        move.l  d0,pv
        movem.l (sp)+,d0-d3
        cmp.w   d0,d0
        rts
.fail:  move.w  #1,perr
        clr.w   pop
        clr.w   pent
        movem.l (sp)+,d0-d3
        moveq   #1,d0
        rts

; ── The programmer's numbers as text ────────────────────────────────────────

; D0 = a number, D1 = the bits a digit is (4 hex, 1 binary), D2 = its digits (0: those it has)
; → its text at A1 (A1 at its 0), in fours with a space between
p_radix:
        movem.l d0-d5/a0/a2,-(sp)
        lea     num_end,a0
        clr.b   -(a0)
        lea     hex_digits,a2
        moveq   #0,d4                           ; the digits made
        moveq   #1,d5                           ; a digit's mask
        lsl.l   d1,d5
        subq.l  #1,d5
.digit: move.l  d0,d3
        and.l   d5,d3
        move.b  (a2,d3.w),-(a0)
        lsr.l   d1,d0
        addq.w  #1,d4
        tst.w   d2
        beq.s   .trim
        cmp.w   d2,d4
        bhs.s   .made
        bra.s   .four
.trim:  tst.l   d0
        beq.s   .made
.four:  move.w  d4,d3
        and.w   #3,d3
        bne.s   .digit
        move.b  #' ',-(a0)
        bra.s   .digit
.made:  move.b  (a0)+,(a1)+
        bne.s   .made
        subq.l  #1,a1
        movem.l (sp)+,d0-d5/a0/a2
        rts

; D0 = a number → its decimal digits at A1 (A1 at its 0)
p_decimal:
        movem.l d0-d1/a0,-(sp)
        lea     num_end,a0
        clr.b   -(a0)
.digit: moveq   #0,d1
        divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
.made:  move.b  (a0)+,(a1)+
        bne.s   .made
        subq.l  #1,a1
        movem.l (sp)+,d0-d1/a0
        rts

; D0 = a number → its text in the base chosen at A1 (A1 at its 0): no more digits than it has
p_text: movem.l d0-d2,-(sp)
        moveq   #0,d2
        moveq   #4,d1
        tst.b   kind+K_BASE
        beq.s   .radix
        moveq   #1,d1
        cmp.b   #2,kind+K_BASE
        beq.s   .radix
        bsr     p_decimal
        bra.s   .done
.radix: bsr     p_radix
.done:  movem.l (sp)+,d0-d2
        rts

; The number shown into shown (an error, or the number in the base chosen), what waits into pending
p_show: movem.l d0-d1/a0-a1,-(sp)
        lea     shown,a1
        tst.w   perr
        beq.s   .ok
        lea     txt_error,a0
        bsr     copy
        bra.s   .waits
.ok:    move.l  pv,d0
        bsr     p_text
.waits: lea     pending,a1                      ; "FF AND"
        clr.b   (a1)
        move.w  pop,d1
        beq.s   .done
        move.l  pacc,d0
        bsr     p_text
        move.b  #' ',(a1)+
        lea     p_names,a0                      ; its name: the operation, then its text
.name:  cmp.b   (a0)+,d1
        beq.s   .said
.skip:  tst.b   (a0)+
        bne.s   .skip
        tst.b   (a0)
        bne.s   .name
        bra.s   .done
.said:  bsr     copy
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ── The programmer's, drawn ─────────────────────────────────────────────────

p_draw: movem.l d2-d7/a2-a5,-(sp)
        bsr     p_show
        suba.l  a0,a0                           ; the look's colours
        rom     ROM_GUITHEME
        move.l  d0,a5
        lea     txt_sizes,a0                    ; 8, 16, 32
        move.l  #BITS_X,d1
        moveq   #BITS_Y,d2
        moveq   #BITS_W,d3
        moveq   #BITS_H,d4
        moveq   #2,d5
        sub.b   kind+K_BITS,d5
        rom     ROM_GUISEGMENTS
        lea     txt_none,a0                     ; the number's place, as the basic one's
        moveq   #P_PAD,d1
        moveq   #DISP_Y,d2
        move.l  #DISP_W,d3
        moveq   #DISP_H,d4
        moveq   #-1,d5
        rom     ROM_GUIFIELD
        moveq   #0,d6                           ; (32 bits: each digit as wide, or they would not fit)
        cmp.b   #2,kind+K_BASE
        bne.s   .wide
        moveq   #STYLE_FIXED,d6
.wide:  lea     pending,a0                      ; what waits, and the number: at its right
        moveq   #DISP_Y+4,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        move.l  d6,d4
        bsr     p_right
        lea     shown,a0
        moveq   #DISP_Y+21,d2
        move.b  TH_TEXT(a5),d3
        move.l  d6,d4
        bne.s   .bold
        moveq   #STYLE_BOLD,d4
.bold:  bsr     p_right
        moveq   #0,d7                           ; HEX, DEC and BIN: the number in each
.read:  move.l  d7,d2
        mulu.w  #READ_STEP,d2
        add.l   #READ_Y,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        cmp.b   kind+K_BASE,d7                  ; the one typed in: its name as a thing chosen
        bne.s   .dim
        moveq   #P_PAD,d1
        subq.l  #1,d2
        moveq   #READ_LABEL,d3
        moveq   #READ_STEP-1,d4
        moveq   #0,d5
        move.b  TH_ACCENT(a5),d5
        rom     ROM_GFXFILL
        addq.l  #1,d2
        moveq   #0,d3
        move.b  TH_ONACCENT(a5),d3
.dim:   move.l  d2,d5                           ; (its line)
        lea     txt_reads,a0
        move.l  d7,d0
        lsl.l   #2,d0
        add.l   d0,a0
        moveq   #P_PAD+4,d1
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        lea     line,a1
        move.l  pv,d0
        bsr     p_bits
        move.l  d0,d6                           ; (its bits)
        move.l  pv,d0
        cmp.w   #1,d7
        beq.s   .dec
        moveq   #4,d1                           ; hex: a digit for every four bits …
        move.l  d6,d2
        lsr.l   #2,d2
        tst.w   d7
        beq.s   .rad
        moveq   #1,d1                           ; … binary: one for each
        move.l  d6,d2
.rad:   bsr     p_radix
        bra.s   .said
.dec:   bsr     p_decimal
        subq.l  #1,d6                           ; its top bit set: what it is with a sign, too
        btst    d6,d0
        beq.s   .said
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.b  #'(',(a1)+
        move.b  #'-',(a1)+
        neg.l   d0
        and.l   mask,d0
        bsr     p_decimal
        move.b  #')',(a1)+
        clr.b   (a1)
.said:  lea     line,a0
        move.l  #READ_X,d1
        move.l  d5,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        addq.l  #1,d7
        cmp.l   #3,d7
        blo     .read
        moveq   #0,d7                           ; the keys
.key:   move.l  d7,d0
        divu.w  #6,d0
        moveq   #0,d2
        move.w  d0,d2                           ; (its row)
        mulu.w  #PKEY_STEP_Y,d2
        add.l   #KEYS_Y,d2
        swap    d0
        moveq   #0,d1
        move.w  d0,d1                           ; (its column)
        mulu.w  #PKEY_STEP_X,d1
        add.l   #P_PAD,d1
        moveq   #PKEY_W,d3
        moveq   #PKEY_H,d4
        lea     p_keys,a0
        moveq   #0,d6
        move.b  (a0,d7.w),d6                    ; what it does
        lea     p_labels,a0                     ; its label: the one of that number
        move.l  d7,d0
        bra.s   .count
.over:  tst.b   (a0)+
        bne.s   .over
.count: dbf     d0,.over
        moveq   #0,d5
        cmp.b   #'=',d6                         ; = is the default's colour
        bne.s   .plain
        moveq   #1,d5
.plain: bsr     p_has                           ; a digit the base has not: its label dim, on a key
        beq.s   .has                            ; that does nothing
        move.l  a0,a2
        lea     txt_none,a0
        rom     ROM_GUIBUTTON
        move.l  a2,a0
        movem.l d1-d4,-(sp)
        move.l  d1,d5
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        sub.l   d0,d3
        asr.l   #1,d3
        move.l  d5,d1
        add.l   d3,d1
        sub.l   #10,d4
        asr.l   #1,d4
        add.l   d4,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d4
        bra.s   .next
.has:   rom     ROM_GUIBUTTON
.next:  addq.l  #1,d7
        cmp.l   #36,d7
        blo     .key
        movem.l (sp)+,d2-d7/a2-a5
        bra     none

; Z clear if the key that does D6 is a digit the base chosen has not
p_has:  movem.l d0-d1,-(sp)
        moveq   #0,d1
        move.b  d6,d1
        cmp.b   #'f',d1                         ; (FF: hex's)
        bne.s   .notff
        moveq   #'F',d1
.notff: sub.b   #'0',d1
        bcs.s   .yes
        cmp.b   #9,d1
        bls.s   .digit
        sub.b   #'A'-'0'-10,d1
        cmp.b   #10,d1
        blo.s   .yes
        cmp.b   #15,d1
        bhi.s   .yes
.digit: bsr     p_base
        cmp.b   d0,d1
        bhs.s   .no
.yes:   movem.l (sp)+,d0-d1
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d1
        tst.l   sp
        rts

; The text A0 at the right of the number's place, at D2 in colour D3 and style D4
p_right:
        movem.l d0-d1,-(sp)
        move.l  d4,d1
        rom     ROM_GFXTEXTW
        move.l  #P_PAD+DISP_W-8,d1
        sub.l   d0,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d1
        rts

; Cmd+C: the number onto the clipboard as an assembler reads it: $FF, %1010, 255
p_copy: bsr     p_show
        lea     clip,a1
        tst.w   perr
        bne.s   .digits
        tst.b   kind+K_BASE
        bne.s   .nothex
        move.b  #'$',(a1)+
.nothex:
        cmp.b   #2,kind+K_BASE
        bne.s   .digits
        move.b  #'%',(a1)+
.digits:
        lea     shown,a0
.byte:  move.b  (a0)+,d0
        beq.s   .put
        cmp.b   #' ',d0
        beq.s   .byte
        move.b  d0,(a1)+
        bra.s   .byte
.put:   move.l  a1,d0
        sub.l   #clip,d0
        move.l  #clip,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bra     none

; Cmd+V: a number from the clipboard: $ or 0x before hex, % before binary, else in the base chosen
p_paste:
        move.l  #clip,HOST+HOST_ARG0
        move.l  #63,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     none
        cmp.l   #63,d0
        bls.s   .cut
        moveq   #63,d0
.cut:   lea     clip,a0
        clr.b   (a0,d0.l)
        tst.w   perr
        beq.s   .ok
        bsr     p_clear
.ok:    cmp.b   #' ',(a0)+                      ; (spaces before it)
        beq.s   .ok
        subq.l  #1,a0
        bsr     p_base
        move.l  d0,d2                           ; its base
        cmp.b   #'$',(a0)
        bne.s   .not16
        addq.l  #1,a0
        moveq   #16,d2
        bra.s   .read
.not16: cmp.b   #'%',(a0)
        bne.s   .not2
        addq.l  #1,a0
        moveq   #2,d2
        bra.s   .read
.not2:  cmp.b   #'0',(a0)
        bne.s   .read
        move.b  1(a0),d0
        or.b    #$20,d0
        cmp.b   #'x',d0
        bne.s   .read
        addq.l  #2,a0
        moveq   #16,d2
.read:  moveq   #0,d3                           ; the number
        moveq   #0,d4                           ; its digits
.byte:  moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #' ',d0                         ; (in fours, or with _)
        beq.s   .byte
        cmp.b   #'_',d0
        beq.s   .byte
        sub.b   #'0',d0
        bcs.s   .end
        cmp.b   #9,d0
        bls.s   .digit
        or.b    #$20,d0                         ; (a–f, small or large)
        sub.b   #'a'-'0'-10,d0
        cmp.b   #10,d0
        blo.s   .end
.digit: cmp.l   d2,d0
        bhs.s   .end
        move.l  mask,d1                         ; (no more than the size holds)
        sub.l   d0,d1
        divu.l  d2,d1
        cmp.l   d1,d3
        bhi.s   .end
        mulu.l  d2,d3
        add.l   d0,d3
        addq.w  #1,d4
        bra.s   .byte
.end:   tst.w   d4
        beq     none
        move.l  d3,pv
        move.w  #1,pent
        bra     redraw

; The text A0 at A1, A1 at its 0
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

        data

title:      dc.b    "Calculator",0
txt_error:  dc.b    "Error",0
txt_cfg:    dc.b    "/system/calculator.cfg",0
txt_menu:   dc.b    "Calculator",0
txt_basic:  dc.b    "Basic",9,"Cmd+1",0
txt_prog:   dc.b    "Programmer",9,"Cmd+2",0
txt_sizes:  dc.b    "8",0,"16",0,"32",0,0
txt_reads:  dc.b    "HEX",0,"DEC",0,"BIN",0         ; (four bytes each)
txt_none:   dc.b    0
hex_digits: dc.b    "0123456789ABCDEF"
bases:      dc.b    16,10,2
; The programmer's keys, a row after another: what each does (as p_act knows them) …
p_keys:     dc.b    "&|DEFc"
            dc.b    "^~ABC/"
            dc.b    "<>789*"
            dc.b    "%N456-"
            dc.b    "lr123+"
            dc.b    "eb0zf="
; … and what it says
p_labels:   dc.b    "AND",0,"OR",0,"D",0,"E",0,"F",0,"AC",0
            dc.b    "XOR",0,"NOT",0,"A",0,"B",0,"C",0,"/",0
            dc.b    "<<",0,">>",0,"7",0,"8",0,"9",0,"x",0
            dc.b    "MOD",0,"+/-",0,"4",0,"5",0,"6",0,"-",0
            dc.b    "ROL",0,"ROR",0,"1",0,"2",0,"3",0,"+",0
            dc.b    "CE",0,"<-",0,"0",0,"00",0,"FF",0,"=",0
; The characters typed that are a key's
p_typable:  dc.b    "0123456789ABCDEF+-*/%&|^~<>=",0
; Those that work on two numbers, and what each is called as it waits
p_binary:   dc.b    "+-*/%&|^<>",0
p_names:    dc.b    "+","+",0,"-","-",0,"*","x",0,"/","/",0,"%","MOD",0
            dc.b    "&","AND",0,"|","OR",0,"^","XOR",0,"<","<<",0,">",">>",0,0
            even
; Its menu (ticked: the one it is)
menu:       dc.l    txt_menu
mi_basic:   dc.w    M_BASIC
            dc.l    txt_basic
mi_prog:    dc.w    M_PROG
            dc.l    txt_prog
            dc.w    -1
; What each button does (its id from 1): its action, as act knows them
actions:    dc.b    "mrpq%RSICEB/789*456-123+N0.="
; The characters typed that are a button's
typable:    dc.b    "0123456789.+-*/%=",0
; The other actions: the action, then its routine's number in routines
handlers:   dc.b    '.',0,'+',1,'-',1,'*',1,'/',1,'=',2,'%',3,'R',4,'S',5,'I',6
            dc.b    'C',7,'E',8,'B',9,'N',10,'m',11,'r',12,'p',13,'q',14,0
            even
routines:   dc.l    point,operator,equals,percent,root,square,inverse
            dc.l    clear,clear_entry,back,negate,mem_clear,mem_read,mem_plus,mem_minus
form:       incbin  "calculator.form"           ; its controls (the form designer's)
            even
icon_pic:   incbin  "calculator_icon.bin"       ; 32 × 32 in NovaOS's palette

        bss

shown:      ds.b    48                          ; (first) the number shown, as text
values:     ds.l    ID_SHOWN                    ; a long for each id: the texts of Pending and Shown
value:      ds.l    2                           ; the number shown (a double)
acc:        ds.l    2                           ; the one that waits
mem:        ds.l    2                           ; the memory
last:       ds.l    2                           ; = again: the last number worked with …
op:         ds.w    1                           ; what waits: + - * /, or 0
last_op:    ds.w    1                           ; … and its operation
entering:   ds.w    1                           ; a number being typed (entry)
error:      ds.w    1
has_mem:    ds.w    1                           ; the memory is not 0
entry:      ds.b    ENTRY_MAX+3                 ; the number typed, as text
pending:    ds.b    64                          ; what waits, as text
clip:       ds.b    64
num_digits: ds.b    DIGITS+2                    ; twelve digits, as format makes them
            even
kind:       ds.l    1                           ; what it is: K_MODE, K_BASE, K_BITS
pv:         ds.l    1                           ; the programmer's number, with no sign …
pacc:       ds.l    1                           ; … the one that waits …
mask:       ds.l    1                           ; … and the bits of the size chosen
pop:        ds.w    1                           ; what waits: + - * / % & | ^ < >, or 0
pent:       ds.w    1                           ; its number being typed
perr:       ds.w    1
line:       ds.b    64                          ; (a line of HEX, DEC or BIN)
num_text:   ds.b    48                          ; (a number's digits made, the last first)
num_end:
