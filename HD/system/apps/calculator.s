; Calculator: an app, a program NovaOS runs in a window of its own (see the manual's Apps).
;
; A calculator to use: decimal numbers (the FPU's doubles, twelve digits shown, powers of ten for
; the very large and small), + − × ÷ with = (again: the same once more), %, √, x², 1/x, +/−, a
; memory (MC, MR, M+, M−), C clears all, CE the number typed, <- its last digit. Pressed, or typed:
; the digits, . or , + - * x / % =, Return for =, Backspace takes a digit away, Esc clears, Delete
; clears the number; Cmd+C copies the number shown, Cmd+V pastes one (NovaOS's Edit menu too).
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

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    icon_pic                        ; its icon (make_assets.py draws it)
        dc.l    0                               ; no menu of its own
        dc.l    0                               ; nothing kept for it
        dc.l    APPK_TOOLS                               ; its window keeps its size

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        bne.s   none
        bsr     clear                           ; opened: 0
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Drawn: its form, the number and what waits as its labels' texts ─────────

draw:   bsr     show
        move.l  #shown,values+((ID_SHOWN-1)*4)
        move.l  #pending,values+((ID_PENDING-1)*4)
        lea     form,a0
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        bra.s   none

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

press:  lea     form,a0                         ; the button there, if one is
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
key:    btst    #3,d3                           ; Cmd: C copies, V pastes
        beq.s   .plain
        tst.l   d1
        bne     none
        cmp.l   #KEY_C,d2
        beq     copy_number
        cmp.l   #KEY_V,d2
        beq     paste_number
        bra     none
.plain: tst.l   d1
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

; The text A0 at A1, A1 at its 0
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

        data

title:      dc.b    "Calculator",0
txt_error:  dc.b    "Error",0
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

shown:      ds.b    32                          ; (first) the number shown, as text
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
pending:    ds.b    40                          ; what waits, as text
clip:       ds.b    64
num_digits: ds.b    DIGITS+2                    ; twelve digits, as format makes them
