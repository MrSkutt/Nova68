; Controls: an app, a program NovaOS runs in a window of its own.
;
; NovaOS loads it into the window's room and calls its event routine with what happens: the
; window opened, its contents to be drawn, a press in them, a frame gone, the window closed.
; It draws with the ROM's controls, as NovaOS draws its own, and answers APP_REDRAW to be
; drawn again.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o controls.app controls.s

        include "nova68.i"

W               equ     240                     ; its contents' size
H               equ     130
BUTTON_X        equ     16
BUTTON_Y        equ     32
CHECK_X         equ     124
CHECK_Y         equ     37
SEG_X           equ     16
SEG_Y           equ     66
SEG_W           equ     60
SLIDER_X        equ     16
SLIDER_Y        equ     102
SLIDER_W        equ     208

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
        cmp.l   #EV_OPEN,d0
        bne.s   .none
        sub.l   a0,a0                           ; opened: the theme's colours, and where things start
        rom     ROM_GUITHEME
        move.l  d0,theme
        move.l  #500,volume
        move.l  #1,chosen
.none:  moveq   #0,d0
        rts

; ── Its contents drawn ──────────────────────────────────────────────────────

draw:   lea     line,a1                         ; "Pressed 3 times"
        lea     txt_pressed,a0
        bsr     copy
        move.l  count,d0
        bsr     digits
        lea     txt_times,a0
        bsr     copy
        clr.b   (a1)
        lea     line,a0
        moveq   #BUTTON_X,d1
        moveq   #12,d2
        move.l  theme,a1
        moveq   #0,d3
        move.b  TH_TEXT(a1),d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT

        lea     txt_press,a0
        moveq   #BUTTON_X,d1
        moveq   #BUTTON_Y,d2
        moveq   #90,d3
        moveq   #22,d4
        moveq   #1,d5                           ; the default
        rom     ROM_GUIBUTTON

        lea     txt_loud,a0
        moveq   #CHECK_X,d1
        moveq   #CHECK_Y,d2
        move.l  loud,d5
        rom     ROM_GUICHECKBOX
        move.l  d0,check_w

        lea     txt_segments,a0
        moveq   #SEG_X,d1
        moveq   #SEG_Y,d2
        moveq   #SEG_W,d3
        moveq   #22,d4
        move.l  chosen,d5
        rom     ROM_GUISEGMENTS

        moveq   #SLIDER_X,d1
        moveq   #SLIDER_Y,d2
        move.l  #SLIDER_W,d3
        move.l  volume,d5
        rom     ROM_GUISLIDER
        moveq   #0,d0
        rts

; ── A press: D1, D2 ─────────────────────────────────────────────────────────

press:  move.l  d1,d5
        move.l  d2,d6
        moveq   #BUTTON_X,d1                    ; the button: counted
        moveq   #BUTTON_Y,d2
        moveq   #90,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notbutton
        addq.l  #1,count
        bra     .redraw
.notbutton:
        moveq   #CHECK_X,d1                     ; the box: ticked, or not
        moveq   #CHECK_Y,d2
        move.l  check_w,d3
        moveq   #12,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notcheck
        eor.l   #1,loud
        bra.s   .redraw
.notcheck:
        moveq   #SEG_X,d1                       ; a segment: chosen
        moveq   #SEG_Y,d2
        move.l  #SEG_W*3,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notseg
        move.l  d5,d0
        sub.l   #SEG_X,d0
        divu.w  #SEG_W,d0
        ext.l   d0
        move.l  d0,chosen
        bra.s   .redraw
.notseg:
        moveq   #SLIDER_X,d1                    ; the slider: its value where it was pressed
        moveq   #SLIDER_Y,d2
        move.l  #SLIDER_W,d3
        moveq   #14,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nothing
        move.l  d5,d0
        sub.l   #SLIDER_X+5,d0 
        bpl.s   .low
        moveq   #0,d0
.low:   mulu.w  #1000,d0
        divu.w  #SLIDER_W-10,d0
        ext.l   d0
        cmp.l   #1000,d0
        ble.s   .high
        move.l  #1000,d0
.high:  move.l  d0,volume
.redraw:
        moveq   #APP_REDRAW,d0
        rts
.nothing:
        moveq   #0,d0
        rts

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
txt_press:      dc.b    "Press me",0
txt_loud:       dc.b    "Loud",0
txt_segments:   dc.b    "One",0,"Two",0,"Three",0,0
        even

        bss

theme:      ds.l    1                           ; the theme's colours
count:      ds.l    1                           ; the button pressed so many times
loud:       ds.l    1                           ; the box ticked
check_w:    ds.l    1                           ; its width with its label, as drawn
chosen:     ds.l    1                           ; the segment chosen
volume:     ds.l    1                           ; the slider, 0–1000
line:       ds.b    40
digits_buf: ds.b    8
digit_end:
