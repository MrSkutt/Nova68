; Bitplanes: three silhouettes, mountains, hills and a forest, each in a bitplane of its
; own and each scrolled at its own speed with VID_PLANESCROLL, over a sky from the line list.
;
; The planes lie one after the other in memory, each a picture of one bit a pixel. Plane k
; gives bit k of the colour, so where planes overlap their bits add up: colour 1 is the
; mountains alone, 3 the mountains and the hills, 7 all three. The palette decides what an
; overlap looks like. Here the line list works out all eight colours on every line: the sky,
; and the planes laid over it one by one, the furthest first, each see-through. So you see
; the mountains through the hills and both through the forest, and as the planes scroll at
; their own speeds the overlaps move. (With colours 4–7 all the forest's colour, the
; forest would be solid in front instead.)
;
; Each plane is 1280 pixels wide, twice the screen, and the same again after 640 pixels,
; so its scroll can go round and round; VID_MODULO skips the part of each line not shown.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o planes.n68 planes.s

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

        ; the three silhouettes: D2 = the top's middle line, D3–D5 = how much the waves move it
        ; (their tops cross now and then, so that each is seen through the one in front)
        lea     planes,a0
        move.l  #170,d2
        moveq   #46,d3                          ; long waves
        moveq   #14,d4
        moveq   #0,d5
        bsr     silhouette
        lea     planes+PLANE,a0
        move.l  #214,d2
        moveq   #42,d3
        moveq   #12,d4
        moveq   #0,d5
        bsr     silhouette
        lea     planes+(2*PLANE),a0
        move.l  #252,d2
        moveq   #30,d3
        moveq   #8,d4
        moveq   #14,d5                          ; and the tree tops
        bsr     silhouette

        bsr     make_colours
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

; The colours of every line: colour 0 the sky, deep blue at the top to a warm glow low down,
; and 1–7 the planes laid over it, the furthest first, each covering only part of what is
; behind it: where planes overlap, both show
make_colours:
        lea     sky_list,a0
        moveq   #0,d6                           ; the line
.line:  move.l  d6,d5                           ; how far down: 0 – 255
        lsl.l   #8,d5
        divu.w  #H,d5
        and.l   #$FFFF,d5
        move.w  #214,d1                         ; the sky: red 22 → 236
        mulu.w  d5,d1
        lsr.l   #8,d1
        add.w   #22,d1
        moveq   #118,d2                         ; green 42 → 160
        mulu.w  d5,d2
        lsr.l   #8,d2
        add.w   #42,d2
        moveq   #24,d3                          ; blue 96 → 120
        mulu.w  d5,d3
        lsr.l   #8,d3
        add.w   #96,d3
        moveq   #0,d7                           ; the colour, 0–7: which planes are there
.colour:
        movem.w d1-d3,-(sp)                     ; (the sky, for the next colour)
        lea     layers(pc),a1
        moveq   #0,d4                           ; the plane
.plane: btst    d4,d7
        beq.s   .notin
        move.w  (a1),d0                         ; in it: its colour over what is behind,
        sub.w   d1,d0                           ; as much as its cover says
        muls.w  6(a1),d0
        asr.l   #8,d0
        add.w   d0,d1
        move.w  2(a1),d0
        sub.w   d2,d0
        muls.w  6(a1),d0
        asr.l   #8,d0
        add.w   d0,d2
        move.w  4(a1),d0
        sub.w   d3,d0
        muls.w  6(a1),d0
        asr.l   #8,d0
        add.w   d0,d3
.notin: addq.l  #8,a1
        addq.w  #1,d4
        cmp.w   #3,d4
        blo.s   .plane
        move.w  d6,(a0)+                        ; on this line, colour D7 …
        move.w  d7,d0
        lsl.w   #2,d0
        add.w   #VID_PALETTE,d0
        move.w  d0,(a0)+
        move.l  #$FF,d0                         ; … = $FF, red, green, blue
        lsl.l   #8,d0
        move.b  d1,d0
        lsl.l   #8,d0
        move.b  d2,d0
        lsl.l   #8,d0
        move.b  d3,d0
        move.l  d0,(a0)+
        movem.w (sp)+,d1-d3
        addq.w  #1,d7
        cmp.w   #8,d7
        blo.s   .colour
        addq.w  #1,d6
        cmp.w   #H,d6
        blo     .line
        move.w  #COP_END,(a0)+
        rts

; each plane's colour (red, green, blue) and how much of what is behind it covers (0–256),
; the furthest first
layers: dc.w    124,100,224,120                 ; the mountains: violet, under half
        dc.w    30,190,150,130                  ; the hills: teal, half
        dc.w    10,100,52,165                   ; the forest: green, the most

        data
        include "../demo/tables.i"              ; the sine table

        bss
        even
t:          ds.l    1
sky_list:   ds.l    (H*8*2)+1                   ; eight colours a line
planes:     ds.b    PLANE*3
