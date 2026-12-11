; 24-bit colour: a sunset in mode 7 (640 × 360, three bytes a pixel), with gradients no
; palette could hold. The picture is 1280 pixels wide, twice the screen: VID_MODULO skips
; the half of each line that is not shown and VID_SCROLLX pans across it, to and fro.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o truecolour.n68 truecolour.s

        include "nova68.i"

W               equ     1280                    ; the picture
H               equ     360
LINE            equ     W*3                     ; bytes a line
SUN_X           equ     760
SUN_Y           equ     205
SUN_R           equ     46

        text
start:  lea     VID,a5
        move.w  #7,VID_MODE(a5)                 ; 640 × 360, RGB888
        move.l  #picture,VID_BITMAP(a5)
        move.l  #(W-640)*3,VID_MODULO(a5)       ; skip the half not shown
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        bsr     paint

.frame: rom     ROM_WAITVBL                     ; to and fro: (1 − cos t) · 320
        addq.l  #1,t
        move.l  t,d0
        lsr.l   #1,d0
        add.w   #64,d0                          ; cos from sin
        and.w   #255,d0
        lea     sine,a0
        move.w  (a0,d0.w*2),d0
        muls.w  #320,d0
        divs.w  #127,d0
        ext.l   d0
        neg.l   d0
        add.l   #320,d0
        move.l  d0,VID_SCROLLX(a5)
        bra.s   .frame

; The sky line by line, the sun's glow on it, then two ranges of hills in front
paint:  lea     picture,a0
        moveq   #0,d7                           ; the line
.sky:   move.l  d7,d5                           ; how far down, 0 – 255
        lsl.l   #8,d5
        divu.w  #H,d5
        and.l   #$FFFF,d5
        moveq   #18,d1                          ; red 18 → 250
        move.w  #232,d2
        bsr     mix
        move.b  d2,d3
        moveq   #26,d1                          ; green 26 → 150
        moveq   #124,d2
        bsr     mix
        move.b  d2,d4
        moveq   #70,d1                          ; blue 70 → 100
        moveq   #30,d2
        bsr     mix
        move.w  #W-1,d6
.px:    move.b  d3,(a0)+
        move.b  d4,(a0)+
        move.b  d2,(a0)+
        dbf     d6,.px
        addq.l  #1,d7
        cmp.l   #H,d7
        blo.s   .sky

        ; the sun: a disc, and a glow round it that brightens the sky
        move.l  #SUN_Y-(3*SUN_R),d7
.sy:    move.l  #SUN_X-(3*SUN_R),d6
.sx:    move.l  d6,d0
        sub.l   #SUN_X,d0
        muls.w  d0,d0
        move.l  d7,d1
        sub.l   #SUN_Y,d1
        muls.w  d1,d1
        add.l   d1,d0                           ; the distance squared
        move.l  d7,d1
        mulu.w  #LINE,d1
        lea     picture,a0
        add.l   d1,a0
        move.l  d6,d1
        mulu.w  #3,d1
        add.l   d1,a0
        cmp.l   #SUN_R*SUN_R,d0
        bhi.s   .glow
        move.b  #255,(a0)+                      ; the disc
        move.b  #236,(a0)+
        move.b  #196,(a0)
        bra.s   .nx
.glow:  move.l  #9*SUN_R*SUN_R,d1               ; brighter the nearer: (9r² − d²) / 8r²
        sub.l   d0,d1
        ble.s   .nx
        lsl.l   #6,d1
        divu.w  #(8*SUN_R*SUN_R)/8,d1           ; 0 – 512: at most half the way to white
        and.l   #$FFFF,d1
        moveq   #2,d2
.ch:    moveq   #0,d0
        move.b  (a0),d0
        move.l  #255,d3
        sub.l   d0,d3
        mulu.w  d1,d3
        lsr.l   #8,d3
        lsr.l   #2,d3
        add.l   d3,d0
        move.b  d0,(a0)+
        dbf     d2,.ch
.nx:    addq.l  #1,d6
        cmp.l   #SUN_X+(3*SUN_R),d6
        blt.s   .sx
        addq.l  #1,d7
        cmp.l   #SUN_Y+(3*SUN_R),d7
        blt     .sy

        ; the hills: far ones blue-grey, near ones dark, each shaded down to the bottom
        move.l  #250,d2
        moveq   #26,d3
        move.l  #$6A5A86,d4                     ; at the top
        move.l  #$3A3456,d5                     ; at the bottom
        moveq   #0,d6
        bsr     hills
        move.l  #300,d2
        moveq   #20,d3
        move.l  #$2E2438,d4
        move.l  #$140E1C,d5
        moveq   #90,d6
        bra     hills

; Hills along the picture: D2 the middle of their top, D3 how much it waves, D4 and D5 the
; colour ($RRGGBB) at the top and at the bottom of the picture, D6 a phase
hills:  moveq   #0,d7                           ; the column
.col:   move.l  d7,d0                           ; two waves along the 1280 pixels
        lsr.l   #2,d0
        add.w   d6,d0
        and.w   #255,d0
        lea     sine,a1
        move.w  (a1,d0.w*2),d0
        muls.w  d3,d0
        divs.w  #127,d0
        ext.l   d0
        move.l  d7,d1
        mulu.w  #3,d1
        lsr.l   #3,d1
        add.w   d6,d1
        add.w   d6,d1
        and.w   #255,d1
        move.w  (a1,d1.w*2),d1
        muls.w  d3,d1
        divs.w  #381,d1                         ; a third as much
        ext.l   d1
        add.l   d1,d0
        add.l   d2,d0                           ; the top of this column
        lea     picture,a0
        move.l  d0,d1
        mulu.w  #LINE,d1
        add.l   d1,a0
        move.l  d7,d1
        mulu.w  #3,d1
        add.l   d1,a0
.down:  move.l  d0,d1                           ; the colour: top → bottom by the line
        lsl.l   #8,d1
        divu.w  #H,d1                           ; 0 – 255
        and.l   #$FFFF,d1
        movem.l d0/d2-d3,-(sp)
        moveq   #16,d3                          ; red, green, blue
.ch:    move.l  d4,d0
        lsr.l   d3,d0
        and.l   #255,d0
        move.l  d5,d2
        lsr.l   d3,d2
        and.l   #255,d2
        sub.l   d0,d2
        muls.w  d1,d2
        asr.l   #8,d2
        add.l   d2,d0
        move.b  d0,(a0)+
        subq.l  #8,d3
        bpl.s   .ch
        movem.l (sp)+,d0/d2-d3
        lea     LINE-3(a0),a0
        addq.l  #1,d0
        cmp.l   #H,d0
        blo.s   .down
        addq.l  #1,d7
        cmp.l   #W,d7
        blo     .col
        rts

; D5 = 0 – 255: D2 = D1 + D2 · D5 / 256
mix:    mulu.w  d5,d2
        lsr.l   #8,d2
        add.w   d1,d2
        rts

        data
        include "../demo/tables.i"              ; the sine table

        bss
        even
t:          ds.l    1
picture:    ds.b    LINE*H
