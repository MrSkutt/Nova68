; land.i – Skylark's land: tiles with a height at each corner, drawn from the furthest to the nearest, so that what is nearer
; covers what is behind it. Every tile is two flat triangles; what stands on it (trees, houses, a ring) is drawn right
; after it, before the tiles in front of it. No depth is kept for each pixel, so a pixel costs next to nothing.
;
; The sea is not drawn at all. It is level, so how far away it is depends on the line alone: it is colour 0, like the sky,
; and the line list gives colour 0 another colour on every line (sky, in skylark.s).
;
; The room is solid.i's: x to the east, y to the north, z up. The map is MAP tiles each way and goes round. It is kept twice
; each way in memory, so that no tile that is seen from the middle of it needs to be looked up round the edge.
;
;       bsr     land_init               ; once
;       bsr     land                    ; the page at page, seen from cam_x, cam_y, cam_z, looking along cam_yaw with
;                                       ;   the horizon on the line horizon

TILE            equ     16384                   ; a tile's side
MAP             equ     128                     ; tiles each way
WIDE            equ     256                     ; … and in memory
LENS            equ     560                     ; what is as far away as it is wide is so many pixels wide
REACH           equ     24                      ; so many tiles away one sees, …
REACH_LEAST     equ     11                      ; … or fewer, when there is much to draw: reach says how many. The haze and
                                                ;   the trees go by it, so that the land always ends in the haze
CLOSE           equ     10000                   ; nearer than this a corner may be too far outside the screen to be used as
                                                ;   it is: its tile is cut at the screen's sides first
CUT             equ     1000                    ; and nothing nearer than this is drawn

V_X             equ     0                       ; a corner on the screen, in sixteenths of a pixel …
V_Y             equ     4
V_D             equ     8                       ; … how far away it is, how far to the right and how far below the eye
V_S             equ     12
V_Z             equ     16
V_C             equ     20                      ; where it is outside: 1 left, 2 right, 4 below, 8 above, 16 too near for V_X
V_SIZE          equ     24                      ;   and V_Y, 32 behind, 64 far to a side
OUTSIDE         equ     $FFAF                   ; (what a tile's corners may have in common only if nothing of it is seen)
ROWS            equ     48                      ; rows of tiles at most
ACROSS          equ     160                     ; corners in a row, the one at the camera's tile in the middle
MOST            equ     (ACROSS/2)-6

LAND            equ     8                       ; the land's first colour, and how many there are …
SHADES          equ     28                      ; … for each of the distances
PINE            equ     21                      ; (their places among them)
WOOD            equ     23
WALL            equ     24
ROOF            equ     26

RING            equ     64                      ; on a tile: from here on, a ring
HOUSE           equ     32
WINDOW          equ     $80                     ; a shade of its own: dark by day and lit, or not, when the lamps are
PENNANT         equ     $F1                     ; from $F0 on the palette's own colours
LAMP_INK        equ     $F0

        text
land_init:
        movem.l d0-d3/a0-a3,-(sp)
        lea     height_map,a0                   ; the maps, twice each way
        lea     heights,a1
        lea     tile_map,a2
        lea     tiles,a3
        moveq   #0,d3                           ; D3 the row
.row:   move.l  d3,d0
        and.l   #MAP-1,d0
        lsl.l   #7,d0
        moveq   #0,d2
.tile:  move.l  d2,d1
        and.l   #MAP-1,d1
        add.l   d0,d1
        move.w  (a0,d1.l*2),(a1)+
        move.l  (a2,d1.l*4),(a3)+
        addq.l  #1,d2
        cmp.l   #WIDE,d2
        blo.s   .tile
        addq.l  #1,d3
        cmp.l   #WIDE,d3
        blo.s   .row
        lea     over,a0                         ; 2³¹ / n
        move.l  #$7FFFFFFF,(a0)+
        move.l  #$7FFFFFFF,(a0)+
        moveq   #2,d1
.over:  move.l  #$80000000,d0
        divu.l  d1,d0
        move.l  d0,(a0)+
        addq.l  #1,d1
        cmp.l   #OVERS,d1
        blo.s   .over
        lea     fours,a0                        ; each colour four times
        moveq   #0,d0
.four:  move.l  d0,(a0)+
        add.l   #$01010101,d0
        bcc.s   .four
        lea     row_at,a0                       ; where each line is on a page
        moveq   #0,d0
        move.w  #SH-1,d1
.line:  move.l  d0,(a0)+
        add.l   #SW,d0
        dbf     d1,.line
        lea     haze,a0                         ; how far away (eighths of a tile) → the colours for that, a table for
        moveq   #REACH_LEAST,d3                 ;   each reach
.reach: moveq   #0,d1
.far:   lea     haze_from,a1
        moveq   #LAND-SHADES,d0
.step:  add.b   #SHADES,d0
        moveq   #0,d2
        move.b  (a1)+,d2                        ; (in 32nds of the reach)
        mulu.w  d3,d2
        lsr.w   #2,d2
        cmp.w   d2,d1
        bhs.s   .step
        move.b  d0,(a0)+
        addq.w  #1,d1
        cmp.w   #256,d1
        blo.s   .far
        addq.w  #1,d3
        cmp.w   #REACH,d3
        bls.s   .reach
        lea     sizes,a0                        ; how large what is so many eighths of a tile away is: LENS · 16 / that,
        move.w  #$FFFF,(a0)+                    ;   65536 times
        moveq   #1,d1
.size:  move.l  #LENS*512,d0
        divu.l  d1,d0
        cmp.l   #$FFFF,d0
        bls.s   .word
        move.l  #$FFFF,d0
.word:  move.w  d0,(a0)+
        addq.w  #1,d1
        cmp.w   #320,d1
        blo.s   .size
        movem.l (sp)+,d0-d3/a0-a3
        rts

; ── The land ───────────────────────────────────────────────────────────────────

land:   movem.l d0-d7/a0-a6,-(sp)
        move.l  reach,d0
        move.l  d0,d1
        sub.l   #REACH_LEAST,d1
        lsl.l   #8,d1
        add.l   #haze,d1
        move.l  d1,haze_here
        mulu.w  #11,d0                          ; (eighths of a tile: from 11 / 16 on fewer trees, from 14 / 16 none)
        lsr.w   #1,d0
        move.w  d0,trees_few
        move.l  reach,d0
        mulu.w  #7,d0
        move.w  d0,trees_end
        bsr     whole_turn
        ; Which way is one looking? The map is walked as if it were turned a quarter, a half or three quarters round, so that
        ; the way ahead is always within 45 degrees of along its rows' order
        moveq   #0,d0
        move.w  cam_yaw,d0
        move.w  d0,d2
        add.w   #$2000,d0
        rol.w   #2,d0
        and.w   #3,d0
        move.l  d0,quarter
        move.w  d0,d1
        ror.w   #2,d1
        sub.w   d1,d2
        ext.l   d2                              ; what is left, −$2000 … $1FFF
        fmove.l d2,fp0
        fmul.d  so_angle,fp0
        fcos.x  fp0,fp1
        fsin.x  fp0,fp0
        fmove.d fp0,turn_sin
        fmove.d fp1,turn_cos
        ; the corner behind the camera's tile, to its left, and how far from there it is: D4 ahead, D5 to the right
        move.l  cam_x,d4
        move.l  cam_y,d5
        moveq   #14,d3
        move.l  d4,d6
        lsr.l   d3,d6
        add.l   #MAP-(WIDE/4),d6                ; (the one of the two that has as much on both sides)
        and.l   #MAP-1,d6
        add.l   #WIDE/4,d6
        move.l  d5,d7
        lsr.l   d3,d7
        add.l   #MAP-(WIDE/4),d7
        and.l   #MAP-1,d7
        add.l   #WIDE/4,d7
        lsl.l   #8,d7
        add.l   d7,d6                           ; D6 its number
        and.l   #TILE-1,d4
        and.l   #TILE-1,d5
        tst.w   d0
        beq.s   .north
        cmp.w   #2,d0
        blo.s   .west
        beq.s   .south
        add.l   #WIDE,d6                        ; east: y goes to the left
        neg.l   d5
        add.l   #TILE,d5
        bra.s   .placed
.west:  addq.l  #1,d6
        neg.l   d4
        add.l   #TILE,d4
        bra.s   .placed
.south: add.l   #WIDE+1,d6
        neg.l   d4
        add.l   #TILE,d4
        neg.l   d5
        add.l   #TILE,d5
.north: exg     d4,d5
.placed:
        move.l  d4,ahead
        move.l  d5,aside
        move.l  d6,first
        mulu.w  #12,d0
        lea     quarters,a0
        add.l   d0,a0
        move.l  (a0)+,step_ahead
        move.l  (a0)+,step_aside
        move.l  (a0)+,step_tile
        bsr     find_rows
        ; the corners of the furthest row, and then row by row towards us: its corners, and the tiles between them
        ; and the row before
        move.l  #points_1,near_row
        move.l  #points_2,far_row
        move.l  rows,row
        bsr     row_points
.rows:  subq.l  #1,row
        bmi.s   .done
        move.l  near_row,d0
        move.l  far_row,near_row
        move.l  d0,far_row
        bsr     row_points
        bsr     row_tiles
        bra.s   .rows
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The camera's own turn, for what has places in the room, and which side of things the light is on
whole_turn:
        move.w  cam_yaw,d0
        ext.l   d0
        fmove.l d0,fp0
        fmul.d  so_angle,fp0
        fcos.x  fp0,fp1
        fsin.x  fp0,fp0
        fmove.d fp0,cam_sin
        fmove.d fp1,cam_cos
        move.w  cam_yaw,d0
        sub.w   #SUN_AT,d0
        move.l  #((PINE+1)<<16)|PINE,d1         ; lit from the left
        tst.w   d0
        bmi.s   .left
        swap    d1
.left:  move.l  d1,pine_inks
        rts

; Which tiles one sees: for each row from the camera's on the first and the last to the side. In a row M tiles ahead they are
; between two lines from the eye, and no further away than REACH
find_rows:
        fmove.d turn_sin,fp0
        fmove.d turn_cos,fp1
        fmove.x fp1,fp2                         ; to the right as far as M · (h·cos − sin) / (cos + h·sin) …
        fmul.d  half,fp2
        fmove.x fp0,fp3
        fmul.d  half,fp3
        fmove.x fp2,fp4
        fsub.x  fp0,fp4
        fmove.x fp1,fp5
        fadd.x  fp3,fp5
        fdiv.x  fp5,fp4
        fmul.d  one16,fp4                       ; FP4, in 16.16
        fmove.x fp2,fp6                         ; … to the left −M · (h·cos + sin) / (cos − h·sin)
        fadd.x  fp0,fp6
        fmove.x fp1,fp5
        fsub.x  fp3,fp5
        fdiv.x  fp5,fp6
        fmul.d  one16,fp6
        fneg.x  fp6,fp6                         ; FP6
        fabs.x  fp3,fp3                         ; the last row: REACH · (cos + h·|sin|)
        fadd.x  fp1,fp3
        fmul.l  reach,fp3
        fmove.l fp3,d0
        addq.l  #2,d0
        cmp.l   #ROWS-2,d0
        ble.s   .few
        moveq   #ROWS-2,d0
.few:   move.l  d0,rows
        move.l  aside,d1
        lsl.l   #2,d1                           ; (16.16)
        fmove.l d1,fp7
        move.l  #TILE,d2                        ; the first row's M: 1 − ahead
        sub.l   ahead,d2
        lsl.l   #2,d2
        fmove.l d2,fp2
        fdiv.d  one16,fp2                       ; FP2
        moveq   #0,d6                           ; no further than REACH: (M·cos − REACH) / sin is the last to the right if sin
        fabs.x  fp0,fp3                         ;   is less than 0, the first to the left if it is more, and if it is about 0
        fcmp.d  little,fp3                      ;   the last row is enough
        fblt    .ahead
        moveq   #1,d6
        fcmp.d  zero,fp0
        fbgt    .cut
        moveq   #-1,d6
.cut:   fmove.x fp2,fp3
        fmul.x  fp1,fp3
        fsub.l  reach,fp3
        fdiv.x  fp0,fp3
        fmul.d  one16,fp3
        fadd.x  fp7,fp3                         ; FP3 there, in the first row
        fdiv.x  fp0,fp1
        fmul.d  one16,fp1                       ; FP1 a row's step
.ahead: fmove.x fp2,fp0
        fmul.x  fp4,fp0
        fadd.x  fp7,fp0                         ; FP0 the right side, FP2 the left
        fmul.x  fp6,fp2
        fadd.x  fp7,fp2
        lea     seen,a0
        clr.l   (a0)+                           ; the camera's own
        clr.l   (a0)+
        move.l  rows,d7
        subq.l  #1,d7
.row:   fmove.l fp2,d0
        swap    d0
        ext.l   d0
        fmove.l fp0,d1
        swap    d1
        ext.l   d1
        tst.w   d6
        beq.s   .whole
        fmove.l fp3,d2
        swap    d2
        ext.l   d2
        fadd.x  fp1,fp3
        tst.w   d6
        bmi.s   .right
        cmp.l   d2,d0
        bge.s   .whole
        move.l  d2,d0
        bra.s   .whole
.right: cmp.l   d2,d1
        ble.s   .whole
        move.l  d2,d1
.whole: cmp.l   d0,d1                           ; (none)
        bge.s   .some
        moveq   #MOST,d0
        moveq   #-MOST,d1
.some:  cmp.l   #-MOST,d0
        bge.s   .left
        moveq   #-MOST,d0
.left:  cmp.l   #MOST,d1
        ble.s   .put
        moveq   #MOST,d1
.put:   move.l  d0,(a0)+
        move.l  d1,(a0)+
        fadd.x  fp4,fp0
        fadd.x  fp6,fp2
        dbf     d7,.row
        ; the tiles between two rows: from the first to the last of either
        lea     seen,a0
        lea     row_seen,a1
        moveq   #MOST,d0
        move.l  d0,(a1)+                        ; (none before the first)
        neg.l   d0
        move.l  d0,(a1)+
        move.l  rows,d7
        subq.l  #1,d7
.pair:  movem.l (a0),d0-d3
        addq.l  #8,a0
        cmp.l   d2,d0
        ble.s   .first
        move.l  d2,d0
.first: cmp.l   d3,d1
        bge.s   .last
        move.l  d3,d1
.last:  move.l  d0,(a1)+
        move.l  d1,(a1)+
        dbf     d7,.pair
        moveq   #MOST,d0                        ; (and none after the last)
        move.l  d0,(a1)+
        neg.l   d0
        move.l  d0,(a1)+
        rts

; The corners of the row row → near_row
row_points:
        move.l  row,d7
        lea     row_seen,a0
        lea     (a0,d7.l*8),a0
        movem.l (a0),d0-d3                      ; what the tiles before it and those after it need
        cmp.l   d2,d0
        ble.s   .first
        move.l  d2,d0
.first: cmp.l   d3,d1
        bge.s   .last
        move.l  d3,d1
.last:  move.l  d1,d5
        sub.l   d0,d5
        bmi     .done                           ; (none)
        addq.l  #1,d5                           ; D5 how many, less one
        move.l  d0,d4                           ; D4 the first
        move.l  near_row,a2
        move.l  d4,d1
        add.l   #ACROSS/2,d1
        mulu.w  #V_SIZE,d1
        add.l   d1,a2                           ; A2 where they go
        move.l  step_ahead,d1
        muls.l  d7,d1
        add.l   first,d1
        move.l  step_aside,d2
        move.l  d2,d3
        add.l   d3,d3
        move.l  d3,a3                           ; A3 from one height to the next
        muls.l  d4,d2
        add.l   d2,d1
        lea     heights,a0
        lea     (a0,d1.l*2),a0                  ; A0 the heights
        moveq   #14,d3
        move.l  d7,d1
        lsl.l   d3,d1
        sub.l   ahead,d1
        fmove.l d1,fp2                          ; so far ahead …
        move.l  d4,d1
        lsl.l   d3,d1
        sub.l   aside,d1
        fmove.l d1,fp3                          ; … and to the right
        fmove.d turn_sin,fp4
        fmove.d turn_cos,fp5
        fmove.x fp2,fp0                         ; FP0 how far away the way one looks: M · cos − P · sin
        fmul.x  fp5,fp0
        fmove.x fp3,fp6
        fmul.x  fp4,fp6
        fsub.x  fp6,fp0
        fmove.x fp3,fp1                         ; FP1 how far to the right: P · cos + M · sin
        fmul.x  fp5,fp1
        fmul.x  fp4,fp2
        fadd.x  fp2,fp1
        fmul.l  #-TILE,fp4                      ; FP4, FP5: and a tile further to the right
        fmove.x fp4,fp3
        fmul.l  #TILE,fp5
        fmove.x fp5,fp4
        fmove.l #LENS*16,fp7
        move.l  cam_z,d6
        move.l  horizon,d7
        lsl.l   #4,d7
.point: move.w  (a0),d4
        ext.l   d4
        add.l   a3,a0
        move.l  d6,d2
        sub.l   d4,d2                           ; D2 how far below the eye
        fmove.l fp0,d3                          ; D3 how far away
        fmove.l fp1,d1                          ; D1 how far to the right
        move.w  d5,-(sp)
        moveq   #0,d5
        cmp.l   #CLOSE,d3
        blt     .close
        fmove.x fp7,fp5
        fdiv.x  fp0,fp5
        fmove.x fp5,fp6
        fmul.x  fp1,fp6
        fmove.l fp6,d0
        add.l   #SW*8,d0                        ; D0 and D4 on the screen
        fmul.l  d2,fp5
        fmove.l fp5,d4
        add.l   d7,d4
        tst.l   d0
        bpl.s   .in
        moveq   #1,d5
.in:    cmp.l   #SW*16,d0
        ble.s   .in_2
        addq.w  #2,d5
.in_2:  tst.l   d4
        bpl.s   .in_3
        addq.w  #8,d5
.in_3:  cmp.l   #SH*16,d4
        ble.s   .in_4
        addq.w  #4,d5
.in_4:  tst.w   d5
        beq.s   .put
        cmp.l   #-3000,d0
        blt.s   .side
        cmp.l   #(SW*16)+3000,d0
        bgt.s   .side
        cmp.l   #16000,d4                       ; (too far outside for words)
        bgt.s   .wide
        cmp.l   #-16000,d4
        bge.s   .put
.wide:  add.w   #16,d5
        bra.s   .put
.side:  add.w   #64,d5
        cmp.l   #16000,d0                       ; (too far outside for words)
        bgt.s   .wide
        cmp.l   #-16000,d0
        blt.s   .wide
        cmp.l   #16000,d4
        bgt.s   .wide
        cmp.l   #-16000,d4
        blt.s   .wide
.put:   move.l  d0,(a2)+
        move.l  d4,(a2)+
        move.l  d3,(a2)+
        move.l  d1,(a2)+
        move.l  d2,(a2)+
        move.l  d5,(a2)+
        move.w  (sp)+,d5
        fadd.x  fp3,fp0
        fadd.x  fp4,fp1
        dbf     d5,.point
.done:  rts
.close: moveq   #16,d5                          ; too near: is it to the left of what one sees, 7·s < −4·d, or to the
        move.l  d1,d0                           ;   right? (320 / LENS is 4 / 7)
        lsl.l   #3,d0
        sub.l   d1,d0
        move.l  d3,d4
        lsl.l   #2,d4
        add.l   d4,d0
        bpl.s   .not_left
        addq.w  #1,d5
.not_left:
        add.l   d4,d4
        sub.l   d4,d0
        ble.s   .not_right
        addq.w  #2,d5
.not_right:
        cmp.l   #CUT,d3
        bge.s   .put
        add.w   #32,d5
        bra.s   .put

; The tiles between far_row and near_row, those furthest to the sides first and the camera's column last
row_tiles:
        move.l  row,d7
        lea     row_seen+8,a0
        movem.l (a0,d7.l*8),d5-d6               ; D5 the first, D6 the last
        cmp.l   d5,d6
        blt.s   .none
        move.l  d5,d0                           ; from the left
        move.l  d6,d1
        moveq   #-1,d2
        cmp.l   d2,d1
        ble.s   .to_here
        move.l  d2,d1
.to_here:
        moveq   #1,d2
        bsr.s   .go
        move.l  d6,d0                           ; from the right
        move.l  d5,d1
        moveq   #1,d2
        cmp.l   d2,d1
        bge.s   .from
        move.l  d2,d1
.from:  moveq   #-1,d2
        bsr.s   .go
        tst.l   d5                              ; and the middle one
        bgt.s   .none
        tst.l   d6
        blt.s   .none
        moveq   #0,d0
        moveq   #0,d1
        moveq   #1,d2
        bsr.s   .go
.none:  rts

; The tiles from D0 to D1, D2 = 1 or −1 the way there
.go:    move.l  d1,d3
        sub.l   d0,d3
        muls.l  d2,d3
        bmi.s   .none
        movem.l d5-d6,-(sp)
        move.w  d3,to_go
        move.l  step_ahead,d4                   ; A4 the first tile
        muls.l  row,d4
        add.l   first,d4
        add.l   step_tile,d4
        move.l  step_aside,d3
        move.l  d0,d1
        muls.l  d3,d1
        add.l   d1,d4
        lea     tiles,a4
        lea     (a4,d4.l*4),a4
        muls.l  d2,d3
        lsl.l   #2,d3
        move.l  d3,tile_step
        add.l   #ACROSS/2,d0
        mulu.w  #V_SIZE,d0
        move.l  near_row,d1                     ; its corners, as the map has them: south-west, south-east, north-east,
        add.l   d0,d1                           ;   north-west
        move.l  far_row,d3
        add.l   d0,d3
        move.l  quarter,d0
        lea     corner,a0
        move.l  d1,(a0,d0.w*4)
        addq.w  #1,d0
        and.w   #3,d0
        add.l   #V_SIZE,d1
        move.l  d1,(a0,d0.w*4)
        addq.w  #1,d0
        and.w   #3,d0
        add.l   #V_SIZE,d3
        move.l  d3,(a0,d0.w*4)
        addq.w  #1,d0
        and.w   #3,d0
        sub.l   #V_SIZE,d3
        move.l  d3,(a0,d0.w*4)
        moveq   #V_SIZE,d1
        muls.l  d2,d1
        move.l  d1,point_step
        lea     over,a6
        movem.l corner,a0-a3
.tile:  move.l  (a4),d7
        beq.s   .next                           ; (the sea)
        bsr.s   tile
.next:  move.l  point_step,d0
        add.l   d0,a0
        add.l   d0,a1
        add.l   d0,a2
        add.l   d0,a3
        add.l   tile_step,a4
        subq.w  #1,to_go
        bpl.s   .tile
        movem.l (sp)+,d5-d6
        rts

; ── A tile ─────────────────────────────────────────────────────────────────────

; The tile D7 = (A4) with the corners A0 to A3 and what stands on it (A0–A4 and A6 are kept). Its long: its halves' shades,
; a byte each; $80 land, 6 how much further than it is it looks, 1 cut from the south-east to the north-west instead
; of from the south-west to the north-east; what stands on it
tile:   move.l  V_C(a0),d0
        move.l  d0,d1
        move.l  V_C(a1),d2
        and.l   d2,d0
        or.l    d2,d1
        move.l  V_C(a2),d2
        and.l   d2,d0
        or.l    d2,d1
        move.l  V_C(a3),d2
        and.l   d2,d0
        or.l    d2,d1
        and.w   #OUTSIDE,d0
        beq.s   .seen
        cmp.w   #4,d0                           ; all of it below the screen, but perhaps not what stands on it …
        bne.s   .ring
        tst.b   d7
        beq     .out
        movem.l a0-a4,corner
        move.l  haze_here,a5
        moveq   #0,d3
        move.b  (a5),d3
        move.w  d3,ink
        btst    #8,d7
        beq     .stands
        tst.w   d7
        bpl     .stands
        movem.l a1-a3,corner                    ; (as below)
        move.l  a0,corner+12
        bra     .stands
.ring:  cmp.b   #RING,d7                        ; … and a ring goes by itself
        blo     .out
        movem.l a0-a4,corner
        bra     .stands
.seen:  movem.l a0-a4,corner
        move.l  V_D(a0),d2                      ; how far away: which colours
        bpl.s   .ahead
        moveq   #0,d2
.ahead: moveq   #11,d3
        lsr.l   d3,d2
        move.w  d7,d3
        lsr.w   #8,d3
        and.w   #6,d3
        add.w   d3,d3
        add.w   d3,d2
        cmp.w   #254,d2
        bls.s   .there
        move.w  #254,d2
.there: move.l  haze_here,a5
        moveq   #0,d3
        move.b  (a5,d2.w),d3
        move.w  d3,ink
        tst.w   d7
        bpl     .stands                         ; (the sea, with something on it)
        lea     fours,a5
        move.l  d7,d2
        swap    d2
        move.w  d2,d4
        lsr.w   #8,d4
        add.w   d3,d4
        move.l  (a5,d4.w*4),ink_1
        and.w   #$FF,d2
        add.w   d3,d2
        move.l  (a5,d2.w*4),ink_2
        btst    #8,d7
        beq.s   .cut
        move.l  a0,a4                           ; (from here on A0 and A2 are the corners it is cut between)
        move.l  a1,a0
        move.l  a2,a1
        move.l  a3,a2
        move.l  a4,a3
        movem.l a0-a3,corner
.cut:   tst.l   d1
        bne.s   .partly
        movem.l (a0),d0-d1
        movem.l (a1),d2-d3
        movem.l (a2),d4-d5
        move.l  ink_1,a5
        bsr     triangle
        movem.l corner,a0-a3
        movem.l (a0),d0-d1
        movem.l (a2),d2-d3
        movem.l (a3),d4-d5
        move.l  ink_2,a5
        bsr     triangle
        bra.s   .stands
.partly:
        move.l  ink_1,a5
        bsr     half_tile
        movem.l corner,a0-a3
        move.l  a2,a1
        move.l  a3,a2
        move.l  ink_2,a5
        bsr     half_tile
.stands:
        movem.l corner,a0-a4
        moveq   #0,d7
        move.b  3(a4),d7
        beq.s   .bare
        bsr     stands
.bare:  movem.l corner,a0-a4
        btst    #0,2(a4)
        beq.s   .out
        tst.b   2(a4)
        bpl.s   .out
        move.l  a3,a5                           ; (the corners as they were)
        move.l  a2,a3
        move.l  a1,a2
        move.l  a0,a1
        move.l  a5,a0
.out:   rts

; Half a tile, with the corners A0, A1 and A2, in A5's colour, when some of the tile is outside the screen: perhaps not this half,
; or all of it. (All but A6 and A7 are lost)
half_tile:
        move.l  V_C(a0),d6
        move.l  d6,d7
        move.l  V_C(a1),d0
        or.l    d0,d6
        and.l   d0,d7
        move.l  V_C(a2),d0
        or.l    d0,d6
        and.l   d0,d7
        and.w   #OUTSIDE,d7
        bne.s   .none
        btst    #4,d6
        bne     near_triangle
        movem.l (a0),d0-d1
        movem.l (a1),d2-d3
        movem.l (a2),d4-d5
        btst    #6,d6
        bne.s   .shape
        and.w   #3,d6
        beq     triangle
        move.w  d6,cut_sides
        bsr     triangle
        clr.w   cut_sides
.none:  rts
.shape: movem.l d0-d5,shape
        moveq   #3,d7
        bra     polygon

; The triangle D0, D1 – D2, D3 – D4, D5 (x and y in sixteenths of a pixel, against the clock), not far to the left or right
; of the page (and cut_sides if it is at all), in A5's colour, if it is seen from its front. A6 is over. (All but A5–A7 are lost)
        macro   EDGE                            ; \1 x and \2 to x, \3 so many sixteenths further down, → D7 how far it goes a
        move.l  \2,d1                           ;   line, D1 where it is on the first line, D6 below its beginning. 16.16,
        sub.l   \1,d1                           ;   and almost half a pixel to the right: its whole pixels are then the first
        swap    d1                              ;   with their middle inside
        clr.w   d1
        add.l   d1,d1
        muls.l  (a6,\3.l*4),d7:d1
        move.l  d7,d1
        muls.l  d6,d1
        asr.l   #4,d1
        move.l  d1,a3
        move.l  \1,d1
        lsl.l   #8,d1
        lsl.l   #4,d1
        add.l   a3,d1
        add.l   #32767,d1
        endm

triangle:
        move.l  d2,d6
        sub.l   d0,d6
        move.l  d5,d7
        sub.l   d1,d7
        muls.w  d7,d6
        move.l  d6,a0
        move.l  d4,d6
        sub.l   d0,d6
        move.l  d3,d7
        sub.l   d1,d7
        muls.w  d7,d6
        sub.l   a0,d6
        ble     .none
        cmp.l   d1,d3                           ; its top first
        blt.s   .second
        cmp.l   d1,d5
        bge.s   .sorted
.third: exg     d0,d4
        exg     d1,d5
        exg     d2,d4
        exg     d3,d5
        bra.s   .sorted
.second:
        cmp.l   d3,d5
        blt.s   .third
        exg     d0,d2
        exg     d1,d3
        exg     d2,d4
        exg     d3,d5
.sorted:                                        ; to its second corner on the left, to its third on the right
        moveq   #7,d6
        add.l   d1,d6
        asr.l   #4,d6                           ; the first line with its middle below the top, or the screen's first
        bpl.s   .on
        moveq   #0,d6
.on:    move.w  #SH,room
        sub.w   d6,room
        ble     .none
        lea     row_at,a0
        move.l  (a0,d6.l*4),a0
        add.l   page,a0                         ; A0 that line
        lsl.l   #4,d6
        addq.l  #8,d6
        sub.l   d1,d6                           ; D6 how far below the top that is
        sub.l   d1,d3                           ; D3 and D5: the others below the top
        sub.l   d1,d5
        cmp.l   d5,d3
        bge     .right
        ; the left side has the corner
        moveq   #15,d7
        add.l   d5,d7
        sub.l   d6,d7
        lsr.l   #4,d7
        beq     .none                           ; (between two lines)
        move.w  d7,lines
        EDGE    d0,d4,d5
        move.l  d7,a2
        move.l  d1,right_x
        moveq   #15,d7
        add.l   d3,d7
        sub.l   d6,d7
        asr.l   #4,d7
        ble.s   .no_left
        move.w  d7,-(sp)
        EDGE    d0,d2,d3
        move.l  d7,a1
        move.l  d1,d0
        move.w  (sp)+,d7
        sub.w   d7,lines
        movem.l d2-d4,-(sp)
        move.l  right_x,d1
        move.w  d7,d2
        bsr     spans
        move.l  d1,right_x
        movem.l (sp)+,d2-d4
        ext.l   d7
        lsl.l   #4,d7
        add.l   d7,d6
.no_left:
        sub.l   d3,d6                           ; and from that corner on
        sub.l   d3,d5
        EDGE    d2,d4,d5
        move.l  d7,a1
        move.l  d1,d0
        move.l  right_x,d1
        move.w  lines,d2
        bra     spans
.right: moveq   #15,d7                          ; the right side has it, or neither
        add.l   d3,d7
        sub.l   d6,d7
        lsr.l   #4,d7
        beq     .none
        move.w  d7,lines
        EDGE    d0,d2,d3
        move.l  d7,a1
        move.l  d1,left_x
        moveq   #15,d7
        add.l   d5,d7
        sub.l   d6,d7
        asr.l   #4,d7
        ble.s   .no_right
        move.w  d7,-(sp)
        EDGE    d0,d4,d5
        move.l  d7,a2
        move.w  (sp)+,d7
        sub.w   d7,lines
        movem.l d2-d4,-(sp)
        move.l  left_x,d0
        move.w  d7,d2
        bsr.s   spans
        move.l  d0,left_x
        movem.l (sp)+,d2-d4
        ext.l   d7
        lsl.l   #4,d7
        add.l   d7,d6
.no_right:
        sub.l   d5,d6
        sub.l   d5,d3
        beq.s   .none
        EDGE    d4,d2,d3
        move.l  d7,a2
        move.l  left_x,d0
        move.w  lines,d2
        bra.s   spans
.none:  rts

; D2 lines from A0 down, from D0 to D1 (16.16), which go A1 and A2 further to the right each line. (D3, D4, A3 and A4 lost)
spans:  move.w  room,d3                         ; (no further than the screen's last)
        cmp.w   d3,d2
        ble.s   .all
        move.w  d3,d2
.all:   sub.w   d2,room
        subq.w  #1,d2
        bmi     .none
        tst.w   cut_sides
        bne     spans_cut
        lea     .fours+((SW/4)*2)(pc),a4
.line:  move.l  d0,d3
        swap    d3
        move.l  d1,d4
        swap    d4
        lea     (a0,d4.w),a3                    ; A3 its right end
        sub.w   d4,d3
        bge     .next
        addq.w  #4,d3
        bgt.s   .few
        move.l  a5,-4(a3,d3.w)                  ; its first four pixels, and the others from the right, four at a time: in the
        asr.w   #2,d3                           ;   middle some of them twice
        jmp     (a4,d3.w*2)
.few:   move.l  a5,d4                           ; one to three
        subq.w  #2,d3
        bgt.s   .one
        beq.s   .two
        move.b  d4,-(a3)
.two:   move.b  d4,-(a3)
.one:   move.b  d4,-(a3)
        bra     .next
.fours: rept    SW/4
        move.l  a5,-(a3)
        endr
.next:  add.l   a1,d0
        add.l   a2,d1
        lea     SW(a0),a0
        dbf     d2,.line
.none:  rts

; … cut at the screen's sides
spans_cut:
        move.l  d0,d3
        swap    d3
        tst.w   d3
        bpl.s   .in
        moveq   #0,d3
.in:    move.l  d1,d4
        swap    d4
        cmp.w   #SW,d4
        ble.s   .in_2
        move.w  #SW,d4
.in_2:  sub.w   d3,d4
        ble.s   .next
        lea     (a0,d3.w),a3
        bsr.s   row_of
.next:  add.l   a1,d0
        add.l   a2,d1
        lea     SW(a0),a0
        dbf     d2,spans_cut
        rts

; D4 pixels (one at least) from A3 on, in A5's colour (D3, D4, A3 lost)
row_of: subq.w  #4,d4
        blt     .few
        move.l  a5,(a3,d4.w)
        addq.w  #3,d4
        lsr.w   #2,d4
        neg.w   d4
        add.w   #SW/4,d4
        jmp     .fours(pc,d4.w*2)
.fours: rept    SW/4
        move.l  a5,(a3)+
        endr
        rts
.few:   move.l  a5,d3
        addq.w  #2,d4
        bmi.s   .one
        beq.s   .two
        move.b  d3,(a3)+
.two:   move.b  d3,(a3)+
.one:   move.b  d3,(a3)
        rts

; ── Any flat shape ─────────────────────────────────────────────────────────────

; The shape with D7 corners at shape, against the clock and without hollows, wherever it is, in A5's colour; polygon_dark:
; what is there gets darker instead. One seen from behind is not drawn. (All but A6 and A7 are lost)
polygon_dark:
        move.w  #1,darken
        bra.s   polygon_any
polygon:
        clr.w   darken
polygon_any:
        lea     over,a6
        lea     shape,a0
        lea     (a0,d7.l*8),a1                  ; A1 past its corners
        move.l  a0,a2
        move.l  4(a2),d2
        move.l  d2,d3
.span:  move.l  4(a2),d0
        addq.l  #8,a2
        cmp.l   d2,d0
        bge.s   .low
        move.l  d0,d2
.low:   cmp.l   d3,d0
        ble.s   .high
        move.l  d0,d3
.high:  cmp.l   a1,a2
        blo.s   .span
        addq.l  #7,d2                           ; D2 its first line, D3 past its last
        asr.l   #4,d2
        bpl.s   .top
        moveq   #0,d2
.top:   addq.l  #7,d3
        asr.l   #4,d3
        cmp.l   #SH,d3
        ble.s   .bottom
        move.l  #SH,d3
.bottom:
        cmp.l   d3,d2
        bge     .none
        movem.l d2-d3,-(sp)
        move.l  d2,a3
        move.l  d3,a4
        movem.l -8(a1),d0-d1                    ; from each corner to the next: down is a left side, up a right
.side:  movem.l (a0)+,d2-d3
        movem.l d2-d3,next
        lea     lefts,a2
        cmp.l   d1,d3
        beq     .flat
        bgt.s   .down
        exg     d0,d2
        exg     d1,d3
        lea     rights,a2
.down:  moveq   #7,d4
        add.l   d1,d4
        asr.l   #4,d4
        cmp.l   a3,d4
        bge.s   .from
        move.l  a3,d4
.from:  moveq   #7,d5
        add.l   d3,d5
        asr.l   #4,d5
        cmp.l   a4,d5
        ble.s   .to
        move.l  a4,d5
.to:    sub.l   d4,d5
        ble.s   .flat
        sub.l   d0,d2
        sub.l   d1,d3
        swap    d2
        clr.w   d2
        cmp.l   #OVERS,d3
        bhs.s   .long
        muls.l  (a6,d3.l*4),d7:d2
        move.l  d7,d2
        add.l   d2,d2                           ; D2 how far it goes a line
        bra.s   .slope
.long:  divs.l  d3,d2
.slope:
        move.l  d4,d6
        lsl.l   #4,d6
        addq.l  #8,d6
        sub.l   d1,d6
        muls.l  d2,d6
        asr.l   #4,d6
        lsl.l   #8,d0
        lsl.l   #4,d0
        add.l   d6,d0
        ; the side is moved outwards by an eighth of a line, four pixels at most: a corner cut off is only almost on the
        ; line it was cut from, and there would be gaps between this shape and the ones beside it
        move.l  d2,d7
        bpl.s   .falls
        neg.l   d7
.falls: lsr.l   #3,d7
        add.l   #4096,d7
        cmp.l   #4<<16,d7
        bls.s   .little
        move.l  #4<<16,d7
.little:
        cmp.l   #rights,a2
        beq.s   .outwards
        neg.l   d7
.outwards:
        add.l   d7,d0
        add.l   #32767,d0
        lea     (a2,d4.l*4),a2
        subq.w  #1,d5
.each:  move.l  d0,(a2)+
        add.l   d2,d0
        dbf     d5,.each
.flat:  movem.l next,d0-d1
        cmp.l   a1,a0
        blo     .side
        movem.l (sp)+,d2-d3
        sub.l   d2,d3
        subq.w  #1,d3                           ; D3 its lines, less one
        lea     lefts,a1
        lea     (a1,d2.l*4),a1
        lea     rights,a2
        lea     (a2,d2.l*4),a2
        lea     row_at,a0
        move.l  (a0,d2.l*4),a0
        add.l   page,a0
        tst.w   darken
        bne     .dark
.line:  move.w  (a1),d0
        bpl.s   .left
        moveq   #0,d0
.left:  move.w  (a2),d1
        cmp.w   #SW,d1
        ble.s   .right
        move.w  #SW,d1
.right: addq.l  #4,a1
        addq.l  #4,a2
        sub.w   d0,d1
        ble     .next
        lea     (a0,d0.w),a3
        subq.w  #4,d1
        blt     .few
        move.l  a5,(a3,d1.w)                    ; (as in spans)
        addq.w  #3,d1
        lsr.w   #2,d1
        neg.w   d1
        add.w   #SW/4,d1
        jmp     .longs(pc,d1.w*2)
.longs: rept    SW/4
        move.l  a5,(a3)+
        endr
.next:  lea     SW(a0),a0
        dbf     d3,.line
.none:  rts
.few:   move.l  a5,d2
        addq.w  #3,d1
.byte:  move.b  d2,(a3)+
        dbf     d1,.byte
        bra.s   .next
.dark:  lea     darker,a4
        moveq   #0,d2
.shade: move.w  (a1),d0
        bpl.s   .in
        moveq   #0,d0
.in:    move.w  (a2),d1
        cmp.w   #SW,d1
        ble.s   .in_2
        move.w  #SW,d1
.in_2:  addq.l  #4,a1
        addq.l  #4,a2
        sub.w   d0,d1
        ble.s   .none_here
        lea     (a0,d0.w),a3
        subq.w  #1,d1
.pixel: move.b  (a3),d2
        move.b  (a4,d2.w),(a3)+
        dbf     d1,.pixel
.none_here:
        lea     SW(a0),a0
        dbf     d3,.shade
        rts

; The triangle with the corners A0, A1 and A2 in A5's colour, cut off where it comes too near and at the screen's sides
; first. (All but A6 and A7 are lost)
near_triangle:
        lea     cut_1,a3
        move.l  a0,a4
        bsr     .corner
        move.l  a1,a4
        bsr     .corner
        move.l  a2,a4
        bsr     .corner
        moveq   #3,d7
        move.l  a5,-(sp)
        lea     cut_1,a0
        lea     cut_2,a1
        lea     .far(pc),a2
        bsr     cut_off
        lea     cut_2,a0
        lea     cut_1,a1
        lea     .right(pc),a2
        bsr     cut_off
        lea     cut_1,a0
        lea     cut_2,a1
        lea     .left(pc),a2
        bsr     cut_off
        move.l  (sp)+,a5
        cmp.w   #3,d7
        blt     .none
        lea     cut_2,a0
        lea     shape,a1
        move.w  d7,d6
        subq.w  #1,d6
        move.l  horizon,d2
        lsl.l   #4,d2
.point: fmove.l #LENS*16,fp0
        fdiv.s  (a0)+,fp0
        fmove.x fp0,fp1
        fmul.s  (a0)+,fp1
        fmove.l fp1,d0
        add.l   #SW*8,d0
        move.l  d0,(a1)+
        fmul.s  (a0)+,fp0
        fmove.l fp0,d0
        add.l   d2,d0
        move.l  d0,(a1)+
        dbf     d6,.point
        bra     polygon
.none:  rts
.corner:
        fmove.l V_D(a4),fp0
        fmove.s fp0,(a3)+
        fmove.l V_S(a4),fp0
        fmove.s fp0,(a3)+
        fmove.l V_Z(a4),fp0
        fmove.s fp0,(a3)+
        rts
.far:   fmove.s (a3),fp0                        ; how far inside a corner A3 is: from what is too near …
        fsub.l  #CUT,fp0
        rts
.right: fmove.s (a3),fp0                        ; … from the right side …
        fmul.d  side,fp0
        fsub.s  4(a3),fp0
        rts
.left:  fmove.s (a3),fp0                        ; … and from the left
        fmul.d  side,fp0
        fadd.s  4(a3),fp0
        rts

; The shape with D7 corners at A0 (three singles each), without what is outside as A2 says → at A1, D7 its corners
cut_off:
        moveq   #0,d6                           ; D6 the new ones
        subq.w  #1,d7
        bmi.s   .done
        move.w  d7,d0
        mulu.w  #12,d0
        lea     (a0,d0.l),a4                    ; A4 the one before, FP1 how far inside it is
        move.l  a4,a3
        jsr     (a2)
        fmove.x fp0,fp1
.each:  move.l  a0,a3
        jsr     (a2)
        fcmp.d  zero,fp0
        fbge    .inside
        fcmp.d  zero,fp1
        fblt    .on                             ; (neither is)
        bsr.s   .between
        bra.s   .on
.inside:
        fcmp.d  zero,fp1
        fbge    .both
        bsr.s   .between
.both:  move.l  (a0),(a1)+
        move.l  4(a0),(a1)+
        move.l  8(a0),(a1)+
        addq.w  #1,d6
.on:    fmove.x fp0,fp1
        move.l  a0,a4
        lea     12(a0),a0
        dbf     d7,.each
.done:  move.w  d6,d7
        ext.l   d7
        rts
.between:                                       ; the place on the way where it is 0
        fmove.x fp1,fp2
        fsub.x  fp0,fp2
        fmove.x fp1,fp3
        fdiv.x  fp2,fp3
        moveq   #2,d0
        moveq   #0,d1
.part:  fmove.s (a0,d1.w),fp4
        fsub.s  (a4,d1.w),fp4
        fmul.x  fp3,fp4
        fadd.s  (a4,d1.w),fp4
        fmove.s fp4,(a1)+
        addq.w  #4,d1
        dbf     d0,.part
        addq.w  #1,d6
        rts

; ── What stands on the land ────────────────────────────────────────────────────

; D7 on the tile with the corners A0–A3 (cut between A0 and A2), at A4. (All but A6 and A7 may be lost)
stands: cmp.w   #RING,d7
        bhs     ring_here
        cmp.w   #HOUSE,d7
        bhs     building
        ; trees: a bit for each quarter of the tile, the furthest first
        move.l  quarter,d0
        add.w   d0,d0
        btst    #0,2(a4)
        beq.s   .way
        addq.w  #1,d0
.way:   lea     tree_order,a5
        move.l  (a5,d0.w*4),d6                  ; D6 which, a byte each
        move.l  a4,d5                           ; how high they are: a little different each
        lsr.l   #2,d5
        mulu.w  #11,d5
        lsr.l   #2,d5
        move.l  V_D(a0),d0
        cmp.l   #5*TILE,d0
        blt     .near
        ; far away: their feet are between the tile's corners on the screen, and how large they look goes by the tile
        moveq   #11,d1
        lsr.l   d1,d0
        cmp.w   trees_few,d0
        blo.s   .all
        cmp.w   trees_end,d0
        bhs     .none
        move.w  d7,d1                           ; (far away fewer do)
        and.w   #5,d1
        beq.s   .all
        move.w  d1,d7
.all:   lea     sizes,a5
        move.w  (a5,d0.w*2),d0
        swap    d0
        move.w  d5,d0
        move.l  d0,a5                           ; A5 how large, and which height
        moveq   #3,d5
.each:  rol.l   #8,d6
        moveq   #3,d0
        and.w   d6,d0
        btst    d0,d7
        beq.s   .next
        movem.l d5-d7/a0-a3/a5,-(sp)
        move.l  a5,d2                           ; D2 its height
        add.w   d0,d2
        and.w   #7,d2
        lea     tree_heights,a5
        move.w  (a5,d2.w*2),d2
        move.l  d2,d3
        swap    d3
        mulu.w  d3,d2
        swap    d2
        ext.l   d2
        cmp.w   #2,d0                           ; its foot: near the first or the third corner, or one of the others
        bne.s   .not_third
        exg     a0,a2
        moveq   #0,d0
.not_third:
        tst.w   d0
        bne.s   .other
        movem.l (a0),d0-d1
        move.l  d0,d3
        add.l   d0,d0
        add.l   d3,d0
        move.l  d1,d3
        add.l   d1,d1
        add.l   d3,d1
        add.l   (a2),d0
        add.l   4(a2),d1
        bra.s   .foot
.other: cmp.w   #1,d0
        beq.s   .second
        move.l  a3,a1
.second:
        movem.l (a1),d0-d1
        add.l   d0,d0
        add.l   d1,d1
        add.l   (a0),d0
        add.l   4(a0),d1
        add.l   (a2),d0
        add.l   4(a2),d1
.foot:  asr.l   #2,d0
        asr.l   #2,d1
        bsr     fir
        movem.l (sp)+,d5-d7/a0-a3/a5
.next:  dbf     d5,.each
.none:  rts
        ; near: each where it is
.near:  move.w  d5,tree_seed
        moveq   #3,d5
.each_2:
        rol.l   #8,d6
        moveq   #3,d0
        and.w   d6,d0
        btst    d0,d7
        beq.s   .next_2
        movem.l d5-d7/a0-a3,-(sp)
        bsr.s   near_fir
        movem.l (sp)+,d5-d7/a0-a3
.next_2:
        dbf     d5,.each_2
        rts

; A fir in quarter D0 of the tile: nearer to A0, to A1, to A2 or to A3
near_fir:
        move.w  tree_seed,d5
        add.w   d0,d5
        and.w   #7,d5
        lea     tree_heights,a5
        move.w  (a5,d5.w*2),d5
        ext.l   d5                              ; D5 its height
        cmp.w   #2,d0
        bne.s   .not_third
        exg     a0,a2
        moveq   #0,d0
.not_third:
        movem.l V_D(a0),d1-d3
        tst.w   d0
        bne.s   .other
        move.l  d1,d4                           ; three quarters of A0 and one of A2
        add.l   d4,d4
        add.l   d4,d1
        move.l  d2,d4
        add.l   d4,d4
        add.l   d4,d2
        move.l  d3,d4
        add.l   d4,d4
        add.l   d4,d3
        bra.s   .there
.other: cmp.w   #1,d0                           ; a quarter of A0 and of A2, and half of A1 or A3
        beq.s   .second
        move.l  a3,a1
.second:
        move.l  V_D(a1),d4
        add.l   d4,d4
        add.l   d4,d1
        move.l  V_S(a1),d4
        add.l   d4,d4
        add.l   d4,d2
        move.l  V_Z(a1),d4
        add.l   d4,d4
        add.l   d4,d3
.there: add.l   V_D(a2),d1
        add.l   V_S(a2),d2
        add.l   V_Z(a2),d3
        asr.l   #2,d1
        asr.l   #2,d2
        asr.l   #2,d3
        cmp.l   #10500,d1                       ; at D1 away, D2 to the right and D3 down (one nearer than the ship would
        blt.s   .no                             ;   only be in the way)
        fmove.l #LENS*16,fp0
        fdiv.l  d1,fp0
        fmove.x fp0,fp1
        fmul.l  d2,fp1
        fmove.l fp1,d0
        cmp.l   #12000,d0
        bgt.s   .no
        cmp.l   #-12000,d0
        blt.s   .no
        add.l   #SW*8,d0
        fmove.x fp0,fp1
        fmul.l  d3,fp1
        fmove.l fp1,d1
        move.l  horizon,d2
        lsl.l   #4,d2
        add.l   d2,d1
        fmul.l  d5,fp0
        fmove.l fp0,d2
        bra.s   fir
.no:    rts

; A fir with its foot at D0, D1 on the screen, D2 high (sixteenths of a pixel): two cones, the light on one side of them.
; Its sides always lean as much, so its lines need no reckoning: they get a quarter of a pixel and more wider each way
; per line. (All but A4, A6 and A7 are lost)
FIR_UP          equ     22000                   ; the upper cone's sides: so many 65536ths of a pixel a line, from 0 …
FIR_DOWN        equ     17500                   ; … and the lower's, from half the width the upper has come to
FIR_WIDE        equ     128                     ; as wide as this each way at most, for the quick way

fir:    move.l  d1,d5
        sub.l   d2,d5                           ; its top
        addq.l  #8,d5
        asr.l   #4,d5                           ; D5 its first line
        addq.l  #8,d1
        asr.l   #4,d1                           ; D1 the line of its foot
        move.l  d1,d6
        sub.l   d5,d6                           ; D6 its lines
        cmp.w   #2,d6
        blt     .no
        addq.l  #8,d0
        asr.l   #4,d0                           ; D0 its middle
        move.l  d6,d3                           ; all of it on the screen?
        lsr.l   #2,d3
        addq.l  #3,d3
        cmp.w   #FIR_WIDE,d3
        bhs     fir_cut
        move.l  d0,d4
        sub.l   d3,d4
        bmi     fir_cut
        add.l   d0,d3
        cmp.l   #SW,d3
        bgt     fir_cut
        cmp.l   #-(ABOVE-8),d5                  ; (a page has lines above the screen to draw on, …
        blt     fir_cut
        move.l  #SH,d3                          ; … and under it nothing is drawn)
        sub.l   d5,d3
        ble     .no
        move.w  d3,a3                           ; A3 the lines down to there
        muls.w  #SW,d5
        add.l   d5,d0
        move.l  page,a0
        add.l   d0,a0                           ; A0 its top
        lea     fours,a1
        move.w  ink,d3
        move.w  d3,d4
        add.w   pine_inks,d3
        add.w   pine_inks+2,d4
        move.l  (a1,d3.w*4),d3                  ; D3 the left side's colour, D4 the right's
        move.l  (a1,d4.w*4),d4
        move.w  d6,d7
        lsr.w   #3,d7                           ; D7 the trunk's lines
        sub.w   d7,d6
        move.w  d6,d2
        lsr.w   #1,d2                           ; D2 the upper cone's: half of the rest
        sub.w   d2,d6                           ; D6 the lower's
        move.l  #$C000,d0                       ; D0 how wide it is each way
        move.l  #FIR_UP,d1
        bsr.s   .cone
        lsr.l   #1,d0                           ; the lower one begins under the upper one's skirt
        move.l  #FIR_DOWN,d1
        move.w  d6,d2
        bsr.s   .cone
        move.w  a3,d5
        cmp.w   d5,d7
        ble.s   .foot
        move.w  d5,d7
.foot:  subq.w  #1,d7
        bmi.s   .no
        move.w  ink,d3
        add.w   #WOOD,d3
        cmp.w   #6,d6
        bhs.s   .thick
.thin:  move.b  d3,(a0)
        move.b  d3,-(a0)
        lea     SW+1(a0),a0
        dbf     d7,.thin
.no:    rts
.thick: lea     fours,a1
        move.l  (a1,d3.w*4),d3
        lsr.w   #5,d6                           ; (thicker the higher it is)
        beq.s   .thin
.trunk: move.l  d3,-3(a0)
        cmp.w   #2,d6
        blo.s   .slim
        move.l  d3,-5(a0)
        move.l  d3,(a0)
.slim:  move.b  d3,1(a0)
        lea     SW(a0),a0
        dbf     d7,.trunk
        rts
.cone:  move.w  a3,d5                           ; no further than the screen's foot
        cmp.w   d5,d2
        ble.s   .lines
        move.w  d5,d2
.lines: sub.w   d2,a3
        subq.w  #1,d2
        bmi.s   .no
.line:  add.l   d1,d0
        move.l  d0,d5
        swap    d5
        move.l  a0,a1
        move.l  a0,a2
        subq.w  #4,d5
        blt     .few
        move.l  d4,(a0,d5.w)                    ; the outer four on both sides, and from the middle out four at a time
        neg.w   d5
        move.l  d3,-4(a0,d5.w)
        asr.w   #2,d5
        add.w   #FIR_WIDE/4,d5
        jmp     .pairs(pc,d5.w*4)
.pairs: rept    FIR_WIDE/4
        move.l  d3,-(a1)
        move.l  d4,(a2)+
        endr
        lea     SW(a0),a0
        dbf     d2,.line
        rts
.few:   not.w   d5                              ; 3 to 0: that many fewer than three
        jmp     .bytes(pc,d5.w*4)
.bytes: move.b  d3,-(a1)
        move.b  d4,(a2)+
        move.b  d3,-(a1)
        move.b  d4,(a2)+
        move.b  d3,-(a1)
        move.b  d4,(a2)+
        lea     SW(a0),a0
        dbf     d2,.line
        rts

; The same when some of it is outside the screen, or it is very near. D0 its middle, D1 its foot, D5 its top, D6 its lines
fir_cut:
        cmp.l   #SH,d5
        bge     .no
        tst.l   d1
        ble     .no
        cmp.l   #-1000,d0
        blt     .no
        cmp.l   #SW+1000,d0
        bgt     .no
        move.w  d0,a1                           ; A1 its middle
        move.w  ink,d3
        move.w  d3,d4
        add.w   pine_inks,d3
        add.w   pine_inks+2,d4
        lea     fours,a0
        move.l  (a0,d3.w*4),fir_left
        move.l  (a0,d4.w*4),fir_right
        move.w  d6,d7
        lsr.w   #3,d7                           ; D7 the trunk's lines
        sub.w   d7,d6
        move.w  d6,d2
        lsr.w   #1,d2                           ; D2 the upper cone's
        sub.w   d2,d6                           ; D6 the lower's
        move.l  #$C000,d0
        move.l  #FIR_UP,d1
        bsr.s   .cone
        lsr.l   #1,d0
        move.l  #FIR_DOWN,d1
        move.w  d6,d2
        bsr.s   .cone
        move.w  ink,d3                          ; the trunk
        add.w   #WOOD,d3
        lea     fours,a0
        move.l  (a0,d3.w*4),fir_left
        move.l  (a0,d3.w*4),fir_right
        moveq   #0,d0
        move.w  d6,d0
        moveq   #12,d1
        lsl.l   d1,d0                           ; (a sixteenth of how high it is)
        moveq   #0,d1
        move.w  d7,d2
; D2 lines from line D5 on, D0 + D1 wide each way (16.16), D1 more each line
.cone:  tst.w   d5                              ; those above the screen are passed over
        bpl.s   .on
        move.w  d5,d3
        add.w   d2,d3
        ble     .above                          ; (all of it)
        move.w  d5,d4
        neg.w   d4
        ext.l   d4
        muls.l  d1,d4
        add.l   d4,d0
        move.w  d3,d2
        moveq   #0,d5
.on:    move.w  #SH,d3
        sub.w   d5,d3
        ble.s   .no
        cmp.w   d3,d2
        ble.s   .lines
        move.w  d3,d2
.lines: lea     row_at,a0
        move.l  (a0,d5.w*4),a0
        add.l   page,a0
        add.w   d2,d5
        subq.w  #1,d2
        bmi.s   .no
.line:  add.l   d1,d0
        move.l  d0,d3
        swap    d3
        neg.w   d3                              ; the left side
        add.w   a1,d3
        bpl.s   .in
        moveq   #0,d3
.in:    move.w  a1,d4
        cmp.w   #SW,d4
        ble.s   .in_2
        move.w  #SW,d4
.in_2:  sub.w   d3,d4
        ble.s   .right
        lea     (a0,d3.w),a3
        move.l  fir_left,a5
        bsr     row_of
.right: move.w  a1,d3                           ; and the right
        bpl.s   .in_3
        moveq   #0,d3
.in_3:  move.l  d0,d4
        swap    d4
        add.w   a1,d4
        cmp.w   #SW,d4
        ble.s   .in_4
        move.w  #SW,d4
.in_4:  sub.w   d3,d4
        ble.s   .next
        lea     (a0,d3.w),a3
        move.l  fir_right,a5
        bsr     row_of
.next:  lea     SW(a0),a0
        dbf     d2,.line
.no:    rts
.above: ext.l   d2
        move.l  d2,d3
        muls.l  d1,d3
        add.l   d3,d0
        add.w   d2,d5
        rts

; The land's shade D3, as far away as this tile is → A5 (D3 lost)
land_ink:
        add.w   ink,d3
        lea     fours,a5
        move.l  (a5,d3.w*4),a5
        rts

; A building, D7 which, in the middle of the tile; or a wave that glitters
building:
        move.l  V_D(a0),d1
        add.l   V_D(a2),d1
        asr.l   #1,d1
        move.l  V_S(a0),d2
        add.l   V_S(a2),d2
        asr.l   #1,d2
        move.l  V_Z(a0),d3                      ; (its floor is as low as the tile's lowest corner)
        move.l  V_Z(a1),d0
        cmp.l   d3,d0
        ble.s   .one
        move.l  d0,d3
.one:   move.l  V_Z(a2),d0
        cmp.l   d3,d0
        ble.s   .two
        move.l  d0,d3
.two:   move.l  V_Z(a3),d0
        cmp.l   d3,d0
        ble.s   .three
        move.l  d0,d3
.three: sub.w   #HOUSE,d7
        cmp.w   #3,d7
        beq     wave
        move.w  d7,which                        ; (and what its lamp and its windows need)
        movem.l d1-d3,lamp_at
        move.l  a4,d0
        lsr.l   #2,d0
        move.w  d0,look
        lea     buildings,a0
        move.l  #7*TILE,d0                      ; windows only near by; lit ones from further away
        tst.w   dark
        beq.s   .by_day
        move.l  #13*TILE,d0
.by_day:
        cmp.l   d0,d1
        bge.s   .far
        lea     buildings_near,a0
.far:   move.l  (a0,d7.w*4),a0
        ; its corners on the screen
        move.w  (a0)+,d0
        ext.l   d0
        cmp.l   d0,d1
        blt     .no
        fmove.d cam_sin,fp6
        fmove.d cam_cos,fp7
        lea     model_points,a1
        move.w  (a0)+,d7
        subq.w  #1,d7
        move.l  horizon,d5
        lsl.l   #4,d5
.point: fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        move.w  (a0)+,d4
        ext.l   d4
        neg.l   d4
        add.l   d3,d4
        fmove.x fp1,fp2                         ; away: y · cos − x · sin
        fmul.x  fp7,fp2
        fmove.x fp0,fp3
        fmul.x  fp6,fp3
        fsub.x  fp3,fp2
        fadd.l  d1,fp2
        fmul.x  fp7,fp0                         ; to the right: x · cos + y · sin
        fmul.x  fp6,fp1
        fadd.x  fp1,fp0
        fadd.l  d2,fp0
        fmove.l #LENS*16,fp3
        fdiv.x  fp2,fp3
        fmul.x  fp3,fp0
        fmove.l fp0,d0
        cmp.l   #12000,d0
        bgt     .no
        cmp.l   #-12000,d0
        blt     .no
        add.l   #SW*8,d0
        move.l  d0,(a1)+
        fmul.l  d4,fp3
        fmove.l fp3,d0
        add.l   d5,d0
        move.l  d0,(a1)+
        dbf     d7,.point
        ; and its faces: those that look away are not drawn
.face:  move.w  (a0)+,d7
        beq     .lamp
        movem.w (a0)+,d3-d6                     ; its shade and its first three corners: does it look at us, and is it
        lea     model_points,a2                 ;   large enough to be seen?
        move.l  (a2,d4.w*8),a1
        move.l  4(a2,d4.w*8),a3
        move.l  (a2,d5.w*8),d0
        sub.l   a1,d0
        move.l  4(a2,d6.w*8),d1
        sub.l   a3,d1
        muls.l  d1,d0
        move.l  (a2,d6.w*8),d1
        sub.l   a1,d1
        move.l  4(a2,d5.w*8),d2
        sub.l   a3,d2
        muls.l  d2,d1
        sub.l   d1,d0
        cmp.l   #-240,d0
        blt.s   .seen
        lea     -6(a0,d7.w*2),a0                ; (no: the next one)
        bra.s   .face
.seen:  cmp.w   #WINDOW,d3
        blo.s   .shade
        cmp.w   #LAMP_INK,d3
        bhs.s   .own
        add.w   look,d3
        and.w   #3,d3                           ; (one in four is dark)
        beq.s   .unlit
        tst.w   dark
        beq.s   .unlit
        move.w  #LAMP_INK,d3
.own:   lea     fours,a5
        move.l  (a5,d3.w*4),a5
        bra.s   .inked
.unlit: moveq   #WOOD,d3
.shade: bsr     land_ink
.inked: subq.l  #6,a0
        lea     shape,a1
        move.w  d7,d0
        subq.w  #1,d0
.corner:
        move.w  (a0)+,d1
        move.l  (a2,d1.w*8),(a1)+
        move.l  4(a2,d1.w*8),(a1)+
        dbf     d0,.corner
        ext.l   d7
        move.l  a0,-(sp)
        bsr     polygon
        move.l  (sp)+,a0
        bra     .face
        ; when it is dark: the lighthouse's lamp, now and then, and a small one on a square's mast
.lamp:  tst.w   dark
        beq     .no
        cmp.w   #2,which
        blo     .no
        movem.l lamp_at,d1-d3
        move.l  #350,d4
        move.l  #7800,d5
        cmp.w   #2,which
        bne.s   .steady
        move.l  #1500,d4
        move.l  #9300,d5
        move.w  look,d0                         ; (each at a time of its own)
        mulu.w  #53,d0
        add.l   clock,d0
        and.w   #255,d0
        cmp.w   #26,d0
        bhs     .no
.steady:
        sub.l   d5,d3
        fmove.l #LENS*16,fp0                    ; where it is on the screen, and how large: at least a pixel and a half
        fdiv.l  d1,fp0
        fmove.x fp0,fp1
        fmul.l  d2,fp1
        fmove.l fp1,d0
        cmp.l   #12000,d0
        bgt.s   .no
        cmp.l   #-12000,d0
        blt.s   .no
        add.l   #SW*8,d0
        fmove.x fp0,fp1
        fmul.l  d3,fp1
        fmove.l fp1,d1
        move.l  horizon,d2
        lsl.l   #4,d2
        add.l   d2,d1
        fmul.l  d4,fp0
        fmove.l fp0,d4
        moveq   #24,d2
        cmp.l   d2,d4
        bge.s   .large
        move.l  d2,d4
.large: lea     shape,a0
        move.l  d0,d3
        sub.l   d4,d3
        move.l  d3,(a0)+
        move.l  d1,(a0)+
        move.l  d0,(a0)+
        move.l  d1,d3
        add.l   d4,d3
        move.l  d3,(a0)+
        move.l  d0,d3
        add.l   d4,d3
        move.l  d3,(a0)+
        move.l  d1,(a0)+
        move.l  d0,(a0)+
        move.l  d1,d3
        sub.l   d4,d3
        move.l  d3,(a0)+
        moveq   #4,d7
        move.l  #$F0F0F0F0,a5
        bra     polygon
.no:    rts

; A wave at D1, D2, D3 that catches the light for a moment, each at a time of its own
wave:   cmp.l   #12*TILE,d1
        bgt     .no
        cmp.l   #9000,d1
        blt     .no
        move.l  a4,d0
        lsr.l   #2,d0
        mulu.w  #37,d0
        add.l   clock,d0
        and.l   #127,d0
        cmp.w   #64,d0                          ; (half the time it does not)
        bhs     .no
        cmp.w   #32,d0
        blo.s   .up
        neg.w   d0
        add.w   #64,d0
.up:    mulu.w  #45,d0
        fmove.l #LENS*16,fp0
        fdiv.l  d1,fp0
        fmove.x fp0,fp1
        fmul.l  d2,fp1
        fmove.l fp1,d1
        cmp.l   #12000,d1
        bgt.s   .no
        cmp.l   #-12000,d1
        blt.s   .no
        add.l   #SW*8,d1
        fmove.x fp0,fp1
        fmul.l  d0,fp1
        fmove.l fp1,d4                          ; D4 its half width
        fmul.l  d3,fp0
        fmove.l fp0,d2
        move.l  horizon,d3
        lsl.l   #4,d3
        add.l   d3,d2                           ; D1, D2 where it is
        move.l  d4,d5
        lsr.l   #3,d5
        addq.l  #8,d5
        lea     shape,a0
        move.l  d1,d0
        sub.l   d4,d0
        move.l  d0,(a0)+
        move.l  d2,(a0)+
        move.l  d1,(a0)+
        move.l  d2,d0
        add.l   d5,d0
        move.l  d0,(a0)+
        move.l  d1,d0
        add.l   d4,d0
        move.l  d0,(a0)+
        move.l  d2,(a0)+
        move.l  d1,(a0)+
        move.l  d2,d0
        sub.l   d5,d0
        move.l  d0,(a0)+
        moveq   #4,d7
        move.l  #$06060606,a5
        bra     polygon
.no:    rts

        data
        even
half:           dc.d    0.585                   ; half as wide as one sees at 1 away (and a little more)
side:           dc.d    0.6
one16:          dc.d    65536.0
little:         dc.d    0.02
zero:           dc.d    0.0
quarters:       dc.l    WIDE,1,0                ; from a corner to the next one ahead, to the next one to the right, and
                dc.l    -1,WIDE,-1              ;   to the tile they have between them
                dc.l    -WIDE,-1,-WIDE-1
                dc.l    1,-WIDE,-WIDE
tree_order:     dc.b    3,2,0,1, 2,1,3,0        ; for each quarter, and how the tile is cut: the furthest first
                dc.b    0,3,1,2, 3,2,0,1
                dc.b    1,0,2,3, 0,3,1,2
                dc.b    2,1,3,0, 1,0,2,3
haze_from:      dc.b    10,15,20,24,28,255      ; from so many 32nds of the way one sees on the next colours

                even
tree_heights:   dc.w    3700,4900,4200,5600,3900,5200,4500,6000

; The buildings: their corners from the middle of the tile, then each face: its corners against the clock from outside, how
; many and in which shade. The light comes from the north-west. The first word is how near it is still drawn
                even
buildings:      dc.l    house_1,house_2,lighthouse,0,square
buildings_near: dc.l    near_1,near_2,lighthouse,0,square
house_1:        dc.w    5000,10
                dc.w    -2700,-1800,-600, 2700,-1800,-600, 2700,1800,-600, -2700,1800,-600
                dc.w    -2700,-1800,2200, 2700,-1800,2200, 2700,1800,2200, -2700,1800,2200
                dc.w    -2700,0,4000, 2700,0,4000
                dc.w    4,WALL,0,1,5,4
                dc.w    5,WALL,1,2,6,9,5
                dc.w    4,WALL+1,2,3,7,6
                dc.w    5,WALL+1,3,0,4,8,7
                dc.w    4,ROOF,4,5,9,8
                dc.w    4,ROOF+1,6,7,8,9
                dc.w    0
house_2:        dc.w    5000,10
                dc.w    -1800,-2700,-600, 1800,-2700,-600, 1800,2700,-600, -1800,2700,-600
                dc.w    -1800,-2700,2200, 1800,-2700,2200, 1800,2700,2200, -1800,2700,2200
                dc.w    0,-2700,4000, 0,2700,4000
                dc.w    5,WALL,0,1,5,8,4
                dc.w    4,WALL,1,2,6,5
                dc.w    5,WALL+1,2,3,7,9,6
                dc.w    4,WALL+1,3,0,4,7
                dc.w    4,ROOF,5,6,9,8
                dc.w    4,ROOF+1,7,4,8,9
                dc.w    0
lighthouse:     dc.w    5000,17
                dc.w    -1300,-1300,-900, 1300,-1300,-900, 1300,1300,-900, -1300,1300,-900
                dc.w    -1050,-1050,3000, 1050,-1050,3000, 1050,1050,3000, -1050,1050,3000
                dc.w    -900,-900,5600, 900,-900,5600, 900,900,5600, -900,900,5600
                dc.w    -750,-750,8200, 750,-750,8200, 750,750,8200, -750,750,8200
                dc.w    0,0,10400
                dc.w    4,WALL,0,1,5,4, 4,WALL,1,2,6,5, 4,WALL+1,2,3,7,6, 4,WALL+1,3,0,4,7
                dc.w    4,ROOF,4,5,9,8, 4,ROOF,5,6,10,9, 4,ROOF+1,6,7,11,10, 4,ROOF+1,7,4,8,11
                dc.w    4,WALL,8,9,13,12, 4,WALL,9,10,14,13, 4,WALL+1,10,11,15,14, 4,WALL+1,11,8,12,15
                dc.w    3,ROOF,12,13,16, 3,ROOF,13,14,16, 3,ROOF+1,14,15,16, 3,ROOF+1,15,12,16
                dc.w    0
; the same houses near by, with windows and a door
near_1:        dc.w    5000,42
                dc.w    -2700,-1800,-600, 2700,-1800,-600, 2700,1800,-600, -2700,1800,-600
                dc.w    -2700,-1800,2200, 2700,-1800,2200, 2700,1800,2200, -2700,1800,2200
                dc.w    -2700,0,4000, 2700,0,4000
                dc.w    -1900,-1815,450, -950,-1815,450, -950,-1815,1450, -1900,-1815,1450
                dc.w    950,-1815,450, 1900,-1815,450, 1900,-1815,1450, 950,-1815,1450
                dc.w    -420,-1815,-600, 420,-1815,-600, 420,-1815,1250, -420,-1815,1250
                dc.w    -950,1815,450, -1900,1815,450, -1900,1815,1450, -950,1815,1450
                dc.w    1900,1815,450, 950,1815,450, 950,1815,1450, 1900,1815,1450
                dc.w    475,1815,450, -475,1815,450, -475,1815,1450, 475,1815,1450
                dc.w    -2715,300,2100, -2715,-300,2100, -2715,-300,2850, -2715,300,2850
                dc.w    2715,-300,2100, 2715,300,2100, 2715,300,2850, 2715,-300,2850
                dc.w    4,WALL,0,1,5,4
                dc.w    5,WALL,1,2,6,9,5
                dc.w    4,WALL+1,2,3,7,6
                dc.w    5,WALL+1,3,0,4,8,7
                dc.w    4,ROOF,4,5,9,8
                dc.w    4,ROOF+1,6,7,8,9
                dc.w    4,WINDOW,10,11,12,13
                dc.w    4,WINDOW+1,14,15,16,17
                dc.w    4,WOOD,18,19,20,21
                dc.w    4,WINDOW,22,23,24,25
                dc.w    4,WINDOW+1,26,27,28,29
                dc.w    4,WINDOW+2,30,31,32,33
                dc.w    4,WINDOW+3,34,35,36,37
                dc.w    4,WINDOW+3,38,39,40,41
                dc.w    0
near_2:        dc.w    5000,42
                dc.w    -1800,-2700,-600, 1800,-2700,-600, 1800,2700,-600, -1800,2700,-600
                dc.w    -1800,-2700,2200, 1800,-2700,2200, 1800,2700,2200, -1800,2700,2200
                dc.w    0,-2700,4000, 0,2700,4000
                dc.w    1815,-1900,450, 1815,-950,450, 1815,-950,1450, 1815,-1900,1450
                dc.w    1815,950,450, 1815,1900,450, 1815,1900,1450, 1815,950,1450
                dc.w    1815,-420,-600, 1815,420,-600, 1815,420,1250, 1815,-420,1250
                dc.w    -1815,-950,450, -1815,-1900,450, -1815,-1900,1450, -1815,-950,1450
                dc.w    -1815,1900,450, -1815,950,450, -1815,950,1450, -1815,1900,1450
                dc.w    -1815,475,450, -1815,-475,450, -1815,-475,1450, -1815,475,1450
                dc.w    -300,-2715,2100, 300,-2715,2100, 300,-2715,2850, -300,-2715,2850
                dc.w    300,2715,2100, -300,2715,2100, -300,2715,2850, 300,2715,2850
                dc.w    5,WALL,0,1,5,8,4
                dc.w    4,WALL,1,2,6,5
                dc.w    5,WALL+1,2,3,7,9,6
                dc.w    4,WALL+1,3,0,4,7
                dc.w    4,ROOF,5,6,9,8
                dc.w    4,ROOF+1,7,4,8,9
                dc.w    4,WINDOW,10,11,12,13
                dc.w    4,WINDOW+1,14,15,16,17
                dc.w    4,WOOD,18,19,20,21
                dc.w    4,WINDOW,22,23,24,25
                dc.w    4,WINDOW+1,26,27,28,29
                dc.w    4,WINDOW+2,30,31,32,33
                dc.w    4,WINDOW+3,34,35,36,37
                dc.w    4,WINDOW+3,38,39,40,41
                dc.w    0
; a village's square: a ring painted on the ground, and a mast with a pennant
square:         dc.w    8500,27
                dc.w    4342,1799,20, 1799,4342,20, -1799,4342,20, -4342,1799,20
                dc.w    -4342,-1799,20, -1799,-4342,20, 1799,-4342,20, 4342,-1799,20
                dc.w    3418,1416,20, 1416,3418,20, -1416,3418,20, -3418,1416,20
                dc.w    -3418,-1416,20, -1416,-3418,20, 1416,-3418,20, 3418,-1416,20
                dc.w    -90,-90,0, 90,-90,0, 90,90,0, -90,90,0
                dc.w    -60,-60,7600, 60,-60,7600, 60,60,7600, -60,60,7600
                dc.w    60,0,7500, 60,0,5900, 3000,300,6600
                dc.w    8,WALL+1,0,1,2,3,4,5,6,7
                dc.w    8,1,8,9,10,11,12,13,14,15
                dc.w    4,WOOD,16,17,21,20, 4,WOOD,17,18,22,21, 4,WOOD,18,19,23,22, 4,WOOD,19,16,20,23
                dc.w    3,PENNANT,24,25,26, 3,PENNANT,24,26,25
                dc.w    0

height_map:     incbin  "height.bin"
tile_map:       incbin  "tiles.bin"
darker:         incbin  "dark.bin"

OVERS           equ     32002

        bss
        even
heights:        ds.w    WIDE*WIDE
tiles:          ds.l    WIDE*WIDE
over:           ds.l    OVERS
fours:          ds.l    256
row_at:         ds.l    SH
haze:           ds.b    256*(REACH-REACH_LEAST+1)
haze_here:      ds.l    1
trees_few:      ds.w    1
trees_end:      ds.w    1
reach:          ds.l    1
sizes:          ds.w    320
tree_seed:      ds.w    1
                ds.w    1
lamp_at:        ds.l    3
which:          ds.w    1
look:           ds.w    1
cam_x:          ds.l    1                       ; where one sees from …
cam_y:          ds.l    1
cam_z:          ds.l    1
cam_yaw:        ds.l    1                       ; … and the way, 2³² once round against the clock from north
horizon:        ds.l    1                       ; its line
page:           ds.l    1
clock:          ds.l    1                       ; the frames
cam_sin:        ds.l    2
cam_cos:        ds.l    2
turn_sin:       ds.l    2                       ; the way from the quarter's
turn_cos:       ds.l    2
quarter:        ds.l    1
ahead:          ds.l    1
aside:          ds.l    1
first:          ds.l    1
step_ahead:     ds.l    1
step_aside:     ds.l    1
step_tile:      ds.l    1
rows:           ds.l    1
row:            ds.l    1
seen:           ds.l    2*(ROWS+2)
row_seen:       ds.l    2*(ROWS+2)
near_row:       ds.l    1
far_row:        ds.l    1
points_1:       ds.b    ACROSS*V_SIZE
points_2:       ds.b    ACROSS*V_SIZE
to_go:          ds.w    1
lines:          ds.w    1
room:           ds.w    1
cut_sides:      ds.w    1
fir_left:       ds.l    1
fir_right:      ds.l    1
tile_step:      ds.l    1
point_step:     ds.l    1
corner:         ds.l    5
ink_1:          ds.l    1
ink_2:          ds.l    1
ink:            ds.w    1                       ; the tile's distance's first colour
darken:         ds.w    1
pine_inks:      ds.w    2
left_x:         ds.l    1
right_x:        ds.l    1
next:           ds.l    2
shape:          ds.l    2*20
lefts:          ds.l    SH
rights:         ds.l    SH
cut_1:          ds.l    3*8
cut_2:          ds.l    3*8
model_points:   ds.l    2*48

        text
