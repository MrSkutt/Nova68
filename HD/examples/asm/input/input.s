; Input: the keyboard (key events, modifiers and typed text), the mouse with a
; sprite pointer, and four game controllers. The square is moved with the arrows
; (the keyboard plays controller 0) or with a controller's d-pad or left stick.
; Esc ends the program.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o input.n68 input.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- input.n68

        include "nova68.i"

TYPED_ROW       equ     7
TYPED_COL       equ     12
TYPED_END       equ     78
SQUARE          equ     16

        text

start:
        rom     ROM_CLS
        moveq   #3,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     txt_title,a0
        rom     ROM_PRINT
        moveq   #14,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     txt_labels,a0
        rom     ROM_PRINT

        ; Sprite 0: the mouse pointer. Sprite 1: the square.
        lea     VID+VID_SPRITE,a0
        move.l  #pointer,SPR_IMAGE(a0)
        move.w  #8,SPR_W(a0)
        move.w  #12,SPR_H(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.l  #square,SPR_IMAGE(a0)
        move.w  #SQUARE,SPR_W(a0)
        move.w  #SQUARE,SPR_H(a0)
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a0)

        ; The square: colour 10 with a white border
        lea     square,a0
        moveq   #0,d1
.sqrow: moveq   #0,d0
.sqpx:  moveq   #10,d2
        tst.w   d0
        beq.s   .edge
        tst.w   d1
        beq.s   .edge
        cmp.w   #SQUARE-1,d0
        beq.s   .edge
        cmp.w   #SQUARE-1,d1
        bne.s   .sqput
.edge:  moveq   #15,d2
.sqput: move.b  d2,(a0)+
        addq.w  #1,d0
        cmp.w   #SQUARE,d0
        bne.s   .sqpx
        addq.w  #1,d1
        cmp.w   #SQUARE,d1
        bne.s   .sqrow

        lea     INP,a5
        move.w  #TYPED_COL,typed_col
        move.w  #400,square_x
        move.w  #250,square_y

loop:   rom     ROM_WAITVBL

        ; Key events: show the last one, and Esc ends the program
.keys:  move.l  INP_KEY(a5),d0
        beq.s   .chars
        move.l  d0,last_key
        cmp.l   #INP_PRESSED|$29,d0     ; Esc pressed
        bne.s   .keys
        moveq   #0,d0
        rts

        ; Typed characters on their own row
.chars: moveq   #0,d1
        move.l  INP_CHAR(a5),d1
        beq.s   .show
        bsr     typed
        bra.s   .chars

.show:  ; Keyboard
        moveq   #12,d1
        moveq   #3,d2
        rom     ROM_LOCATE
        move.l  last_key,d1
        and.l   #$FFFF,d1
        moveq   #2,d2
        rom     ROM_PRINTHEX
        lea     txt_released,a0
        tst.l   last_key
        bpl.s   .rel
        lea     txt_pressed,a0
.rel:   rom     ROM_PRINT
        moveq   #0,d1
        move.w  INP_MODS(a5),d1
        moveq   #1,d2
        rom     ROM_PRINTHEX

        ; Mouse
        moveq   #12,d1
        moveq   #5,d2
        rom     ROM_LOCATE
        move.w  INP_MOUSE_X(a5),d1
        ext.l   d1
        bsr     print_num
        move.w  INP_MOUSE_Y(a5),d1
        ext.l   d1
        bsr     print_num
        moveq   #0,d1
        move.w  INP_MOUSE_BTN(a5),d1
        moveq   #1,d2
        rom     ROM_PRINTHEX
        move.w  INP_MOUSE_WHEEL(a5),d0
        ext.l   d0
        add.l   d0,wheel
        lea     txt_wheel,a0
        rom     ROM_PRINT
        move.l  wheel,d1
        bsr     print_num

        ; The pointer follows the mouse
        lea     VID+VID_SPRITE,a0
        move.w  INP_MOUSE_X(a5),d0
        bsr     fixed
        move.l  d0,SPR_X(a0)
        move.w  INP_MOUSE_Y(a5),d0
        bsr     fixed
        move.l  d0,SPR_Y(a0)

        ; Controllers 0–3
        moveq   #0,d6
.pad:   moveq   #12,d1
        move.w  d6,d2
        add.w   #10,d2
        rom     ROM_LOCATE
        lea     INP_PAD(a5),a1
        move.w  d6,d0
        lsl.w   #4,d0
        add.w   d0,a1
        lea     txt_none,a0
        tst.w   PAD_CONNECTED(a1)
        beq.s   .nopad
        moveq   #0,d1
        move.w  PAD_BUTTONS(a1),d1
        moveq   #4,d2
        rom     ROM_PRINTHEX
        lea     txt_sticks,a0
        rom     ROM_PRINT
        move.w  PAD_LX(a1),d1
        ext.l   d1
        bsr     print_num
        move.w  PAD_LY(a1),d1
        ext.l   d1
        bsr     print_num
        lea     txt_spaces,a0
.nopad: rom     ROM_PRINT
        addq.w  #1,d6
        cmp.w   #4,d6
        blo.s   .pad

        ; The square: controller 0's d-pad, or its left stick
        lea     INP_PAD(a5),a1
        move.w  PAD_BUTTONS(a1),d0
        move.w  square_x,d1
        move.w  square_y,d2
        btst    #10,d0                  ; PAD_UP
        beq.s   .noup
        subq.w  #3,d2
.noup:  btst    #11,d0                  ; PAD_DOWN
        beq.s   .nodown
        addq.w  #3,d2
.nodown:
        btst    #12,d0                  ; PAD_LEFT
        beq.s   .noleft
        subq.w  #3,d1
.noleft:
        btst    #13,d0                  ; PAD_RIGHT
        beq.s   .noright
        addq.w  #3,d1
.noright:
        move.w  PAD_LX(a1),d0
        asr.w   #8,d0
        asr.w   #5,d0                   ; −4 – 3 pixels per frame
        add.w   d0,d1
        move.w  PAD_LY(a1),d0
        asr.w   #8,d0
        asr.w   #5,d0
        add.w   d0,d2
        bsr     clamp_square
        move.w  d1,square_x
        move.w  d2,square_y
        lea     VID+VID_SPRITE+VID_SPRITE_SIZE,a0
        move.w  d1,d0
        bsr     fixed
        move.l  d0,SPR_X(a0)
        move.w  d2,d0
        bsr     fixed
        move.l  d0,SPR_Y(a0)
        bra     loop

; A typed character D1 on the typed row (with backspace).
typed:  movem.l d1-d2,-(sp)
        cmp.l   #8,d1
        bne.s   .notbs
        move.w  typed_col,d1
        cmp.w   #TYPED_COL,d1
        bls.s   .done
        subq.w  #1,d1
        move.w  d1,typed_col
        moveq   #TYPED_ROW,d2
        rom     ROM_LOCATE
        moveq   #' ',d1
        rom     ROM_PUTCHAR
        bra.s   .done
.notbs: cmp.l   #32,d1                  ; other control characters are skipped
        blo.s   .done
        move.l  d1,-(sp)
        move.w  typed_col,d1
        cmp.w   #TYPED_END,d1
        bhs.s   .full
        moveq   #TYPED_ROW,d2
        rom     ROM_LOCATE
        move.l  (sp),d1
        rom     ROM_PUTCHAR
        addq.w  #1,typed_col
.full:  addq.l  #4,sp
.done:  movem.l (sp)+,d1-d2
        rts

; Prints D1 as a signed number, right-aligned in 7 characters.
print_num:
        movem.l d1-d2,-(sp)
        move.l  d1,d2
        bpl.s   .pos
        neg.l   d2
.pos:   moveq   #6,d0                   ; digits and sign take at most 6 characters
        tst.l   d1
        bpl.s   .count
        subq.w  #1,d0
.count: cmp.l   #10,d2
        blo.s   .pad
        divu.w  #10,d2
        and.l   #$FFFF,d2
        subq.w  #1,d0
        bra.s   .count
.pad:   subq.w  #1,d0
        bmi.s   .print
        move.l  d1,-(sp)
        moveq   #' ',d1
        rom     ROM_PUTCHAR
        move.l  (sp)+,d1
        bra.s   .pad
.print: rom     ROM_PRINTDEC
        moveq   #' ',d1
        rom     ROM_PUTCHAR
        movem.l (sp)+,d1-d2
        rts

; Keeps the square (D1 = x, D2 = y) on the 640 × 360 screen.
clamp_square:
        tst.w   d1
        bpl.s   .x1
        moveq   #0,d1
.x1:    cmp.w   #640-SQUARE,d1
        ble.s   .y0
        move.w  #640-SQUARE,d1
.y0:    tst.w   d2
        bpl.s   .y1
        moveq   #0,d2
.y1:    cmp.w   #360-SQUARE,d2
        ble.s   .done
        move.w  #360-SQUARE,d2
.done:  rts

; D0.W = pixels. Out: D0.L = the same as 16.16.
fixed:  ext.l   d0
        swap    d0
        clr.w   d0
        rts

        data

txt_title:
        dc.b    10,"  Nova 68 input",10,10,0
txt_labels:
        dc.b    "  Keyboard:",10,10
        dc.b    "  Mouse:    x, y, buttons:",10,10
        dc.b    "  Typed:",10,10
        dc.b    "  Controllers (buttons, left stick):",10
        dc.b    "  Pad 0:",10
        dc.b    "  Pad 1:",10
        dc.b    "  Pad 2:",10
        dc.b    "  Pad 3:",10,10
        dc.b    "  Arrows, or a controller, move the square. Z/X/A/S/Return/Tab are",10
        dc.b    "  the buttons A/B/X/Y/Start/Back of controller 0. Esc ends the program.",0
txt_pressed:    dc.b    " pressed   modifiers ",0
txt_released:   dc.b    " released  modifiers ",0
txt_wheel:      dc.b    "  wheel ",0
txt_sticks:     dc.b    "  ",0
txt_none:       dc.b    "not connected                    ",0
txt_spaces:     dc.b    "      ",0
        even

; The mouse pointer, 8 × 12: 15 = white, 1 = dark outline, 0 = transparent
pointer:
        dc.b    1,0,0,0,0,0,0,0
        dc.b    1,1,0,0,0,0,0,0
        dc.b    1,15,1,0,0,0,0,0
        dc.b    1,15,15,1,0,0,0,0
        dc.b    1,15,15,15,1,0,0,0
        dc.b    1,15,15,15,15,1,0,0
        dc.b    1,15,15,15,15,15,1,0
        dc.b    1,15,15,15,15,15,15,1
        dc.b    1,15,15,15,1,1,1,1
        dc.b    1,15,1,15,15,1,0,0
        dc.b    1,1,0,1,15,15,1,0
        dc.b    0,0,0,0,1,1,1,0

        bss

square: ds.b    SQUARE*SQUARE
last_key:
        ds.l    1
wheel:  ds.l    1
typed_col:
        ds.w    1
square_x:
        ds.w    1
square_y:
        ds.w    1
