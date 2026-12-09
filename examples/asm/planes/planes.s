; Bitplanes: three silhouettes, mountains, hills and a forest, each in a bitplane of its
; own and each scrolled at its own speed with VID_PLANESCROLL, over a sky from the line list.
;
; The planes lie one after the other in memory, each a picture of one bit a pixel. Plane k
; gives bit k of the colour, so where planes overlap their bits add up; the palette makes
; the highest plane the one in front (colours 4–7 are all the forest's). Each plane is
; 1280 pixels wide, twice the screen, and the same again after 640 pixels, so its scroll
; can go round and round; VID_MODULO skips the part of each line that is not shown.
;
; Build:  rmac -p -m68040 -i../../../sdk -o planes.n68 planes.s

        include "nova68.i"

W               equ     1280                    ; a plane's picture: twice the screen
ROW             equ     W/8                     ; 160 bytes a line
H               equ     360
PLANE           equ     ROW*H

        text
start:  lea     VID,a5
        move.w  #1,VID_MODE(a5)                 ; 640 × 360
        move.l  #planes,VID_BITMAP(a5)
        move.l  #ROW-(640/8),VID_MODULO(a5)     ; lines of 160 bytes, 80 of them shown
        move.w  #3,VID_PLANES(a5)               ; three planes: eight colours
        lea     VID_PALETTE+4(a5),a0            ; 1 the mountains, 2–3 the hills, 4–7 the forest
        move.l  #$FF7E92B4,(a0)+
        move.l  #$FF46607A,(a0)+
        move.l  #$FF46607A,(a0)+
        moveq   #4-1,d0
.near:  move.l  #$FF16222E,(a0)+
        dbf     d0,.near

        ; the three silhouettes: D2 = the top's middle line, D3–D5 = how much the waves move it
        lea     planes,a0
        move.l  #150,d2
        moveq   #34,d3                          ; long waves
        moveq   #14,d4
        moveq   #0,d5
        bsr     silhouette
        lea     planes+PLANE,a0
        move.l  #215,d2
        moveq   #30,d3
        moveq   #10,d4
        moveq   #0,d5
        bsr     silhouette
        lea     planes+(2*PLANE),a0
        move.l  #285,d2
        moveq   #16,d3
        moveq   #8,d4
        moveq   #14,d5                          ; and the tree tops
        bsr     silhouette

        bsr     make_sky
        move.l  #sky_list,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_PLANES|VID_CTRL_COPPER,VID_CTRL(a5)

        ; each plane its own speed: a quarter, a half and a whole pixel a frame
.frame: rom     ROM_WAITVBL
        addq.l  #1,t
        lea     VID_PLANESCROLL(a5),a1
        moveq   #2,d1                           ; the far one: t / 4
        bsr.s   .scroll
        moveq   #1,d1                           ; the hills: t / 2
        bsr.s   .scroll
        moveq   #0,d1                           ; the forest: t
        bsr.s   .scroll
        bra.s   .frame
.scroll:
        move.l  t,d0
        lsr.l   d1,d0
        divu.w  #640,d0                         ; round and round: the picture repeats every 640
        swap    d0
        and.l   #$FFFF,d0
        move.l  d0,(a1)+
        rts

; A silhouette into the plane at A0: for every column, the pixels from its top down set.
; The top: D2 + waves of D3 and D4 pixels, and with D5 the points of trees
silhouette:
        moveq   #0,d6                           ; the column
.col:   move.l  d6,d0                           ; the angle: 256 a turn every 640 pixels
        add.l   d0,d0
        divu.w  #5,d0
        and.l   #255,d0
        move.l  d0,d7
        bsr     sin127                          ; one long wave
        muls.w  d3,d0
        divs.w  #127,d0
        ext.l   d0
        move.l  d2,d1
        add.l   d0,d1
        move.l  d7,d0                           ; three times as fast, smaller
        mulu.w  #3,d0
        add.w   #40,d0
        bsr     sin127
        muls.w  d4,d0
        divs.w  #127,d0
        ext.l   d0
        add.l   d0,d1
        tst.w   d5                              ; trees: a point every 16 pixels
        beq.s   .top
        move.l  d6,d0
        and.w   #15,d0
        sub.w   #8,d0
        bpl.s   .abs
        neg.w   d0
.abs:   mulu.w  d5,d0
        lsr.w   #3,d0
        ext.l   d0
        add.l   d0,d1
        sub.l   d5,d1
.top:   cmp.l   #H,d1                           ; D1 = the top line
        bge.s   .next
        tst.l   d1
        bpl.s   .in
        moveq   #0,d1
.in:    move.l  d6,d0                           ; the byte and the bit of the column
        lsr.l   #3,d0
        lea     (a0,d0.l),a1
        move.l  d1,d0
        mulu.w  #ROW,d0
        add.l   d0,a1
        move.l  d6,d0
        and.w   #7,d0
        moveq   #7,d7
        sub.w   d0,d7                           ; bit 7 is the leftmost pixel
.down:  bset    d7,(a1)
        lea     ROW(a1),a1
        addq.l  #1,d1
        cmp.l   #H,d1
        blo.s   .down
.next:  addq.l  #1,d6
        cmp.l   #W,d6
        blo     .col
        rts

; D0 = an angle (0–255 a turn) → D0.w = sin · 127
sin127: and.w   #255,d0
        lea     sine,a2
        move.w  (a2,d0.w*2),d0
        rts

; The sky: colour 0 on every line, deep blue at the top to a warm glow low down
make_sky:
        lea     sky_list,a0
        moveq   #0,d6                           ; the line
.line:  move.w  d6,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  d6,d5                           ; how far down: 0 – 255
        lsl.l   #8,d5
        divu.w  #H,d5
        and.l   #$FFFF,d5
        move.l  #$FF,d0                         ; alpha, then red, green and blue shifted in
        moveq   #22,d1                          ; red 22 → 236
        move.w  #214,d2
        bsr.s   .mix
        moveq   #42,d1                          ; green 42 → 160
        moveq   #118,d2
        bsr.s   .mix
        move.w  #96,d1                          ; blue 96 → 120
        moveq   #24,d2
        bsr.s   .mix
        move.l  d0,(a0)+
        addq.w  #1,d6
        cmp.w   #H,d6
        blo.s   .line
        move.w  #COP_END,(a0)+
        rts
.mix:   mulu.w  d5,d2                           ; D0 = D0 << 8 | (D1 + D2 · D5 / 256)
        lsr.l   #8,d2
        add.w   d1,d2
        lsl.l   #8,d0
        move.b  d2,d0
        rts

        data
        include "../demo/tables.i"              ; the sine table

        bss
        even
t:          ds.l    1
sky_list:   ds.l    (H*2)+1
planes:     ds.b    PLANE*3
