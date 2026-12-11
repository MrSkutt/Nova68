; Copper chunky: a screen of colours with no bitmap at all, the old Amiga trick.
;
; The line list changes the backdrop every eight pixels along every line (COP_HPOS gives
; the place on the line where the next entry happens), so the screen is a grid of 40 × 45
; cells of 8 × 4 pixels, each any of 16.7 million colours. The CPU only works out the
; cells' colours, a plasma, and writes them into the list; the drawing costs it nothing.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o chunky.n68 chunky.s

        include "nova68.i"

COLS            equ     40                      ; 320 / 8
ROWS            equ     45                      ; 180 / 4
CELL_W          equ     8
CELL_H          equ     4
ENTRIES         equ     COLS*2                  ; per line: a position and a colour per cell

        text
start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180, no bitmap: the backdrop is the picture
        bsr     make_palette
        move.l  #list,VID_COPPER(a5)
        move.w  #VID_CTRL_COPPER,VID_CTRL(a5)

.frame: bsr     plasma                          ; the cells' colours …
        bsr     build                           ; … into the line list
        rom     ROM_WAITVBL
        addq.l  #1,t
        bra.s   .frame

; cell(x, y) = colours[ sin(x·6 + t) + sin(y·9 − t·2) + sin((x + y)·4 + t·3) ] (sums of the
; sine table, wrapped into the 256 colours)
plasma: lea     cells,a0
        lea     sine,a1
        lea     colours,a2
        move.l  t,d6
        moveq   #0,d7                           ; the row
.row:   moveq   #0,d5                           ; the column
.col:   move.w  d5,d0                           ; sin(x·6 + t)
        mulu.w  #6,d0
        add.w   d6,d0
        and.w   #255,d0
        move.w  (a1,d0.w*2),d1
        move.w  d7,d0                           ; + sin(y·9 − 2t)
        mulu.w  #9,d0
        sub.w   d6,d0
        sub.w   d6,d0
        and.w   #255,d0
        add.w   (a1,d0.w*2),d1
        move.w  d5,d0                           ; + sin((x + y)·4 + 3t)
        add.w   d7,d0
        lsl.w   #2,d0
        move.w  d6,d2
        mulu.w  #3,d2
        add.w   d2,d0
        and.w   #255,d0
        add.w   (a1,d0.w*2),d1                  ; −381 … 381
        add.w   #381,d1
        mulu.w  #3,d1                           ; a little over three turns of the colours
        lsr.l   #3,d1
        add.w   d6,d1                           ; and slowly round
        and.w   #255,d1
        move.l  (a2,d1.w*4),(a0)+
        addq.w  #1,d5
        cmp.w   #COLS,d5
        blo.s   .col
        addq.w  #1,d7
        cmp.w   #ROWS,d7
        blo.s   .row
        rts

; The line list: on every line the first cell's colour at its start, then for each next
; cell its place and its colour
build:  lea     list,a0
        lea     cells,a1
        moveq   #0,d7                           ; the line
.line:  move.l  d7,d0                           ; the row of cells this line is in
        lsr.l   #2,d0
        mulu.w  #COLS*4,d0
        lea     (a1,d0.l),a2
        move.w  d7,(a0)+                        ; the first cell, at the line's start
        move.w  #VID_BACKDROP,(a0)+
        move.l  (a2)+,(a0)+
        moveq   #CELL_W,d1                      ; then each next one, at its x
        moveq   #COLS-2,d2
.cell:  move.w  d7,(a0)+
        move.w  #COP_HPOS,(a0)+
        move.l  d1,(a0)+
        move.w  d7,(a0)+
        move.w  #VID_BACKDROP,(a0)+
        move.l  (a2)+,(a0)+
        addq.l  #CELL_W,d1
        dbf     d2,.cell
        addq.w  #1,d7
        cmp.w   #ROWS*CELL_H,d7
        blo.s   .line
        move.w  #COP_END,(a0)+
        rts

; 256 colours in a loop: deep blue, teal, a warm sand, rose and plum, mixed smoothly
; (each channel a cosine: 0.5 + 0.5 · cos(2π (t + phase)))
make_palette:
        lea     colours,a0
        lea     sine,a1
        moveq   #0,d7
.c:     moveq   #0,d0
        move.l  d7,d1                           ; red:   phase 0.0
        bsr.s   .channel
        move.l  d7,d1                           ; green: phase 0.15
        add.w   #38,d1
        bsr.s   .channel
        move.l  d7,d1                           ; blue:  phase 0.3
        add.w   #77,d1
        bsr.s   .channel
        or.l    #$FF000000,d0
        move.l  d0,(a0)+
        addq.w  #1,d7
        cmp.w   #256,d7
        blo.s   .c
        rts
.channel:                                       ; D0 = D0 << 8 | 40 + (cos · 100 + 100) · 0.8
        add.w   #64,d1                          ; cos from sin
        and.w   #255,d1
        move.w  (a1,d1.w*2),d1                  ; −127 … 127
        add.w   #127,d1
        mulu.w  #172,d1
        lsr.l   #8,d1                           ; 0 … 170
        add.w   #40,d1                          ; 40 … 210: no harsh black or white
        lsl.l   #8,d0
        or.b    d1,d0
        rts

        data
        include "../demo/tables.i"              ; the sine table

        bss
        even
t:          ds.l    1
colours:    ds.l    256
cells:      ds.l    COLS*ROWS
list:       ds.b    (ROWS*CELL_H*ENTRIES*8)+8
