; A new app in assembler: Alt+X builds it ({name}.app, beside it) and opens it, a window
; of its own in NovaOS.
;
; NovaOS loads it into a room of its own and calls its event routine with what happens:
; D0 the event (EV_...), D1 to D3 its values. Its window opened, its contents to be
; drawn, a press in them, a key, a frame gone, its menu chosen, the window closed. It
; answers in D0: 0, or APP_REDRAW to be drawn again (APP_... in nova68.i). The ROM
; draws for it (ROM_GFX...) and draws its controls (ROM_GUI...). The manual's Apps
; tells the rest.

        include "nova68.i"

W               equ     240                     ; its contents' size
H               equ     96
BTN_X           equ     80                      ; its button
BTN_Y           equ     52
BTN_W           equ     80
BTN_H           equ     22
C_WHITE         equ     2                       ; NovaOS's colours (its theme's): the ground
C_TEXT          equ     7                       ; and text

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event                           ; its event routine
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    0                               ; its icon: NovaOS's for apps
        dc.l    menu                            ; its menu, after NovaOS's
        dc.l    0                               ; nothing kept for it
        dc.l    0                               ; APPF_... (APPF_SIZE: sized), APPK_... (where in Apps)

; D0 = what happened, D1, D2, D3 its values -> D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq.s   draw
        cmp.l   #EV_PRESS,d0
        beq.s   press
        cmp.l   #EV_MENU,d0
        beq.s   chosen
        moveq   #0,d0                           ; the rest: nothing to do
        rts

; Its contents drawn: the ground, the message in the middle, the button
draw:   bsr     make_message
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        moveq   #H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lea     message,a0                      ; its width, to put it in the middle
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  #W,d1
        sub.l   d0,d1
        asr.l   #1,d1
        moveq   #24,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        lea     message,a0
        rom     ROM_GFXTEXT
        lea     txt_button,a0
        moveq   #BTN_X,d1
        moveq   #BTN_Y,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        moveq   #1,d5                           ; (the default)
        rom     ROM_GUIBUTTON
        moveq   #0,d0
        rts

; A press, D1, D2 where: on the button, one more
press:  move.l  d1,d5
        move.l  d2,d6
        moveq   #BTN_X,d1
        moveq   #BTN_Y,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT                      ; -> D0 = 1 in it
        tst.l   d0
        beq.s   .none
        addq.l  #1,presses
        moveq   #APP_REDRAW,d0
        rts
.none:  moveq   #0,d0
        rts

; Its menu, D1 = the item's id: Start Again
chosen: clr.l   presses
        moveq   #APP_REDRAW,d0
        rts

; The message: hello, or how many presses
make_message:
        lea     message,a1
        lea     txt_hello,a0
        move.l  presses,d0
        beq.s   .copy
        lea     txt_presses,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        tst.l   d0
        beq.s   .done
        subq.l  #1,a1                           ; the number after it, its digits
        lea     digits+12,a0                    ; made from the last
        clr.b   -(a0)
.digit: divul.l #10,d1:d0                       ; (D0 / 10, what is left in D1)
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
.num:   move.b  (a0)+,(a1)+
        bne.s   .num
.done:  rts

        data

menu:   dc.l    txt_menu                        ; its title, then an id and a text for each
        dc.w    1                               ; item (0, 0: a line), -1 after the last
        dc.l    txt_again
        dc.w    -1

title:          dc.b    "Untitled App",0
txt_menu:       dc.b    "App",0
txt_again:      dc.b    "Start Again",0
txt_hello:      dc.b    "Hello from a new app!",0
txt_presses:    dc.b    "Presses: ",0
txt_button:     dc.b    "Press Me",0

        bss

presses:        ds.l    1
message:        ds.b    32
digits:         ds.b    12
