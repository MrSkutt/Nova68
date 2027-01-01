; ORBS – 1,440 balls in 1280 × 720 that make a shape in space, turn it, and become another shape.
;
; A ball is a point with three numbers, in 64ths of a pixel. In every frame each one is turned about two axes, and shown as large and as
; far from the middle as it is near (a table has the scale for each depth). Then a wave of swelling goes through the
; shape: a ball is up to a third larger or smaller than its depth says, by where it is in the shape.
;
; The blitter draws them: a copy that leaves out colour 0, made larger or smaller as it copies, from a ball of 64 × 64
; or of 32 × 32. The far ones must be drawn first, and exactly so: two balls that cover each other and change places
; from frame to frame are seen to blink. So the depths are kept in 64ths, and the balls are put in the order of
; their depths in two rounds, by the depth's low byte and then by its high one (a radix sort).
;
; A new shape every few seconds: each ball goes straight to its new place in 64 frames. The shapes are a block, a
; globe, a ring, three spirals, a knot and a sheet.
;
; The tune (tools/assets/examples/asm/orbs/make_song.py) plays all the while, and at each stroke of its kick the
; balls swell a little (ROM_MUSICSYNC).
;
; Two screens take turns: one is shown while the other is drawn. The sky is colour 0, a new colour on every line by the
; line list.
;
; Space or a mouse button: the next shape now. Esc: the end.
;
; The tables, the balls and the shapes are made by tools/assets/examples/asm/orbs/make_data.py.
; Build:  rmac -p -m68040 -i../../../../sdk -o orbs.n68 orbs.s

        include "nova68.i"

SW              equ     1280
SH              equ     720
N               equ     1440                    ; the balls
SHAPES          equ     6
POINTS          equ     N*6                     ; a shape's bytes: three words a ball
BASE            equ     26*16                   ; a ball's size at the scale 1, in 16ths
JUMP            equ     56                      ; and how much larger at a stroke of the kick
KICK            equ     1                       ; the kick: the song's first instrument
HUE_BYTES       equ     (64*64)+(32*32)         ; a colour's two balls
HOLD            equ     280                     ; frames a shape is kept
STEPS           equ     64                      ; and frames to the next (a power of two: STEPS_BITS)
STEPS_BITS      equ     6

        text

start:  move.l  a1,shown                        ; the free RAM after the program: two screens, the balls' places now
        add.l   #SW*SH,a1                       ; and their steps, what is drawn, the sorting, the line list
        move.l  a1,back
        add.l   #SW*SH,a1
        move.l  a1,cur
        add.l   #N*12,a1
        move.l  a1,delta
        add.l   #N*12,a1
        move.l  a1,drawn
        add.l   #N*8,a1
        move.l  a1,counts
        add.l   #1024,a1
        move.l  a1,first
        add.l   #N*2,a1
        move.l  a1,order
        add.l   #N*2,a1
        move.l  a1,list

        lea     VID,a6
        move.w  #3,VID_MODE(a6)                 ; 1280 × 720, a byte a pixel
        move.l  shown,VID_BITMAP(a6)
        lea     VID_PALETTE+(16*4)(a6),a0
        lea     colours,a1
        moveq   #(8*14)-1,d0
.pal:   move.l  (a1)+,(a0)+
        dbf     d0,.pal

        move.l  list,a0                         ; the sky: colour 0 anew on every line
        lea     sky,a1
        moveq   #0,d0
.sky:   move.w  d0,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  (a1)+,(a0)+
        addq.w  #1,d0
        cmp.w   #SH,d0
        bne.s   .sky
        move.w  #COP_END,(a0)
        move.l  list,VID_COPPER(a6)

        move.l  shown,a0
        bsr     clear
        moveq   #0,d0                           ; the first shape
        bsr     shape_set
        move.w  #HOLD,wait
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a6)
        lea     song,a0                         ; the tune, round and round
        moveq   #1,d1
        rom     ROM_MUSICPLAY

frame:  rom     ROM_WAITVBL
        move.l  d0,d7                           ; the frame
        move.l  back,d0                         ; what was drawn is shown, and the other screen drawn on
        move.l  shown,back
        move.l  d0,shown
        move.l  d0,VID+VID_BITMAP
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        bne     quit
        moveq   #0,d0                           ; Space or a button, pressed now: the next shape
        btst    #4,INP+INP_KEYS+5
        bne.s   .down
        tst.w   INP+INP_MOUSE_BTN
        beq.s   .up
.down:  moveq   #1,d0
.up:    move.b  held,d1
        move.b  d0,held
        tst.w   morph
        bne.s   .going
        tst.b   d0
        beq.s   .count
        tst.b   d1
        beq.s   .next
.count: subq.w  #1,wait
        bne.s   .turn
.next:  move.w  shape,d0
        addq.w  #1,d0
        cmp.w   #SHAPES,d0
        bne.s   .known
        moveq   #0,d0
.known: move.w  d0,shape
        bsr     morph_begin
        move.w  #STEPS,morph
        move.w  #HOLD,wait
        bra.s   .turn
.going: bsr     morph_step
        subq.w  #1,morph
.turn:  moveq   #KICK,d1                        ; a stroke of the kick: the balls swell, and sink back
        rom     ROM_MUSICSYNC
        swap    d0
        cmp.w   kicks,d0
        beq.s   .same
        move.w  d0,kicks
        move.w  #JUMP,jump
.same:  move.w  jump,d0
        beq.s   .still
        subq.w  #4,d0
        move.w  d0,jump
.still: bsr     angles
        move.l  back,a0
        bsr     clear
        bsr     place
        bsr     sort
        bsr     draw
        bra     frame

quit:   rom     ROM_MUSICSTOP
        moveq   #0,d1
        rom     ROM_EXIT

; The screen A0 all sky
clear:  move.l  a1,-(sp)
        lea     BLT,a1
        move.l  a0,BLT_DST(a1)
        move.l  #SW,BLT_DST_STRIDE(a1)
        move.w  #SW,BLT_W(a1)
        move.w  #SH,BLT_H(a1)
        move.w  #BLT_8BIT,BLT_FORMAT(a1)
        clr.w   BLT_FLAGS(a1)
        clr.l   BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
        move.l  (sp)+,a1
        rts

; The balls at the places of the shape D0: 64ths of a pixel, and 65,536ths of those
shape_set:
        movem.l d0-d2/a0-a1,-(sp)
        mulu.l  #POINTS,d0
        lea     shapes,a1
        add.l   d0,a1
        move.l  cur,a0
        move.w  #(N*3)-1,d2
.each:  move.w  (a1)+,d1
        swap    d1
        clr.w   d1
        move.l  d1,(a0)+
        dbf     d2,.each
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The steps that take each ball from where it is to its place in the shape D0 in STEPS frames
morph_begin:
        movem.l d0-d2/a0-a2,-(sp)
        mulu.l  #POINTS,d0
        lea     shapes,a1
        add.l   d0,a1
        move.l  cur,a0
        move.l  delta,a2
        move.w  #(N*3)-1,d2
.each:  move.w  (a1)+,d1
        swap    d1
        clr.w   d1
        sub.l   (a0)+,d1
        asr.l   #STEPS_BITS,d1
        move.l  d1,(a2)+
        dbf     d2,.each
        movem.l (sp)+,d0-d2/a0-a2
        rts

; A step on the way
morph_step:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  cur,a0
        move.l  delta,a1
        move.w  #(N*3)-1,d0
.each:  move.l  (a1)+,d1
        add.l   d1,(a0)+
        dbf     d0,.each
        movem.l (sp)+,d0-d1/a0-a1
        rts

; This frame's (D7) turns, the shape's middle on the screen and where the swell is
angles: movem.l d0-d1/a0-a1,-(sp)
        lea     sine,a0
        lea     turn,a1
        move.w  d7,d0                           ; about the y axis: 3 steps a frame
        mulu.w  #3,d0
        bsr     .both
        move.w  d7,d0                           ; about the x axis: 2 steps a frame
        add.w   d0,d0
        bsr     .both
        move.w  d7,d0                           ; the middle: 640 ± 230, 360 ± 34
        add.w   d0,d0
        and.w   #1023,d0
        move.w  (a0,d0.w*2),d0
        muls.w  #230,d0
        add.l   d0,d0
        swap    d0
        add.w   #SW/2,d0
        move.w  d0,(a1)+
        move.w  d7,d0
        mulu.w  #3,d0
        add.w   #300,d0
        and.w   #1023,d0
        move.w  (a0,d0.w*2),d0
        muls.w  #34,d0
        add.l   d0,d0
        swap    d0
        add.w   #SH/2,d0
        move.w  d0,(a1)+
        move.w  d7,d0                           ; the swell: 3 steps a frame
        mulu.w  #3,d0
        move.w  d0,(a1)+
        move.w  jump,d0                         ; the balls' size
        add.w   #BASE,d0
        move.w  d0,(a1)+
        movem.l (sp)+,d0-d1/a0-a1
        rts
.both:  move.w  d0,d1                           ; the cosine and the sine of D0, in 16,384ths, written at A1
        add.w   #256,d1
        and.w   #1023,d1
        move.w  (a0,d1.w*2),d1
        asr.w   #1,d1
        move.w  d1,(a1)+
        and.w   #1023,d0
        move.w  (a0,d0.w*2),d0
        asr.w   #1,d0
        move.w  d0,(a1)+
        rts

; Each ball turned and placed: where on the screen, how large and how far away, written at `drawn` (the address from
; the screen's start, the size, the depth), and the depths' low and high bytes counted for the sorting
place:  movem.l d0-d7/a0-a6,-(sp)
        move.l  counts,a5
        move.l  a5,a0
        move.w  #256-1,d0
.empty: clr.l   (a0)+
        dbf     d0,.empty
        move.l  cur,a0
        move.l  drawn,a1
        lea     scales,a2
        lea     swell,a4
        lea     turn,a6
        move.w  #N-1,d6
.ball:  move.w  (a0),d0                         ; D0, D1, D2 = where it is in the shape, in 64ths
        move.w  4(a0),d1
        move.w  8(a0),d2
        lea     12(a0),a0
        move.w  d1,d7                           ; D7 = its swell, by how high in the shape it is
        asr.w   #6,d7
        add.w   T_SWELL(a6),d7
        and.w   #255,d7
        move.w  (a4,d7.w*2),d7
        move.w  d0,d3                           ; about the y axis
        muls.w  T_COSY(a6),d3
        move.w  d2,d4
        muls.w  T_SINY(a6),d4
        add.l   d4,d3
        muls.w  T_COSY(a6),d2
        muls.w  T_SINY(a6),d0
        sub.l   d0,d2
        asl.l   #2,d3
        swap    d3                              ; D3 = x
        asl.l   #2,d2
        swap    d2
        move.w  d1,d4                           ; about the x axis
        muls.w  T_COSX(a6),d4
        move.w  d2,d5
        muls.w  T_SINX(a6),d5
        sub.l   d5,d4
        muls.w  T_SINX(a6),d1
        muls.w  T_COSX(a6),d2
        add.l   d1,d2
        asl.l   #2,d4
        swap    d4                              ; D4 = y
        asl.l   #2,d2
        swap    d2                              ; D2 = z: how far away, in 64ths
        move.w  d2,d5
        asr.w   #6,d5
        move.w  (a2,d5.w*2),d5                  ; D5 = the scale there, in 256ths
        muls.w  d5,d3                           ; (64ths by 256ths: 14 bits down)
        asl.l   #2,d3
        swap    d3
        add.w   T_X(a6),d3
        muls.w  d5,d4
        asl.l   #2,d4
        swap    d4
        add.w   T_Y(a6),d4
        mulu.w  T_BASE(a6),d5                   ; its size: by its depth, and by the swell
        lsr.l   #8,d5
        mulu.w  d7,d5
        lsr.l   #8,d5
        lsr.w   #4,d5
        move.w  d5,d0                           ; its top left corner
        lsr.w   #1,d0
        sub.w   d0,d3
        sub.w   d0,d4
        mulu.w  #SW,d4
        ext.l   d3
        add.l   d3,d4
        move.l  d4,(a1)+
        move.w  d5,(a1)+
        add.w   #16384,d2                       ; its depth from 0: the nearest the least
        move.w  d2,(a1)+
        moveq   #0,d0
        move.b  d2,d0
        addq.w  #1,(a5,d0.w*4)
        lsr.w   #8,d2
        addq.w  #1,2(a5,d2.w*4)
        dbf     d6,.ball
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The balls in the order of their depths, written at `order`: the nearest first
sort:   movem.l d0-d3/a0-a3,-(sp)
        move.l  counts,a0                       ; how many of each byte → where the first of them goes
        moveq   #2-1,d3
.round: moveq   #0,d0
        move.w  #256-1,d1
.sum:   move.w  (a0),d2
        move.w  d0,(a0)
        addq.l  #4,a0
        add.w   d2,d0
        dbf     d1,.sum
        lea     2-(256*4)(a0),a0                ; (the high bytes' are the second word of each four)
        dbf     d3,.round
        move.l  counts,a0                       ; by the low byte, into `first`
        move.l  drawn,a1
        move.l  first,a2
        moveq   #0,d0
.low:   moveq   #0,d1
        move.b  7(a1,d0.w*8),d1
        move.w  (a0,d1.w*4),d2
        addq.w  #1,(a0,d1.w*4)
        move.w  d0,(a2,d2.w*2)
        addq.w  #1,d0
        cmp.w   #N,d0
        bne.s   .low
        move.l  order,a3                        ; and those, as they lie, by the high byte, into `order`
        move.w  #N-1,d3
.high:  move.w  (a2)+,d0
        moveq   #0,d1
        move.b  6(a1,d0.w*8),d1
        move.w  2(a0,d1.w*4),d2
        addq.w  #1,2(a0,d1.w*4)
        move.w  d0,(a3,d2.w*2)
        dbf     d3,.high
        movem.l (sp)+,d0-d3/a0-a3
        rts

; The balls drawn on the screen `back`, from the farthest: `order` from its end
draw:   movem.l d0-d7/a0-a5,-(sp)
        lea     BLT,a4
        move.l  #SW,BLT_DST_STRIDE(a4)
        move.w  #BLT_8BIT,BLT_FORMAT(a4)
        move.w  #BLT_MASK,BLT_FLAGS(a4)
        clr.l   BLT_MASK_COLOR(a4)
        move.l  order,a3
        lea     N*2(a3),a3
        move.l  drawn,a1
        lea     hues,a5
        lea     pictures,a2
        move.l  back,d7
        move.w  #N-1,d6
.each:  move.w  -(a3),d0
        lea     (a1,d0.w*8),a0
        move.l  (a0)+,d1
        add.l   d7,d1
        move.l  d1,BLT_DST(a4)
        move.w  (a0)+,d2                        ; D2 = its size
        move.w  d2,BLT_W(a4)
        move.w  d2,BLT_H(a4)
        moveq   #0,d3
        move.b  (a5,d0.w),d3
        move.l  (a2,d3.w*4),d3                  ; its colour's ball of 64 × 64, or the one of 32 × 32 after it
        moveq   #64,d4
        cmp.w   #32,d2
        bhi.s   .large
        add.l   #64*64,d3
        moveq   #32,d4
.large: move.l  d3,BLT_SRC(a4)
        move.l  d4,BLT_SRC_STRIDE(a4)
        move.w  d4,BLT_SRC_W(a4)
        move.w  d4,BLT_SRC_H(a4)
        move.l  #BLT_COPY,BLT_CMD(a4)
        dbf     d6,.each
.busy:  btst    #0,BLT_CMD+3(a4)                ; the last one
        bne.s   .busy
        movem.l (sp)+,d0-d7/a0-a5
        rts

        data

T_COSY          equ     0                       ; `turn`: the frame's cosines and sines, in 16,384ths
T_SINY          equ     2
T_COSX          equ     4
T_SINX          equ     6
T_X             equ     8                       ; the shape's middle on the screen
T_Y             equ     10
T_SWELL         equ     12                      ; where the swell is
T_BASE          equ     14                      ; a ball's size at the scale 1, in 16ths

pictures:       dc.l    orbs,orbs+HUE_BYTES,orbs+(2*HUE_BYTES),orbs+(3*HUE_BYTES)
                dc.l    orbs+(4*HUE_BYTES),orbs+(5*HUE_BYTES),orbs+(6*HUE_BYTES),orbs+(7*HUE_BYTES)

        include "tables.i"

orbs:   incbin  "balls.bin"
shapes: incbin  "shapes.bin"
        even
song:   incbin  "orbs.n68s"
        even

        bss

shown:          ds.l    1                       ; the screen shown
back:           ds.l    1                       ; and the one drawn on
cur:            ds.l    1                       ; the balls' places now: x, y, z, a long each
delta:          ds.l    1                       ; their steps to the next shape
drawn:          ds.l    1                       ; what is drawn: address, size, depth
counts:         ds.l    1                       ; the sorting: for each byte, how many low ones and how many high
first:          ds.l    1                       ; the balls by their low bytes
order:          ds.l    1                       ; the balls by their depths
list:           ds.l    1                       ; the line list
turn:           ds.w    8
shape:          ds.w    1                       ; the shape they make, or are on the way to
wait:           ds.w    1                       ; frames until the next
morph:          ds.w    1                       ; frames left of the way
jump:           ds.w    1                       ; what is left of the kick's swelling
kicks:          ds.w    1                       ; the kick's strokes so far
held:           ds.b    1                       ; Space or a button is down
                ds.b    1
