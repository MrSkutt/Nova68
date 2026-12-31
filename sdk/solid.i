; solid.i – objects from NovaOS's Solid (.n68m files) in a program of your own: turned, lit and filled, many
; of them together, on a screen of a byte a pixel. Include it after the program's own code
; (it has its own text, data and bss); nova68.i is to be there before it.
;
;       lea     ship,a0                 ; an object from its file, once
;       move.l  #ship_end-ship,d0
;       bsr     so_open                 ; → D0 the object
;       …
;       bsr     so_window               ; D0 and D1: the screen's size, D2 the bytes from one row to the next
;       bsr     so_palette              ; D0, D1: the colours it is lit with
; each frame, on the page that is not shown:
;       bsr     so_clear                ; A0 = the page, D0 = the colour behind (or the program fills it itself)
;       bsr     so_frame                ; A0 = the page
;       bsr     so_camera               ; where one sees from, if it moves
;       bsr     so_draw                 ; A0 = the object, where it is and how it is turned; and other objects
; or    bsr     so_show                 ; A0 = the object, alone and as large as fits, on a turntable
;
; The room is as Solid's: x to the right, y away from us and z up, in hundredths of a step of Solid's grid. An angle is
; a word, 65536 once round.
;
; What is nearer is in front, pixel by pixel, whatever comes first and also where things go through each
; other. For that so_window takes four bytes of memory a pixel, and they need no clearing in between.
;
; Every call keeps D1–D7 and A0–A6 (D0 too, if it answers nothing), but not FP0–FP7.

SO_COLOURS      equ     60                      ; so many colours, all objects together
SO_MOST         equ     32                      ; a colour is in this many lights at most
SO_NEAR         equ     100                     ; nearer than this nothing is drawn

SO_NV           equ     0                       ; an object: how many points …
SO_NF           equ     4                       ; … and faces
SO_VERTS        equ     8                       ; its points: x, y, z, a word each
SO_FACES        equ     12                      ; its faces: four points' numbers (the fourth the first, if it has three) and
                                                ;   its colour's, a word each: SO_FACE bytes
SO_NORMS        equ     16                      ; which way each looks: x, y, z, 16384 long, and a word
SO_POINTS       equ     20                      ; its points on the screen: x, y (1/16 pixels), how near, a long each
SO_MID          equ     24                      ; x, y and z of its middle, a long each, as in its file
SO_RADIUS       equ     36                      ; how far from 0, 0, 0 its furthest point is
SO_SIZE         equ     40
SO_FACE         equ     10
SO_EDGE         equ     256000                  ; no face with a point further to the side: 16,000 pixels, in sixteenths

        text
; ── An object ──────────────────────────────────────────────────────────────────

; The object of the .n68m file at A0 (even), D0 bytes → D0 the object, 0 if it is not one or there is no memory
so_open:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a5
        lea     (a0,d0.l),a6                    ; A6 its end
        cmp.l   #32,d0
        blo     .not
        cmp.l   #"N68M",(a5)
        bne     .not
        moveq   #0,d0
        move.w  8(a5),d0
        lea     32(a5,d0.l*4),a4                ; A4 its first part
        moveq   #0,d4                           ; D4 the points and D5 the faces there are
        moveq   #0,d5
        move.w  6(a5),d7
        move.l  a4,a0
        bra.s   .count
.part:  lea     24(a0),a1
        cmp.l   a6,a1
        bhi     .not
        moveq   #0,d0
        move.w  16(a0),d0
        add.l   d0,d4
        mulu.l  #6,d0
        add.l   d0,a1
        moveq   #0,d0
        move.w  18(a0),d0
        add.l   d0,d5
        lea     (a1,d0.l*8),a0
        cmp.l   a6,a0
        bhi     .not
.count: dbf     d7,.part
        cmp.l   #65535,d4
        bhi     .not
        tst.l   d5
        beq     .not
        move.l  d4,d1                           ; the room: 6 + 16 bytes a point, 10 + 8 a face
        mulu.l  #22,d1
        move.l  d5,d0
        mulu.l  #SO_FACE+8,d0
        add.l   d0,d1
        add.l   #SO_SIZE+4,d1
        bsr     so_take
        tst.l   d0
        beq     .not
        move.l  d0,a3                           ; A3 the object
        move.l  d4,SO_NV(a3)
        move.l  d5,SO_NF(a3)
        lea     SO_SIZE(a3),a0
        move.l  a0,SO_POINTS(a3)
        move.l  d4,d0
        lsl.l   #4,d0
        add.l   d0,a0
        move.l  a0,SO_FACES(a3)
        move.l  d5,d0
        mulu.l  #SO_FACE,d0
        add.l   d0,a0
        move.l  a0,SO_NORMS(a3)
        lea     (a0,d5.l*8),a0
        move.l  a0,SO_VERTS(a3)
        lea     so_map,a0                       ; none of its colours has a number yet
        move.w  #255,d0
.map:   move.w  #-1,(a0)+
        dbf     d0,.map
        move.l  SO_VERTS(a3),a1                 ; the parts one after another
        move.l  SO_FACES(a3),a2
        moveq   #0,d6                           ; D6 the number of its first point
        move.w  6(a5),d7
        bra.s   .next
.copy:  moveq   #0,d4
        move.w  16(a4),d4
        moveq   #0,d5
        move.w  18(a4),d5
        lea     24(a4),a4
        move.l  d4,d0
        bra.s   .points
.point: move.w  (a4)+,(a1)+
        move.l  (a4)+,(a1)+
.points:
        dbf     d0,.point
        bra.s   .faces
.face:  moveq   #2,d1
.corner:
        moveq   #0,d0
        move.w  (a4)+,d0
        cmp.l   d4,d0
        bhs     .broken
        add.l   d6,d0
        move.w  d0,(a2)+
        dbf     d1,.corner
        move.w  -6(a2),(a2)+
        move.b  (a4)+,(a2)+                     ; which of its sides are lines: for so_pair
        moveq   #0,d0
        move.b  (a4)+,d0
        cmp.w   8(a5),d0
        bhs     .broken
        bsr     so_number
        move.b  d0,(a2)+
.faces: dbf     d5,.face
        add.l   d4,d6
.next:  dbf     d7,.copy
        bsr     so_measure
        bsr     so_look
        bsr     so_pair
        move.l  a3,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts
.broken:
        move.l  a3,a0
        bsr     so_give
.not:   moveq   #0,d0
        bra.s   .done

; Its memory: D1 bytes → D0 where, 0 if there are not so many; and given back, at A0. It is NovaOS's, or a program has
; memory of its own, and its routines in so_room and so_unroom
so_take:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  so_room,d0
        beq.s   .rom
        move.l  d0,a1
        jsr     (a1)
        bra.s   .taken
.rom:   moveq   #0,d2
        rom     ROM_MEMALLOC
.taken: movem.l (sp)+,d1-d2/a0-a2
        tst.l   d0
        rts
so_give:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  so_unroom,d0
        beq.s   .rom
        move.l  d0,a1
        jsr     (a1)
        bra.s   .given
.rom:   rom     ROM_MEMFREE
.given: movem.l (sp)+,d0-d2/a0-a2
        rts

; Object A0 is no longer wanted
so_close:
        movem.l d0-d2/a0-a2,-(sp)
        bsr     so_give
        movem.l (sp)+,d0-d2/a0-a2
        rts

; Object A0 is to turn round its middle, wherever it was in Solid
so_middle:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a0,a3
        movem.l SO_MID(a3),d1-d3
        move.l  SO_VERTS(a3),a0
        move.l  SO_NV(a3),d0
.point: sub.w   d1,(a0)+
        sub.w   d2,(a0)+
        sub.w   d3,(a0)+
        subq.l  #1,d0
        bne.s   .point
        bsr     so_measure
        movem.l (sp)+,d0-d3/a0-a3
        rts

; The file A5's colour D0 → D0 its number among so_rgb, where it is put if it is not there (the nearest, if
; it is full)
so_number:
        movem.l d1-d7/a0-a1,-(sp)
        lea     so_map,a1
        lea     (a1,d0.l*2),a1
        tst.w   (a1)
        bpl.s   .known
        move.l  32(a5,d0.l*4),d1
        and.l   #$FFFFFF,d1
        lea     so_rgb,a0
        move.l  so_colours,d2
        moveq   #0,d0
        bra.s   .same
.look:  cmp.l   (a0)+,d1
        beq.s   .found
        addq.l  #1,d0
.same:  cmp.l   d2,d0
        blo.s   .look
        cmp.l   #SO_COLOURS,d0
        bhs.s   .full
        move.l  d1,(a0)
        addq.l  #1,so_colours
.found: move.w  d0,(a1)
.known: moveq   #0,d0
        move.w  (a1),d0
        movem.l (sp)+,d1-d7/a0-a1
        rts
.full:  lea     so_rgb,a0
        move.l  #$7FFFFFFF,d7                   ; (D7 how far off the nearest is, D6 which)
        moveq   #0,d2
.try:   move.l  (a0)+,d3
        move.l  d1,d4
        moveq   #0,d5                           ; its three guns' differences added
        bsr.s   .gun
        bsr.s   .gun
        bsr.s   .gun
        cmp.l   d7,d5
        bhs.s   .further
        move.l  d5,d7
        move.l  d2,d6
.further:
        addq.l  #1,d2
        cmp.l   #SO_COLOURS,d2
        blo.s   .try
        move.l  d6,d0
        bra.s   .found
.gun:   moveq   #0,d0
        move.b  d3,d0
        move.l  d0,-(sp)
        moveq   #0,d0
        move.b  d4,d0
        sub.l   (sp)+,d0
        bpl.s   .more
        neg.l   d0
.more:  add.l   d0,d5
        lsr.l   #8,d3
        lsr.l   #8,d4
        rts

; Object A3's middle and how far out it goes
so_measure:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  SO_VERTS(a3),a0
        lea     SO_MID(a3),a1
        moveq   #2,d7
        moveq   #0,d6
.axis:  move.l  #32767,d2
        move.l  #-32768,d3
        move.l  SO_NV(a3),d1
        lea     (a0,d6.l),a2
.point: move.w  (a2),d0
        ext.l   d0
        addq.l  #6,a2
        cmp.l   d2,d0
        bge.s   .least
        move.l  d0,d2
.least: cmp.l   d3,d0
        ble.s   .most
        move.l  d0,d3
.most:  subq.l  #1,d1
        bne.s   .point
        add.l   d3,d2
        asr.l   #1,d2
        move.l  d2,(a1)+
        addq.l  #2,d6
        dbf     d7,.axis
        fmove.l #0,fp0
        move.l  SO_NV(a3),d1
.far:   fmove.w (a0)+,fp1
        fmul.x  fp1,fp1
        fmove.w (a0)+,fp2
        fmul.x  fp2,fp2
        fadd.x  fp2,fp1
        fmove.w (a0)+,fp2
        fmul.x  fp2,fp2
        fadd.x  fp2,fp1
        fcmp.x  fp0,fp1
        fble    .nearer
        fmove.x fp1,fp0
.nearer:
        subq.l  #1,d1
        bne.s   .far
        fsqrt.x fp0,fp0
        fmove.l fp0,SO_RADIUS(a3)
        addq.l  #1,SO_RADIUS(a3)
        movem.l (sp)+,d0-d7/a0-a2
        rts

; Which way each of object A3's faces looks
so_look:
        movem.l d0-d1/a0-a6,-(sp)
        move.l  SO_VERTS(a3),a4
        move.l  SO_FACES(a3),a5
        move.l  SO_NORMS(a3),a6
        move.l  SO_NF(a3),d1
.face:  moveq   #0,d0
        move.w  (a5)+,d0
        lea     (a4,d0.l*2),a0
        add.l   d0,d0
        lea     (a0,d0.l*2),a0                  ; (6 bytes each)
        moveq   #0,d0
        move.w  (a5)+,d0
        lea     (a4,d0.l*2),a1
        add.l   d0,d0
        lea     (a1,d0.l*2),a1
        moveq   #0,d0
        move.w  (a5)+,d0
        lea     (a4,d0.l*2),a2
        add.l   d0,d0
        lea     (a2,d0.l*2),a2
        addq.l  #4,a5
        fmove.w (a1)+,fp0                       ; from its first point to the second …
        fsub.w  (a0)+,fp0
        fmove.w (a1)+,fp1
        fsub.w  (a0)+,fp1
        fmove.w (a1),fp2
        fsub.w  (a0),fp2
        subq.l  #4,a0
        fmove.w (a2)+,fp3                       ; … and to the third
        fsub.w  (a0)+,fp3
        fmove.w (a2)+,fp4
        fsub.w  (a0)+,fp4
        fmove.w (a2),fp5
        fsub.w  (a0),fp5
        fmove.x fp1,fp6                         ; across both of them: x …
        fmul.x  fp5,fp6
        fmove.x fp2,fp7
        fmul.x  fp4,fp7
        fsub.x  fp7,fp6
        fmul.x  fp3,fp2                         ; … y …
        fmul.x  fp0,fp5
        fsub.x  fp5,fp2
        fmul.x  fp4,fp0                         ; … and z
        fmul.x  fp3,fp1
        fsub.x  fp1,fp0
        fmove.x fp6,fp3
        fmul.x  fp3,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.x fp0,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3
        fmove.l #0,fp4
        fcmp.x  fp4,fp3
        fbeq    .line
        fmove.d so_16384,fp4
        fdiv.x  fp3,fp4
.line:  fmul.x  fp4,fp6
        fmove.w fp6,(a6)+
        fmul.x  fp4,fp2
        fmove.w fp2,(a6)+
        fmul.x  fp4,fp0
        fmove.w fp0,(a6)+
        clr.w   (a6)+
        subq.l  #1,d1
        bne     .face
        movem.l (sp)+,d0-d1/a0-a6
        rts

; Two of object A3's faces that are halves of a flat one with four corners are made one: half as much to draw. In the
; file the side between them is not a line, and they follow close upon each other
so_pair:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  SO_FACES(a3),a0
        move.l  SO_NORMS(a3),a1
        move.l  SO_NF(a3),d7
.first: tst.b   9(a0)                           ; (its colour; −1: it is part of another)
        bmi     .next
        moveq   #16,d6
        cmp.l   d7,d6
        blt.s   .few
        move.l  d7,d6
        subq.l  #1,d6
.few:   move.l  a0,a2
        move.l  a1,a4
        bra     .another
.second:
        lea     SO_FACE(a2),a2
        addq.l  #8,a4
        move.b  9(a2),d0
        cmp.b   9(a0),d0
        bne     .another
        move.w  (a1),d0                         ; do they look the same way?
        muls.w  (a4),d0
        move.w  2(a1),d1
        muls.w  2(a4),d1
        add.l   d1,d0
        move.w  4(a1),d1
        muls.w  4(a4),d1
        add.l   d1,d0
        cmp.l   #16380*16384,d0
        blt     .another
        moveq   #0,d4                           ; a side of the first, no line …
.side:  moveq   #2,d0
        sub.l   d4,d0
        btst    d0,8(a0)
        bne.s   .other
        move.w  (a0,d4.l*2),d1
        move.w  2(a0,d4.l*2),d2
        moveq   #0,d5                           ; … that is one of the second, the other way
.match: cmp.w   (a2,d5.l*2),d2
        bne.s   .no
        cmp.w   2(a2,d5.l*2),d1
        beq.s   .shared
.no:    addq.l  #1,d5
        cmp.l   #3,d5
        blo.s   .match
.other: addq.l  #1,d4
        cmp.l   #3,d4
        blo.s   .side
        bra     .another
.shared:
        lea     .across(pc),a5                  ; the corner across from it in each: together w, u, q, v
        moveq   #0,d0
        move.b  (a5,d4.l),d0
        move.w  (a0,d0.l),d0                    ; D0 w, D1 u, D2 v, D3 q
        moveq   #0,d3
        move.b  (a5,d5.l),d3
        move.w  (a2,d3.l),d3
        movem.l d0-d3,-(sp)                     ; no corner of it goes inwards
        move.w  d3,d2
        bsr     .turn
        movem.l (sp),d0-d3
        fblt    .hollow
        move.w  d2,d1
        move.w  d0,d2
        move.w  d3,d0
        bsr.s   .turn
        movem.l (sp),d0-d3
        fblt    .hollow
        lea     16(sp),sp
        move.w  d0,(a0)
        move.w  d1,2(a0)
        move.w  d3,4(a0)
        move.w  d2,6(a0)
        st      9(a2)
        bra.s   .next
.hollow:
        lea     16(sp),sp
.another:
        dbf     d6,.second
.next:  lea     SO_FACE(a0),a0
        addq.l  #8,a1
        subq.l  #1,d7
        bne     .first
        move.l  SO_FACES(a3),a0                 ; those left moved together
        move.l  SO_NORMS(a3),a1
        move.l  a0,a2
        move.l  a1,a4
        move.l  SO_NF(a3),d7
        moveq   #0,d6
.each:  tst.b   9(a0)
        bmi.s   .gone
        move.l  (a0),(a2)+
        move.l  4(a0),(a2)+
        clr.b   (a2)+
        move.b  9(a0),(a2)+
        move.l  (a1),(a4)+
        move.l  4(a1),(a4)+
        addq.l  #1,d6
.gone:  lea     SO_FACE(a0),a0
        addq.l  #8,a1
        subq.l  #1,d7
        bne.s   .each
        move.l  d6,SO_NF(a3)
        movem.l (sp)+,d0-d7/a0-a6
        rts
.across:
        dc.b    4,0,2,0

; From point D0 to D1 and on to D2, seen the way A1 says: less than 0, it turns with the clock (FP flags)
.turn:  move.l  SO_VERTS(a3),a5
        mulu.w  #6,d0
        lea     (a5,d0.l),a6
        mulu.w  #6,d1
        mulu.w  #6,d2
        fmove.w (a5,d1.l),fp0
        fmove.w 2(a5,d1.l),fp1
        fmove.w 4(a5,d1.l),fp2
        fmove.w (a5,d2.l),fp3
        fmove.w 2(a5,d2.l),fp4
        fmove.w 4(a5,d2.l),fp5
        fsub.x  fp0,fp3
        fsub.x  fp1,fp4
        fsub.x  fp2,fp5
        fsub.w  (a6),fp0
        fsub.w  2(a6),fp1
        fsub.w  4(a6),fp2
        fmove.x fp1,fp6
        fmul.x  fp5,fp6
        fmove.x fp2,fp7
        fmul.x  fp4,fp7
        fsub.x  fp7,fp6
        fmul.w  (a1),fp6
        fmul.x  fp3,fp2
        fmul.x  fp0,fp5
        fsub.x  fp5,fp2
        fmul.w  2(a1),fp2
        fadd.x  fp2,fp6
        fmul.x  fp4,fp0
        fmul.x  fp3,fp1
        fsub.x  fp1,fp0
        fmul.w  4(a1),fp0
        fadd.x  fp0,fp6
        fcmp.l  #0,fp6
        rts

; ── Where and in what colours ─────────────────────────────────────────────────────

; What is drawn on: D0 pixels wide and D1 high, a byte a pixel, D2 bytes from a row to the next (D0 on a screen).
; To be called again when that changes → D0 = 0, −1 if there is no memory
so_window:
        movem.l d1-d3/a0-a2,-(sp)
        move.l  d2,so_line
        move.l  d0,so_w
        move.l  d1,so_h
        move.l  d0,d3
        lsl.l   #2,d3
        move.l  d3,so_zline
        cmp.l   d1,d0                           ; how large things are: those as far away as the smaller
        ble.s   .least                          ;   side is wide fill twice that
        move.l  d1,d0
.least: move.l  d0,so_side_w
        add.l   d0,d0
        move.l  d0,so_lens
        move.l  so_z,d0
        beq.s   .none
        move.l  d0,a0
        bsr     so_give
        clr.l   so_z
.none:  move.l  so_h,d1
        mulu.l  d3,d1
        bsr     so_take
        move.l  d0,so_z
        move.l  #$FF000000,so_age               ; (so_frame clears it)
        tst.l   d0
        beq.s   .no
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a2
        rts

; The colours: those of the palette from D0, D1 of them, are the objects', every one of theirs in as many lights
; as there is room for. To be called when all objects have been opened
so_palette:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  so_colours,d2                   ; D2 the colours left
        beq     .done
        divu.l  d2,d1
        moveq   #SO_MOST,d3
        cmp.l   d3,d1
        bls.s   .most
        move.l  d3,d1
.most:  tst.l   d1
        bne.s   .some
        moveq   #1,d1
.some:  move.l  d1,so_lights
        lea     so_inks,a0                      ; each colour in 32 lights → the palette's number
        move.l  d0,d3
        move.l  d2,d4
.its:   moveq   #0,d5
.ink:   move.l  so_lights,d6
        subq.l  #1,d6
        mulu.l  d5,d6
        add.l   #15,d6                          ; (the nearest)
        divu.l  #31,d6
        add.l   d3,d6
        move.b  d6,(a0)+
        addq.l  #1,d5
        cmp.l   #32,d5
        blo.s   .ink
        add.l   so_lights,d3
        subq.l  #1,d4
        bne.s   .its
        lea     VID+VID_PALETTE,a1
        lea     (a1,d0.l*4),a1
        lea     so_rgb,a0
.colour:
        move.l  (a0)+,d3
        lsl.l   #8,d3                           ; D3 red, green, blue from the top
        moveq   #0,d4                           ; D4 which light
.light: move.l  so_lights,d1                    ; D5 how much of the colour, of 256, and D6 how much white on it:
        subq.l  #1,d1                           ;   from 18 to 332 together
        bne.s   .step
        moveq   #1,d1
.step:  move.l  d4,d5
        mulu.l  #314,d5
        divu.l  d1,d5
        add.l   #18,d5
        moveq   #0,d6
        cmp.l   #256,d5
        bls.s   .dark
        move.l  d5,d6
        sub.l   #256,d6
        move.l  #256,d5
.dark:  move.l  #255,d0
        bsr.s   .gun
        bsr.s   .gun
        bsr.s   .gun
        rol.l   #8,d3
        move.l  d0,(a1)+
        addq.l  #1,d4
        cmp.l   so_lights,d4
        blo.s   .light
        subq.l  #1,d2
        bne.s   .colour
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
.gun:   rol.l   #8,d3
        moveq   #0,d1
        move.b  d3,d1
        mulu.l  d5,d1
        lsr.l   #8,d1
        move.l  #255,d7
        sub.l   d1,d7
        mulu.l  d6,d7
        lsr.l   #8,d7
        add.l   d7,d1
        lsl.l   #8,d0
        add.l   d1,d0
        rts

; ── Each frame ─────────────────────────────────────────────────────────────────

; The page at A0 (so_window's size) filled with colour D0 by the blitter, which goes on with it when this returns:
; so_draw waits for it, a program that draws there itself has to
so_clear:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  so_w,d1
        move.l  so_h,d2
        move.l  so_line,d3
        bsr.s   so_blit
        movem.l (sp)+,d0-d3/a0-a1
        rts

; D2 rows of D1 bytes D0 at A0, D3 from one to the next. Together they go as pixels of three bytes: in a third of the time
; (D0–D3, A0 and A1 lost)
so_blit:
        and.l   #255,d0
        lea     BLT,a1
.busy:  btst    #0,BLT_CMD+3(a1)
        bne.s   .busy
        clr.w   BLT_FLAGS(a1)
        cmp.l   d1,d3
        bne.s   .apart
        mulu.l  d2,d1                           ; so many bytes: 3072 a row …
        divul.l #3072,d3:d1
        move.l  d0,d2
        lsl.l   #8,d2
        or.l    d2,d0
        lsl.l   #8,d2
        or.l    d2,d0
        move.l  d1,d2
        mulu.l  #3072,d2
        move.l  a0,BLT_DST(a1)
        add.l   d2,a0
        bra.s   .next
.over:  move.b  d0,(a0)+                        ; … and those over one by one
.next:  dbf     d3,.over
        move.w  #BLT_RGB888,BLT_FORMAT(a1)
        move.w  #1024,BLT_W(a1)
        move.l  #3072,BLT_DST_STRIDE(a1)
        bra.s   .go
.apart: move.l  a0,BLT_DST(a1)
        move.w  #BLT_8BIT,BLT_FORMAT(a1)
        move.w  d1,BLT_W(a1)
        move.l  d3,BLT_DST_STRIDE(a1)
        move.l  d2,d1
.go:    tst.w   d1
        beq.s   .done
        move.w  d1,BLT_H(a1)
        move.l  d0,BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
.done:  rts

; A new frame, drawn at A0 (so_window's size)
so_frame:
        move.l  a0,so_page
        add.l   #$01000000,so_age               ; how near is 24 bits, under the frame's number: whatever an
        bcc.s   .done                           ;   earlier frame left is further away. Every 255th they are cleared
        movem.l d0-d3/a0-a1,-(sp)
        move.l  #$01000000,so_age
        moveq   #0,d0
        move.l  so_z,a0
        move.l  so_zline,d1
        move.l  so_h,d2
        move.l  d1,d3
        bsr     so_blit
        movem.l (sp)+,d0-d3/a0-a1
.done:  rts

; Object A0 at D0, D1, D2 (x, y, z), turned by the angles D3, D4, D5, as the camera sees it:
;   D3 turned round its upright, against the clock seen from above
;   D4 tilted towards its front (the side seen from in front in Solid: −y)
;   D5 rolled, against the clock seen from its front
; Rolled first, then tilted and then turned: a ship that leans in its turn is rolled, and turned the way it flies
so_draw:
        movem.l d0-d2/a1-a4,-(sp)
        lea     so_own,a1
        bsr     so_rotate
        move.l  a1,a2
        lea     so_cam,a3
        lea     so_m,a4
        moveq   #2,d0                           ; its x, y and z, the way the camera sees them
.axis:  fmove.d (a2),fp0
        fmove.d 24(a2),fp1
        fmove.d 48(a2),fp2
        bsr     .seen
        fmove.d fp3,(a4)
        fmove.d fp4,24(a4)
        fmove.d fp5,48(a4)
        addq.l  #8,a2
        addq.l  #8,a4
        dbf     d0,.axis
        movem.l (sp),d0-d2
        lea     so_off,a4                       ; where it is from the camera
        fmove.l d0,fp0
        fsub.l  so_eye,fp0
        fmove.l d1,fp1
        fsub.l  so_eye+4,fp1
        fmove.l d2,fp2
        fsub.l  so_eye+8,fp2
        bsr.s   .place
        lea     so_light,a4                     ; and where the lamp is
        fmove.w so_lamp,fp0
        fmove.w so_lamp+4,fp1
        fmove.w so_lamp+2,fp2
        bsr.s   .place
        movem.l (sp)+,d0-d2/a1-a4
        bra     so_put
.place: bsr.s   .seen
        fmove.d fp3,(a4)
        fmove.d fp4,8(a4)
        fmove.d fp5,16(a4)
        rts
.seen:  fmove.x fp0,fp3                         ; FP0, FP1, FP2 (x, y, z) → FP3 to the right, FP4 up, FP5 away
        fmul.d  (a3),fp3
        fmove.x fp1,fp6
        fmul.d  24(a3),fp6
        fadd.x  fp6,fp3
        fmove.x fp2,fp6
        fmul.d  48(a3),fp6
        fadd.x  fp6,fp3
        fmove.x fp0,fp4
        fmul.d  16(a3),fp4
        fmove.x fp1,fp6
        fmul.d  40(a3),fp6
        fadd.x  fp6,fp4
        fmove.x fp2,fp6
        fmul.d  64(a3),fp6
        fadd.x  fp6,fp4
        fmove.x fp0,fp5
        fmul.d  8(a3),fp5
        fmove.x fp1,fp6
        fmul.d  32(a3),fp6
        fadd.x  fp6,fp5
        fmove.x fp2,fp6
        fmul.d  56(a3),fp6
        fadd.x  fp6,fp5
        rts

; The camera, for so_draw: at D0, D1, D2, turned as objects are by D3 (against the clock seen from above), D4 (more
; than 0: it looks up) and D5. At first it is at 0, 0, 0 and looks along y
so_camera:
        move.l  a1,-(sp)
        movem.l d0-d2,so_eye
        lea     so_cam,a1
        bsr.s   so_rotate
        move.l  (sp)+,a1
        rts

; The angles D3, D4, D5 → at A1 three rows of three numbers: what x, y and z become, turned so
so_rotate:
        movem.l d3-d5,-(sp)
        ext.l   d3
        ext.l   d4
        ext.l   d5
        fmove.l d3,fp0
        fmul.d  so_angle,fp0
        fcos.x  fp0,fp1                         ; FP0, FP1 sine and cosine of the turn,
        fsin.x  fp0,fp0
        fmove.l d4,fp2
        fmul.d  so_angle,fp2
        fcos.x  fp2,fp3                         ; FP2, FP3 of the tilt,
        fsin.x  fp2,fp2
        fmove.l d5,fp4
        fmul.d  so_angle,fp4
        fcos.x  fp4,fp5                         ; FP4, FP5 of the roll
        fsin.x  fp4,fp4
        fmove.x fp3,fp6                         ; z: cos t · sin r, sin t, cos t · cos r
        fmul.x  fp4,fp6
        fmove.d fp6,48(a1)
        fmove.d fp2,56(a1)
        fmove.x fp3,fp6
        fmul.x  fp5,fp6
        fmove.d fp6,64(a1)
        fmove.x fp1,fp6                         ; x and y, in the middle: −sin u · cos t, cos u · cos t
        fmul.x  fp3,fp6
        fmove.d fp6,32(a1)
        fmul.x  fp0,fp3
        fneg.x  fp3,fp3
        fmove.d fp3,8(a1)
        fmove.x fp2,fp3                         ; the first: cos u · cos r + sin u · sin t · sin r,
        fmul.x  fp4,fp3
        fmove.x fp0,fp6
        fmul.x  fp3,fp6
        fmove.x fp1,fp7
        fmul.x  fp5,fp7
        fadd.x  fp7,fp6
        fmove.d fp6,(a1)
        fmul.x  fp1,fp3                         ;   sin u · cos r − cos u · sin t · sin r
        fmove.x fp0,fp6
        fmul.x  fp5,fp6
        fsub.x  fp3,fp6
        fmove.d fp6,24(a1)
        fmul.x  fp5,fp2                         ; the last: sin u · sin t · cos r − cos u · sin r,
        fmove.x fp0,fp6
        fmul.x  fp2,fp6
        fmove.x fp1,fp7
        fmul.x  fp4,fp7
        fsub.x  fp7,fp6
        fmove.d fp6,16(a1)
        fmul.x  fp1,fp2                         ;   −cos u · sin t · cos r − sin u · sin r
        fmul.x  fp4,fp0
        fadd.x  fp2,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,40(a1)
        movem.l (sp)+,d3-d5
        rts

; Object A0 alone, wherever the camera is: straight ahead, as far away as fills the window, and as on a turntable:
; D3 how far round it has gone, D4 how much from above it is seen, D5 how it leans on the screen
so_show:
        movem.l d0/a1-a2,-(sp)
        bsr     so_turn
        fmove.w so_lamp,fp0
        fmove.d fp0,so_light
        fmove.w so_lamp+2,fp0
        fmove.d fp0,so_light+8
        fmove.w so_lamp+4,fp0
        fmove.d fp0,so_light+16
        clr.l   so_off
        clr.l   so_off+4
        clr.l   so_off+8
        clr.l   so_off+12
        fmove.l so_side_w,fp0                   ; so far away that a ball round it fills the window
        fmul.d  so_fills,fp0
        fmove.l so_lens,fp1
        fdiv.x  fp0,fp1
        fmul.x  fp1,fp1
        fadd.l  #1,fp1
        fsqrt.x fp1,fp1
        fmul.l  SO_RADIUS(a0),fp1
        fmove.d fp1,so_off+16
        movem.l (sp)+,d0/a1-a2
        bra     so_put

; so_show's angles D3, D4, D5 → so_m
so_turn:
        lea     so_m,a1
        movem.l d3-d5/a1,-(sp)
        ext.l   d3
        ext.l   d4
        ext.l   d5
        fmove.l d3,fp0
        fmul.d  so_angle,fp0
        fcos.x  fp0,fp1                         ; FP0, FP1: sine and cosine of the first …
        fsin.x  fp0,fp0
        fmove.l d4,fp2
        fmul.d  so_angle,fp2
        fcos.x  fp2,fp3                         ; … FP2, FP3 of the second
        fsin.x  fp2,fp2
        fmove.d fp1,(a1)                        ; right:  c1, −s1, 0
        fneg.x  fp0,fp4
        fmove.d fp4,8(a1)
        clr.l   16(a1)
        clr.l   20(a1)
        fmove.x fp0,fp4                         ; up:     s1·s2, c1·s2, c2
        fmul.x  fp2,fp4
        fmove.d fp4,24(a1)
        fmove.x fp1,fp4
        fmul.x  fp2,fp4
        fmove.d fp4,32(a1)
        fmove.d fp3,40(a1)
        fmul.x  fp3,fp0                         ; away:   s1·c2, c1·c2, −s2
        fmove.d fp0,48(a1)
        fmul.x  fp3,fp1
        fmove.d fp1,56(a1)
        fneg.x  fp2,fp2
        fmove.d fp2,64(a1)
        tst.l   d5
        beq.s   .done
        fmove.l d5,fp0                          ; the third: right and up turned to each other
        fmul.d  so_angle,fp0
        fcos.x  fp0,fp1
        fsin.x  fp0,fp0
        moveq   #2,d3
.round: fmove.d (a1),fp2
        fmove.d 24(a1),fp3
        fmove.x fp2,fp4
        fmul.x  fp1,fp4
        fmove.x fp3,fp5
        fmul.x  fp0,fp5
        fsub.x  fp5,fp4
        fmove.d fp4,(a1)
        fmul.x  fp0,fp2
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fmove.d fp2,24(a1)
        addq.l  #8,a1
        dbf     d3,.round
.done:  movem.l (sp)+,d3-d5/a1
        rts

; Object A0 as so_m has it turned: three rows of three numbers, how far to the right, up and away a step along its x, y
; and z goes; so_off away: to the right, up and away; so_light where the lamp is, the same way. (A program may make them
; itself)
so_put: movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a6
        fmove.l SO_RADIUS(a6),fp7
        fmove.l so_lens,fp6
        fmove.d so_off,fp0
        fmove.d so_off+8,fp1
        fmove.d so_off+16,fp2
        ; is any of a ball round it in the window?
        fadd.x  fp7,fp2                         ; (its far end)
        fcmp.l  #SO_NEAR,fp2
        fble    .done
        fdiv.x  fp6,fp2
        fmove.x fp2,fp3
        fmul.l  so_w,fp2                        ; twice as far as one sees there to the side …
        fmul.l  so_h,fp3                        ; … and up
        fabs.x  fp0,fp0
        fsub.x  fp7,fp0
        fsub.x  fp7,fp0
        fadd.x  fp0,fp0
        fcmp.x  fp2,fp0
        fbgt    .done
        fabs.x  fp1,fp1
        fsub.x  fp7,fp1
        fsub.x  fp7,fp1
        fadd.x  fp1,fp1
        fcmp.x  fp3,fp1
        fbgt    .done
        ; what the lamp is to the object: along its x, y and z
        lea     so_m,a1
        lea     so_shine,a2
        moveq   #2,d0
.lamp:  fmove.d (a1),fp0
        fmul.d  so_light,fp0
        fmove.d 24(a1),fp1
        fmul.d  so_light+8,fp1
        fadd.x  fp1,fp0
        fmove.d 48(a1),fp1
        fmul.d  so_light+16,fp1
        fadd.x  fp1,fp0
        fmove.w fp0,(a2)+
        addq.l  #8,a1
        dbf     d0,.lamp
        ; its points on the screen
        move.l  so_w,d5                         ; D5, D6 the middle, in sixteenths of a pixel
        lsl.l   #3,d5
        move.l  so_h,d6
        lsl.l   #3,d6
        move.l  so_lens,d0
        lsl.l   #4,d0
        fmove.l d0,fp7
        lea     so_m,a2
        lea     so_off,a3
        move.l  SO_VERTS(a6),a0
        move.l  SO_POINTS(a6),a1
        move.l  SO_NV(a6),d7
.point: fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        fmove.w (a0)+,fp2
        fmove.x fp0,fp3                         ; to the right
        fmul.d  (a2),fp3
        fmove.x fp1,fp4
        fmul.d  8(a2),fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.d  16(a2),fp4
        fadd.x  fp4,fp3
        fadd.d  (a3),fp3
        fmove.x fp0,fp5                         ; up
        fmul.d  24(a2),fp5
        fmove.x fp1,fp4
        fmul.d  32(a2),fp4
        fadd.x  fp4,fp5
        fmove.x fp2,fp4
        fmul.d  40(a2),fp4
        fadd.x  fp4,fp5
        fadd.d  8(a3),fp5
        fmul.d  48(a2),fp0                      ; away
        fmul.d  56(a2),fp1
        fadd.x  fp1,fp0
        fmul.d  64(a2),fp2
        fadd.x  fp2,fp0
        fadd.d  16(a3),fp0
        fcmp.l  #SO_NEAR,fp0
        fblt    .behind
        fmove.l #1,fp6
        fdiv.x  fp0,fp6
        fmul.x  fp6,fp3
        fmul.x  fp7,fp3
        fmul.x  fp6,fp5
        fmul.x  fp7,fp5
        fmul.d  so_deep,fp6
        fmove.l fp3,d0
        add.l   d5,d0
        move.l  d6,d1
        fmove.l fp5,d2
        sub.l   d2,d1
        move.l  #SO_EDGE,d3                     ; (too far to the side to be reckoned with)
        move.l  d0,d2
        add.l   d3,d2
        cmp.l   #2*SO_EDGE,d2
        bhi.s   .behind
        move.l  d1,d2
        add.l   d3,d2
        cmp.l   #2*SO_EDGE,d2
        bhi.s   .behind
        fmove.l fp6,d2
        add.l   so_age,d2
        move.l  d0,(a1)+
        move.l  d1,(a1)+
        move.l  d2,(a1)+
        addq.l  #4,a1
        subq.l  #1,d7
        bne     .point
        bra.s   .faces
.behind:
        clr.l   8(a1)                           ; (no face with it is drawn)
        lea     16(a1),a1
        subq.l  #1,d7
        bne     .point
        ; its faces, those that look this way
.faces: btst    #0,BLT+BLT_CMD+3                ; (the blitter may still be clearing the page)
        bne.s   .faces
        move.l  SO_FACES(a6),a4
        move.l  SO_NORMS(a6),a5
        move.l  SO_POINTS(a6),a3
        move.l  SO_NF(a6),d7
.face:  moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a2
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a6
        move.w  (a4)+,d5
        tst.l   8(a0)
        beq     .next
        tst.l   8(a1)
        beq     .next
        tst.l   8(a2)
        beq     .next
        tst.l   8(a6)
        beq     .next
        fmove.l (a2),fp0                        ; from its first corner to the third …
        fsub.l  (a0),fp0
        fmove.l 4(a2),fp1
        fsub.l  4(a0),fp1
        fmove.l (a6),fp2                        ; … and from the second to the fourth …
        fsub.l  (a1),fp2
        fmove.l 4(a6),fp3
        fsub.l  4(a1),fp3
        fmove.x fp0,fp4
        fmul.x  fp3,fp4
        fmove.x fp1,fp5
        fmul.x  fp2,fp5
        fsub.x  fp5,fp4                         ; … twice its area: less than 0, it looks at us
        fcmp.l  #0,fp4
        fbge    .next
        move.w  (a5),d0                         ; how it turns to the lamp, −2²⁸ … 2²⁸
        muls.w  so_shine,d0
        move.w  2(a5),d1
        muls.w  so_shine+2,d1
        add.l   d1,d0
        move.w  4(a5),d1
        muls.w  so_shine+4,d1
        add.l   d1,d0
        moveq   #14,d1
        asr.l   d1,d0
        bpl.s   .lit
        asr.l   #2,d0                           ; (away from it: darker still, by a quarter of that)
.lit:   muls.w  so_gain,d0
        add.l   so_base,d0
        bpl.s   .least
        moveq   #0,d0
.least: asr.l   d1,d0                           ; of 31
        cmp.l   #31,d0
        bls.s   .most
        moveq   #31,d0
.most:  lsl.w   #5,d5
        add.w   d5,d0
        and.l   #$FFFF,d0
        movem.l d7/a3-a5,-(sp)
        lea     so_inks,a3
        move.b  (a3,d0.l),d5
        bsr.s   so_fill
        movem.l (sp)+,d7/a3-a5
.next:  addq.l  #8,a5
        subq.l  #1,d7
        bne     .face
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The face of corners A0, A1, A2, A6 (against the clock, the last as the first if it has three) in the palette's colour D5.
; FP0, FP1: from the first to the third, FP2, FP3 from the second to the fourth, FP4 twice its area, less than 0
so_fill:
        fmove.l 8(a2),fp5                       ; how much nearer a pixel to the right is (D3), and one down (A5)
        fsub.l  8(a0),fp5
        fmove.l 8(a6),fp6
        fsub.l  8(a1),fp6
        fmove.l #16,fp7
        fdiv.x  fp4,fp7
        fmul.x  fp5,fp3
        fmul.x  fp6,fp1
        fsub.x  fp1,fp3
        fmul.x  fp7,fp3
        fmul.x  fp6,fp0
        fmul.x  fp5,fp2
        fsub.x  fp2,fp0
        fmul.x  fp7,fp0
        fabs.x  fp3,fp1                         ; (almost a line: as near all over)
        fcmp.d  so_steep,fp1
        fbgt    .thin
        fabs.x  fp0,fp1
        fcmp.d  so_steep,fp1
        fble    .even
.thin:  fmove.l #0,fp3
        fmove.l #0,fp0
.even:  fmove.l fp3,d3
        fmove.l d3,fp2                          ; (FP2 the same)
        fmove.l fp0,d4
        move.l  d4,a5
        move.l  (a0),d0                         ; at the first corner's pixel, in its middle …
        moveq   #15,d1
        and.l   d0,d1
        neg.l   d1
        addq.l  #8,d1
        fmul.l  d1,fp3
        asr.l   #4,d0
        move.l  4(a0),d2
        moveq   #15,d1
        and.l   d2,d1
        neg.l   d1
        addq.l  #8,d1
        fmul.l  d1,fp0
        asr.l   #4,d2
        fadd.x  fp3,fp0
        fmul.d  so_sixteenth,fp0
        fmove.l fp0,d6
        add.l   8(a0),d6
        muls.l  d3,d0                           ; … and from there D6, at the window's top left (what goes past
        sub.l   d0,d6                           ;   32 bits comes back)
        muls.l  d4,d2
        sub.l   d2,d6
        movem.l a0-a2/a6,so_corner
        move.l  4(a0),d0                        ; D0 its top, D1 its bottom, D7 which corner is the top
        move.l  d0,d1
        moveq   #0,d7
        moveq   #4,d4
        move.l  4(a1),d2
        bsr.s   .corner
        move.l  4(a2),d2
        bsr.s   .corner
        move.l  4(a6),d2
        bsr.s   .corner
        addq.l  #7,d0                           ; the rows whose middles are in it: the first …
        asr.l   #4,d0
        bpl.s   .top
        moveq   #0,d0
.top:   addq.l  #7,d1                           ; … and past the last
        asr.l   #4,d1
        cmp.l   so_h,d1
        ble.s   .bottom
        move.l  so_h,d1
.bottom:
        cmp.l   d0,d1
        bgt.s   .some
        rts
.corner:
        cmp.l   d0,d2
        bge.s   .lower
        move.l  d2,d0
        move.l  d4,d7
.lower: cmp.l   d1,d2
        ble.s   .higher
        move.l  d2,d1
.higher:
        addq.l  #4,d4
        rts
.some:  move.l  d1,so_last
        move.l  d0,so_row
        move.l  d0,so_lend                      ; (both sides are new there)
        move.l  d0,so_rend
        move.l  d7,so_left
        move.l  d7,so_right
        move.l  a5,d2
        muls.l  d0,d2
        add.l   d6,d2                           ; how near the window's left is, at the first row
        move.l  so_page,a1
        move.l  d0,d1
        mulu.l  so_line,d1
        add.l   d1,a1
        move.l  so_z,a0
        mulu.l  so_zline,d0
        add.l   d0,a0
.part:  move.l  so_row,d4                       ; as far as both sides go on: the left one, down against the clock …
        cmp.l   so_lend,d4
        blt.s   .left_goes
        move.l  so_left,d7
.left:  lea     so_corner,a2
        move.l  (a2,d7.l),a2
        addq.l  #4,d7
        and.l   #12,d7
        lea     so_corner,a6
        move.l  (a6,d7.l),a6
        move.l  4(a6),d6
        addq.l  #7,d6
        asr.l   #4,d6
        cmp.l   d4,d6
        ble.s   .left
        move.l  d7,so_left
        move.l  d6,so_lend
        bsr     so_side
        move.l  d6,d0
        move.l  d7,a3
.left_goes:
        cmp.l   so_rend,d4                      ; … and the right one, down with it
        blt.s   .right_goes
        move.l  so_right,d7
.right: lea     so_corner,a2
        move.l  (a2,d7.l),a2
        subq.l  #4,d7
        and.l   #12,d7
        lea     so_corner,a6
        move.l  (a6,d7.l),a6
        move.l  4(a6),d6
        addq.l  #7,d6
        asr.l   #4,d6
        cmp.l   d4,d6
        ble.s   .right
        move.l  d7,so_right
        move.l  d6,so_rend
        bsr     so_side
        move.l  d6,d1
        move.l  d7,a4
.right_goes:
        move.l  so_last,d6
        cmp.l   so_lend,d6
        ble.s   .to_left
        move.l  so_lend,d6
.to_left:
        cmp.l   so_rend,d6
        ble.s   .to_right
        move.l  so_rend,d6
.to_right:
        move.l  d6,so_row
        sub.l   d4,d6
        move.l  d6,d4
        bsr.s   .rows
        move.l  so_row,d4
        cmp.l   so_last,d4
        blt     .part
        rts

; D4 rows of the colour D5, from the side D0 to the side D1 (as so_side has them), A3 and A4 more each row; how near
; the window's left is there: D2, D3 (FP2) more a pixel and A5 a row; at A1, and how near things are there at A0
.rows:  move.l  d0,d6                           ; the first pixel whose middle is in it …
        swap    d6
        ext.l   d6
        bmi     .left0
.in:    move.l  d1,d7                           ; … and past the last
        swap    d7
        ext.l   d7
        cmp.l   so_w,d7
        bgt     .right0
.out:   sub.l   d6,d7
        ble     .past
        lea     (a0,d6.l*4),a2
        lea     (a1,d6.l),a6
        fmove.l d6,fp0                          ; (D3 · D6: twice as quick so)
        fmul.x  fp2,fp0
        fmove.l fp0,d6
        add.l   d2,d6
        lsr.l   #1,d7                           ; four at a time, after the one to three over
        bcc.s   .two
        cmp.l   (a2),d6
        bls     .h0
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v0:    add.l   d3,d6
.two:   lsr.l   #1,d7
        bcc.s   .fours
        cmp.l   (a2),d6
        bls     .h1
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v1:    add.l   d3,d6
        cmp.l   (a2),d6
        bls     .h2
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v2:    add.l   d3,d6
.fours: tst.l   d7
        beq.s   .past
.four:
        cmp.l   (a2),d6
        bls     .h3
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v3:    add.l   d3,d6
        cmp.l   (a2),d6
        bls     .h4
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v4:    add.l   d3,d6
        cmp.l   (a2),d6
        bls     .h5
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v5:    add.l   d3,d6
        cmp.l   (a2),d6
        bls     .h6
        move.l  d6,(a2)+
        move.b  d5,(a6)+
.v6:    add.l   d3,d6
        subq.l  #1,d7
        bne.s   .four
.past:  add.l   a3,d0
        add.l   a4,d1
        add.l   a5,d2
        add.l   so_zline,a0
        add.l   so_line,a1
        subq.l  #1,d4
        bne     .rows
        rts
.left0: moveq   #0,d6
        bra     .in
.right0:
        move.l  so_w,d7
        bra     .out
; (a pixel behind what is there)
.h0:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v0
.h1:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v1
.h2:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v2
.h3:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v3
.h4:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v4
.h5:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v5
.h6:    addq.l  #4,a2
        addq.l  #1,a6
        bra     .v6

; The side from corner A2 down to A6 → D6 where it is in the middle of row D4, D7 how far it goes a row (16.16 pixels). It
; is almost half a pixel further to the right: its whole pixels are then the first whose middle is not left of it
so_side:
        fmove.l (a6),fp0
        fsub.l  (a2),fp0
        move.l  4(a6),d6
        sub.l   4(a2),d6
        fdiv.l  d6,fp0
        fmove.x fp0,fp1
        fmul.l  #65536,fp1
        fmove.l fp1,d7
        move.l  d4,d6
        lsl.l   #4,d6
        addq.l  #8,d6
        sub.l   4(a2),d6
        fmul.l  d6,fp0
        fadd.l  (a2),fp0
        fmul.l  #4096,fp0
        fadd.l  #32767,fp0
        fmove.l fp0,d6
        rts

        data
        even
so_cam:         dc.d    1.0,0.0,0.0             ; the camera's x, y and z in the room, a column each …
                dc.d    0.0,1.0,0.0
                dc.d    0.0,0.0,1.0
so_eye:         dc.l    0,0,0                   ; … and where it is
so_angle:       dc.d    0.0000958737992428525   ; 2π / 65536
so_deep:        dc.d    1660000000.0            ; how near is this through the distance: 2²⁴ at SO_NEAR
so_fills:       dc.d    0.475
so_sixteenth:   dc.d    0.0625
so_steep:       dc.d    1600000.0               ; (times 1280 it is less than 2³¹)
so_16384:       dc.d    16384.0
so_lamp:        dc.w    -7200,8900,-11700       ; where the light is: to the left, up and towards us, 16384 long together
so_gain:        dc.w    24                      ; how light that makes what faces it, of 31 …
so_base:        dc.l    7*16384                 ; … and how light the rest is, 16384 times

        bss
        even
so_w:           ds.l    1                       ; the window
so_h:           ds.l    1
so_line:        ds.l    1
so_side_w:      ds.l    1                       ; its smaller side
so_lens:        ds.l    1                       ; what is as far away as it is wide is so many pixels wide: more,
so_page:        ds.l    1                       ;   and one sees less, larger. (So_window sets it; it may be changed)
so_z:           ds.l    1                       ; how near each pixel is
so_zline:       ds.l    1
so_age:         ds.l    1
so_lights:      ds.l    1                       ; the lights each colour is in …
so_inks:        ds.b    SO_COLOURS*32           ; … and their numbers in the palette
so_colours:     ds.l    1                       ; the objects' colours
so_rgb:         ds.l    SO_COLOURS
so_m:           ds.l    18
so_own:         ds.l    18
so_light:       ds.l    6                       ; the lamp, as the camera sees it
so_off:         ds.l    6                       ; where the object is: right, up, away
so_shine:       ds.w    4
so_corner:      ds.l    4                       ; the face being drawn: its corners …
so_row:         ds.l    1                       ; … the row it has come to, and past its last …
so_last:        ds.l    1
so_left:        ds.l    1                       ; … the corners its two sides go to, and to which row
so_right:       ds.l    1
so_lend:        ds.l    1
so_rend:        ds.l    1
so_map:         ds.w    256
so_room:        ds.l    1                       ; the program's own routines for memory, or 0
so_unroom:      ds.l    1

        text
