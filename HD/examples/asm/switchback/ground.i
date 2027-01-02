; ground.i – Switchback's land: tiles with a height at each corner, seen from above and behind by a camera that looks
; down at them. Every tile is two flat triangles, drawn from the furthest to the nearest. The corners that can be seen are
; worked out first, a row at a time: along a row each is the one before it and a step more, so a corner costs its height's
; three multiplications and one division.
;
; The room and the camera are solid.i's (so_camera): x to the east, y to the north, z up.
;
;       bsr     ground_init             ; once
;       bsr     patch                   ; which tiles can be seen, when the camera has been put
;       bsr     corners                 ; … and where their corners are on the screen
;       bsr     tiles_draw              ; on the page at page
;
; The filling of a triangle is Skylark's (land.i). The program is to say what a point on the screen is (P_X, P_Y, P_C and
; P_SIZE) before anything of its own that is as large.

TILE_BITS       equ     11
TILE            equ     1<<TILE_BITS            ; a tile's side
MAP_BITS        equ     6
MAP             equ     1<<MAP_BITS             ; tiles each way
PATCH_MOST      equ     64                      ; corners each way at most at a time
PATCH_UP        equ     2600                    ; the land is looked for this far above where the car is …
PATCH_DOWN      equ     3000                    ; … and below it
NEAR            equ     2500                    ; nearer to the camera than this nothing is drawn
FAR_OUT         equ     14000                   ; further outside the screen than this a point is not used (sixteenths)
OVERS           equ     32002

        text
ground_init:
        movem.l d0-d1/a0,-(sp)
        fmove.l #LENS*16,fp0
        fmove.d fp0,lens_16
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
        movem.l (sp)+,d0-d1/a0
        rts

; How high the land is at D2, D3 (x, y) → D2, in sixteenths
ground: movem.l d0-d1/d3-d7/a0,-(sp)
        tst.l   d2
        bpl.s   .in_1
        moveq   #0,d2
.in_1:  cmp.l   #((MAP-1)*TILE)-1,d2
        ble.s   .in_2
        move.l  #((MAP-1)*TILE)-1,d2
.in_2:  tst.l   d3
        bpl.s   .in_3
        moveq   #0,d3
.in_3:  cmp.l   #((MAP-1)*TILE)-1,d3
        ble.s   .in_4
        move.l  #((MAP-1)*TILE)-1,d3
.in_4:  moveq   #TILE_BITS,d7
        move.l  d2,d0
        lsr.l   d7,d0
        move.l  d3,d1
        lsr.l   d7,d1
        lsl.l   #MAP_BITS,d1
        add.l   d0,d1
        lea     heights,a0
        lea     (a0,d1.l*2),a0
        and.l   #TILE-1,d2
        and.l   #TILE-1,d3
        subq.l  #4,d7                           ; (sixteenths)
        move.w  (a0),d0                         ; between the two in the south, and those in the north …
        ext.l   d0
        move.w  2(a0),d1
        ext.l   d1
        sub.l   d0,d1
        muls.l  d2,d1
        asr.l   d7,d1
        lsl.l   #4,d0
        add.l   d1,d0
        move.w  MAP*2(a0),d4
        ext.l   d4
        move.w  MAP*2+2(a0),d1
        ext.l   d1
        sub.l   d4,d1
        muls.l  d2,d1
        asr.l   d7,d1
        lsl.l   #4,d4
        add.l   d1,d4
        sub.l   d0,d4                           ; … and between those
        asr.l   #4,d4
        muls.l  d3,d4
        asr.l   d7,d4
        add.l   d0,d4
        move.l  d4,d2
        movem.l (sp)+,d0-d1/d3-d7/a0
        rts

; ── What is seen ───────────────────────────────────────────────────────────────

; Which tiles can be seen: those the screen's corners look at on the ground a little above where the car is, and a
; little below it → tile_i0 to tile_i1 and tile_j0 to tile_j1
patch:  movem.l d0-d7/a0,-(sp)
        move.l  #$7FFFFFFF,d4                   ; D4, D5 the least x and y, D6, D7 the most
        move.l  d4,d5
        move.l  #$80000000,d6
        move.l  d6,d7
        move.l  level,d0
        add.l   #PATCH_UP,d0
        bsr     .plane
        move.l  level,d0
        sub.l   #PATCH_DOWN,d0
        bsr     .plane
        moveq   #TILE_BITS,d0
        asr.l   d0,d4
        subq.l  #1,d4
        asr.l   d0,d5
        subq.l  #1,d5
        asr.l   d0,d6
        addq.l  #1,d6
        asr.l   d0,d7
        addq.l  #1,d7
        moveq   #0,d1                           ; no further than the map
        move.l  #MAP-2,d2
        cmp.l   d1,d4
        bge.s   .in_1
        move.l  d1,d4
.in_1:  cmp.l   d2,d4
        ble.s   .in_2
        move.l  d2,d4
.in_2:  cmp.l   d1,d5
        bge.s   .in_3
        move.l  d1,d5
.in_3:  cmp.l   d2,d5
        ble.s   .in_4
        move.l  d2,d5
.in_4:  cmp.l   d2,d6
        ble.s   .in_5
        move.l  d2,d6
.in_5:  cmp.l   d4,d6
        bge.s   .in_6
        move.l  d4,d6
.in_6:  cmp.l   d2,d7
        ble.s   .in_7
        move.l  d2,d7
.in_7:  cmp.l   d5,d7
        bge.s   .in_8
        move.l  d5,d7
.in_8:  move.l  d4,d0                           ; and no more than there is room for
        add.l   #PATCH_MOST-2,d0
        cmp.l   d0,d6
        ble.s   .in_9
        move.l  d0,d6
.in_9:  move.l  d5,d0
        add.l   #PATCH_MOST-2,d0
        cmp.l   d0,d7
        ble.s   .fits
        move.l  d0,d7
.fits:  move.l  d4,tile_i0
        move.l  d6,tile_i1
        move.l  d5,tile_j0
        move.l  d7,tile_j1
        movem.l (sp)+,d0-d7/a0
        rts
; where the screen's corners look at the ground that is D0 high
.plane: sub.l   so_eye+8,d0
        fmove.l d0,fp7                          ; FP7 so far below the eye
        lea     screen_corners,a0
        moveq   #4-1,d3
.corner:
        fmove.w (a0)+,fp0                       ; FP0 to the right and FP1 up, in pixels
        fmove.w (a0)+,fp1
        fmove.x fp0,fp2                         ; how much that way goes down …
        fmul.d  so_cam+48,fp2
        fmove.d so_cam+56,fp3
        fmul.l  #LENS,fp3
        fadd.x  fp3,fp2
        fmove.x fp1,fp3
        fmul.d  so_cam+64,fp3
        fadd.x  fp3,fp2
        fmove.x fp7,fp6
        fdiv.x  fp2,fp6                         ; FP6 so many times it, to the ground
        fmove.x fp0,fp2                         ; … to the east …
        fmul.d  so_cam,fp2
        fmove.d so_cam+8,fp3
        fmul.l  #LENS,fp3
        fadd.x  fp3,fp2
        fmove.x fp1,fp3
        fmul.d  so_cam+16,fp3
        fadd.x  fp3,fp2
        fmul.x  fp6,fp2
        fmove.l fp2,d0
        add.l   so_eye,d0
        fmul.d  so_cam+24,fp0                   ; … and to the north
        fmove.d so_cam+32,fp3
        fmul.l  #LENS,fp3
        fadd.x  fp3,fp0
        fmul.d  so_cam+40,fp1
        fadd.x  fp1,fp0
        fmul.x  fp6,fp0
        fmove.l fp0,d1
        add.l   so_eye+4,d1
        cmp.l   d4,d0
        bge.s   .not_1
        move.l  d0,d4
.not_1: cmp.l   d6,d0
        ble.s   .not_2
        move.l  d0,d6
.not_2: cmp.l   d5,d1
        bge.s   .not_3
        move.l  d1,d5
.not_3: cmp.l   d7,d1
        ble.s   .not_4
        move.l  d1,d7
.not_4: dbf     d3,.corner
        rts

; Where those tiles' corners are on the screen → points, a row of across after another
corners:
        movem.l d0-d7/a0-a1,-(sp)
        fmove.d so_cam,fp0                      ; from a corner to the next one east: to the right, up and away
        fmul.l  #TILE,fp0
        fmove.d fp0,step_r
        fmove.d so_cam+16,fp0
        fmul.l  #TILE,fp0
        fmove.d fp0,step_u
        fmove.d so_cam+8,fp0
        fmul.l  #TILE,fp0
        fmove.d fp0,step_a
        move.l  tile_i1,d0
        sub.l   tile_i0,d0
        addq.l  #2,d0
        move.l  d0,across
        mulu.l  #P_SIZE,d0
        move.l  d0,north
        lea     points,a1
        move.l  tile_j0,d6                      ; D6 the row
.row:   move.l  d6,d0
        lsl.l   #MAP_BITS,d0
        add.l   tile_i0,d0
        lea     heights,a0
        lea     (a0,d0.l*2),a0                  ; A0 its heights
        moveq   #TILE_BITS,d1
        move.l  tile_i0,d0
        lsl.l   d1,d0
        sub.l   so_eye,d0
        fmove.l d0,fp3                          ; its first corner from the eye: east, north and up (were it 0 high)
        move.l  d6,d0
        lsl.l   d1,d0
        sub.l   so_eye+4,d0
        fmove.l d0,fp4
        move.l  so_eye+8,d0
        neg.l   d0
        fmove.l d0,fp5
        fmove.x fp3,fp0                         ; FP0 to the right,
        fmul.d  so_cam,fp0
        fmove.x fp4,fp6
        fmul.d  so_cam+24,fp6
        fadd.x  fp6,fp0
        fmove.x fp5,fp6
        fmul.d  so_cam+48,fp6
        fadd.x  fp6,fp0
        fmove.x fp3,fp1                         ; FP1 up
        fmul.d  so_cam+16,fp1
        fmove.x fp4,fp6
        fmul.d  so_cam+40,fp6
        fadd.x  fp6,fp1
        fmove.x fp5,fp6
        fmul.d  so_cam+64,fp6
        fadd.x  fp6,fp1
        fmove.x fp3,fp2                         ; and FP2 away
        fmul.d  so_cam+8,fp2
        fmul.d  so_cam+32,fp4
        fadd.x  fp4,fp2
        fmul.d  so_cam+56,fp5
        fadd.x  fp5,fp2
        move.l  across,d7
        subq.l  #1,d7
.point: fmove.w (a0)+,fp6                       ; how high it is
        fmove.x fp6,fp7
        fmul.d  so_cam+56,fp7
        fadd.x  fp2,fp7                         ; FP7 how far away
        fcmp.l  #NEAR,fp7
        fblt    .behind
        fmove.d lens_16,fp5
        fdiv.x  fp7,fp5
        fmove.x fp6,fp3
        fmul.d  so_cam+48,fp3
        fadd.x  fp0,fp3
        fmul.x  fp5,fp3
        fmove.l fp3,d0
        add.l   #SW*8,d0
        fmul.d  so_cam+64,fp6
        fadd.x  fp1,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d1
        neg.l   d1
        add.l   #SH*8,d1
        bsr     coded
.put:   move.l  d0,(a1)+
        move.l  d1,(a1)+
        move.l  d2,(a1)+
        fadd.d  step_r,fp0
        fadd.d  step_u,fp1
        fadd.d  step_a,fp2
        dbf     d7,.point
        addq.l  #1,d6
        move.l  tile_j1,d0
        addq.l  #1,d0
        cmp.l   d0,d6
        ble     .row
        movem.l (sp)+,d0-d7/a0-a1
        rts
.behind:
        moveq   #0,d0
        moveq   #0,d1
        moveq   #16,d2
        bra.s   .put

; The point D0, D1 on the screen → D2 where it is outside it
coded:  moveq   #0,d2
        tst.l   d0
        bpl.s   .in_1
        moveq   #1,d2
.in_1:  cmp.l   #SW*16,d0
        ble.s   .in_2
        addq.w  #2,d2
.in_2:  tst.l   d1
        bpl.s   .in_3
        addq.w  #8,d2
.in_3:  cmp.l   #SH*16,d1
        ble.s   .in_4
        addq.w  #4,d2
.in_4:  tst.w   d2
        beq.s   .done
        cmp.l   #-FAR_OUT,d0
        blt.s   .far
        cmp.l   #(SW*16)+FAR_OUT,d0
        bgt.s   .far
        cmp.l   #-FAR_OUT,d1
        blt.s   .far
        cmp.l   #(SH*16)+FAR_OUT,d1
        bgt.s   .far
.done:  rts
.far:   moveq   #16,d2
        rts

; The place D0, D1, D2 in the room → D0, D1 on the screen and D2 where that is outside it (FP0–FP5 lost)
project:
        fmove.l d0,fp0
        fsub.l  so_eye,fp0
        fmove.l d1,fp1
        fsub.l  so_eye+4,fp1
        fmove.l d2,fp2
        fsub.l  so_eye+8,fp2
        fmove.x fp0,fp3                         ; away
        fmul.d  so_cam+8,fp3
        fmove.x fp1,fp4
        fmul.d  so_cam+32,fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.d  so_cam+56,fp4
        fadd.x  fp4,fp3
        fcmp.l  #NEAR,fp3
        fblt    .behind
        fmove.d lens_16,fp5
        fdiv.x  fp3,fp5
        fmove.x fp0,fp3                         ; to the right
        fmul.d  so_cam,fp3
        fmove.x fp1,fp4
        fmul.d  so_cam+24,fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.d  so_cam+48,fp4
        fadd.x  fp4,fp3
        fmul.x  fp5,fp3
        fmove.l fp3,d0
        add.l   #SW*8,d0
        fmul.d  so_cam+16,fp0                   ; up
        fmul.d  so_cam+40,fp1
        fadd.x  fp1,fp0
        fmul.d  so_cam+64,fp2
        fadd.x  fp2,fp0
        fmul.x  fp5,fp0
        fmove.l fp0,d1
        neg.l   d1
        add.l   #SH*8,d1
        bra     coded
.behind:
        moveq   #0,d0
        moveq   #0,d1
        moveq   #16,d2
        rts

; ── The tiles ──────────────────────────────────────────────────────────────────

; All of them, the furthest first: row by row, or column by column if one looks more east or west than north or south
tiles_draw:
        move.l  #tile,for_tile
; … each in that order to the routine at for_tile (A2 its south-west corner's point and A3 the tile, which it keeps, and
; A6, which is over)
tiles_each:
        movem.l d0-d7/a0-a6,-(sp)
        lea     over,a6
        fmove.d so_cam+8,fp0                    ; which way one looks: D0 east, D1 north
        fmul.l  #16384,fp0
        fmove.l fp0,d0
        fmove.d so_cam+32,fp1
        fmul.l  #16384,fp1
        fmove.l fp1,d1
        move.l  tile_i0,d2                      ; D2 the first column and D4 from one to the next: the furthest first
        moveq   #1,d4
        tst.l   d0
        ble.s   .west
        move.l  tile_i1,d2
        moveq   #-1,d4
.west:  move.l  tile_j0,d3                      ; D3 the first row and D5 from one to the next
        moveq   #1,d5
        tst.l   d1
        ble.s   .south
        move.l  tile_j1,d3
        moveq   #-1,d5
.south: move.l  d3,d6                           ; where the first tile's corner is, and the tile itself
        sub.l   tile_j0,d6
        mulu.l  across,d6
        add.l   d2,d6
        sub.l   tile_i0,d6
        mulu.l  #P_SIZE,d6
        add.l   #points,d6
        move.l  d6,row_c
        move.l  d3,d6
        lsl.l   #MAP_BITS,d6
        add.l   d2,d6
        lsl.l   #2,d6
        add.l   #tiles,d6
        move.l  d6,row_t
        move.l  tile_i1,d6                      ; D6 columns and D7 rows
        sub.l   tile_i0,d6
        addq.l  #1,d6
        move.l  tile_j1,d7
        sub.l   tile_j0,d7
        addq.l  #1,d7
        muls.l  #P_SIZE,d4                      ; from a tile to the next one in its row: D4 its corner, D2 itself
        move.l  d4,d2
        divs.l  #P_SIZE/4,d2
        move.l  north,d3                        ; … and to the one in the next row
        muls.l  d5,d3
        lsl.l   #MAP_BITS,d5
        lsl.l   #2,d5
        tst.l   d0                              ; east or west more than north or south?
        bpl.s   .plus_1
        neg.l   d0
.plus_1:
        tst.l   d1
        bpl.s   .plus_2
        neg.l   d1
.plus_2:
        cmp.l   d1,d0
        ble.s   .rows
        exg     d4,d3                           ; columns: a column is gone along, and then the next one
        exg     d2,d5
        exg     d6,d7
.rows:  move.l  d4,along_c
        move.l  d2,along_t
        move.l  d3,next_c
        move.l  d5,next_t
        move.w  d6,in_a_row
        move.w  d7,rows_left
.row:   move.l  row_c,a2
        move.l  row_t,a3
        move.w  in_a_row,tiles_left
.tile:  move.l  for_tile,a0
        jsr     (a0)
        add.l   along_c,a2
        add.l   along_t,a3
        subq.w  #1,tiles_left
        bne.s   .tile
        move.l  next_c,d0
        add.l   d0,row_c
        move.l  next_t,d0
        add.l   d0,row_t
        subq.w  #1,rows_left
        bne.s   .row
        clr.w   cut_sides
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The tile at A3, its south-west corner's point at A2 (A2 and A3 kept)
tile:   move.l  north,d6
        lea     (a2,d6.l),a4                    ; A4 its north-west corner
        move.l  P_C(a2),d0
        move.l  P_SIZE+P_C(a2),d1
        move.l  P_C(a4),d2
        move.l  P_SIZE+P_C(a4),d3
        move.l  d0,d4
        and.l   d1,d4
        and.l   d2,d4
        and.l   d3,d4
        bne     .none                           ; all of it outside on one side
        move.l  (a3),d7
        movem.l d7/a2-a4,-(sp)
        lea     fours,a0
        move.l  d7,d0
        rol.l   #8,d0
        and.l   #255,d0
        move.l  (a0,d0.l*4),a5
        btst    #8,d7
        bne.s   .other
        move.l  a2,a1                           ; south-west, south-east, north-east
        lea     P_SIZE(a4),a3
        lea     P_SIZE(a2),a2
        bsr     tri
        movem.l (sp),d7/a2-a4
        bsr     .second
        move.l  a2,a1                           ; south-west, north-east, north-west
        lea     P_SIZE(a4),a2
        move.l  a4,a3
        bsr     tri
        bra.s   .done
.other: lea     P_SIZE(a2),a1                   ; south-east, north-east, north-west
        lea     P_SIZE(a4),a2
        move.l  a4,a3
        bsr     tri
        movem.l (sp),d7/a2-a4
        bsr     .second
        lea     P_SIZE(a2),a1                   ; south-east, north-west, south-west
        move.l  a2,a3
        move.l  a4,a2
        bsr     tri
.done:  movem.l (sp)+,d7/a2-a4
.none:  rts
.second:
        lea     fours,a0
        move.l  d7,d0
        swap    d0
        and.l   #255,d0
        move.l  (a0,d0.l*4),a5
        rts

; The triangle of the points at A1, A2 and A3, against the clock, in A5's colour, if any of it can be on the screen. A6
; is over. (All but A5–A7 are lost)
tri:    addq.l  #1,tris_asked
        move.l  P_C(a1),d6
        move.l  d6,d7
        and.l   P_C(a2),d6
        and.l   P_C(a3),d6
        bne.s   .none
        or.l    P_C(a2),d7
        or.l    P_C(a3),d7
        btst    #4,d7
        bne.s   .none
        and.w   #3,d7
        move.w  d7,cut_sides
        addq.l  #1,tris_drawn
        movem.l (a1),d0-d1
        movem.l (a2),d2-d3
        movem.l (a3),d4-d5
        bra     triangle
.none:  rts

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


        data
screen_corners: dc.w    -(SW/2)-8,(SH/2)+8, (SW/2)+8,(SH/2)+8, (SW/2)+8,-(SH/2)-8, -(SW/2)-8,-(SH/2)-8

        bss
over:           ds.l    OVERS
fours:          ds.l    256
row_at:         ds.l    SH
points:         ds.b    PATCH_MOST*PATCH_MOST*P_SIZE
lens_16:        ds.l    2                       ; LENS · 16
step_r:         ds.l    2                       ; from a corner to the next one east: to the right, up and away
step_u:         ds.l    2
step_a:         ds.l    2
tile_i0:        ds.l    1                       ; the tiles seen
tile_i1:        ds.l    1
tile_j0:        ds.l    1
tile_j1:        ds.l    1
across:         ds.l    1                       ; corners in a row of them
north:          ds.l    1                       ; from a corner's point to the one north of it
row_c:          ds.l    1
row_t:          ds.l    1
along_c:        ds.l    1
along_t:        ds.l    1
next_c:         ds.l    1
next_t:         ds.l    1
tris_asked:     ds.l    1                       ; (counted, to see what a picture takes)
tris_drawn:     ds.l    1
level:          ds.l    1                       ; how high the land the camera looks at is
page:           ds.l    1                       ; the page drawn on
left_x:         ds.l    1
right_x:        ds.l    1
for_tile:       ds.l    1
in_a_row:       ds.w    1
rows_left:      ds.w    1
tiles_left:     ds.w    1
lines:          ds.w    1
room:           ds.w    1
cut_sides:      ds.w    1
        text
