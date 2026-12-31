; post.i – Skylark's post: nine villages, a bag for one of them at a time, and the postcards that are read when it is there.
;
; The bag is thrown ahead and comes down under a parachute, which soon has taken the ship's speed from it: it lands so far
; ahead that the place is seen below the ship from any height, and no further. Where it would land if it were thrown now is
; worked out every frame, by throwing one that is not seen, and a ring on the ground shows it. The cards are in postcards.txt, or in my
; postcards.txt if there is one.

VILLAGES        equ     9
CARDS_MOST      equ     300
POST_MOST       equ     65536
THROW           equ     150                     ; so much faster than the ship it leaves, a frame
GLIDE           equ     580                     ; under its parachute it goes on so fast, at last, …
FALL            equ     240                     ; … and falls so fast
FREE_FALL       equ     460                     ; … and without one so fast, and it is not braked
IN_VILLAGE      equ     32000                   ; so near a square is in its village
SIGHT           equ     11*16384                ; from so far away one sees where the bag would land

CARD_W          equ     512                     ; the card on the screen: 8 columns, a sprite and a half high each
CARD_H          equ     96
CARD_X          equ     (SW-CARD_W)/2
CARD_Y          equ     34
CARD_SPRITE     equ     16                      ; its first sprite
CARD_TEXT       equ     336                     ; how wide its text is
LINE_MOST       equ     80                      ; letters in a line of it
LINES_MOST      equ     5
CARD_TIME       equ     660                     ; frames one has to read it

LAMP            equ     240                     ; the colours that are the same all day
CORAL           equ     241
PAPER           equ     242
EDGE            equ     243
BAG_LIGHT       equ     244
BAG_DARK        equ     245
INK             equ     246
GREEN           equ     247

B_X             equ     0                       ; a bag: where it is, and how fast it goes
B_Y             equ     4
B_Z             equ     8
B_VX            equ     12
B_VY            equ     16
B_VZ            equ     20
B_GX            equ     24                      ; how fast it goes on at last
B_GY            equ     28
B_SIZE          equ     32

C_TEXT          equ     0                       ; a card: its text, where that ends and who it is to
C_END           equ     4
C_TO            equ     8
C_SIZE          equ     12

        text
; The cards are read: one's own, or those the game has
post_init:
        lea     name_mine,a0
        bsr.s   .read
        bne.s   .have
        lea     name_cards,a0
        bsr.s   .read
        bne.s   .have
        lea     own_cards,a0
        lea     post_text,a1
        move.l  #own_cards_end-own_cards,d0
.copy:  move.b  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .copy
        clr.b   (a1)
        bsr     post_read
.have:  move.l  delivered,d0                    ; the next one is where it was left last time
        divul.l cards_there,d1:d0
        move.l  d1,card_now
        rts
.read:  lea     post_text,a1
        move.l  #POST_MOST-1,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .none
        lea     post_text,a1
        clr.b   (a1,d0.l)
        bra     post_read
.none:  moveq   #0,d0
        rts

; What is at post_text → cards, and D0 = cards_there how many (0: none)
post_read:
        lea     post_text,a0
        lea     cards-C_SIZE,a1                 ; A1 the card its lines belong to
        moveq   #0,d7
.line:  tst.b   (a0)
        beq.s   .end
        move.l  a0,a2
.find:  move.b  (a0)+,d0
        beq.s   .last
        cmp.b   #13,d0
        bne.s   .not_return
        clr.b   -1(a0)
.not_return:
        cmp.b   #10,d0
        bne.s   .find
        clr.b   -1(a0)
        bra.s   .whole
.last:  subq.l  #1,a0
.whole: cmp.b   #"T",(a2)
        bne.s   .line
        cmp.b   #"o",1(a2)
        bne.s   .line
        cmp.b   #" ",2(a2)
        bne.s   .line
        bsr.s   .close
        lea     3(a2),a3
        bsr.s   village_named
        tst.l   d0
        bmi.s   .line
        cmp.w   #CARDS_MOST,d7
        bhs.s   .line
        addq.w  #1,d7
        lea     C_SIZE(a1),a1
        move.l  a0,C_TEXT(a1)
        clr.l   C_END(a1)
        move.l  d0,C_TO(a1)
        bra.s   .line
.end:   move.l  a0,a2
        bsr.s   .close
        move.l  d7,cards_there
        move.l  d7,d0
        rts
.close: tst.w   d7                              ; the card before ends here
        beq.s   .closed
        tst.l   C_END(a1)
        bne.s   .closed
        move.l  a2,C_END(a1)
.closed:
        rts

; The village whose name is at A3 → D0 its number, or −1
village_named:
        movem.l d1-d2/a0-a2,-(sp)
        moveq   #0,d0
        lea     village_names,a0
.name:  move.l  (a0)+,a1
        move.l  a3,a2
.letter:
        move.b  (a2)+,d1
        move.b  (a1)+,d2
        beq.s   .ends
        or.b    #$20,d1
        or.b    #$20,d2
        cmp.b   d1,d2
        beq.s   .letter
.no:    addq.l  #1,d0
        cmp.w   #VILLAGES,d0
        blo.s   .name
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts
.ends:  tst.b   d1                              ; (spaces after it do not matter)
        beq.s   .done
        cmp.b   #" ",d1
        bne.s   .no
        move.b  (a2)+,d1
        bra.s   .ends

; The card that is flown now → A0, and the village it is to → A1
card_here:
        move.l  card_now,d0
        mulu.l  #C_SIZE,d0
        lea     cards,a0
        add.l   d0,a0
        move.l  C_TO(a0),d0
        lsl.l   #4,d0
        lea     villages,a1
        add.l   d0,a1
        rts

; ── A frame of the post ────────────────────────────────────────────────────────

post:   cmp.w   #M_POST,mode
        bne     .none
        bsr.s   card_here
        movem.l (a1),d0-d2                      ; the way there
        add.l   #11500,d2
        movem.l d0-d2,goal
        sub.l   pos_x,d0
        sub.l   pos_y,d1
        moveq   #11,d4
        lsl.l   d4,d0
        asr.l   d4,d0
        lsl.l   d4,d1
        asr.l   d4,d1
        fmove.l d0,fp0
        fmul.x  fp0,fp0
        fmove.l d1,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d0
        move.l  d0,goal_away
        ; a bag in the air
        tst.w   bag_is
        beq.s   .aboard
        bmi.s   .lies
        lea     bag_now,a2
        bsr     bag_step
        beq     .none
        lea     bag_now,a2
        bsr     where_is
        bsr     landed
        move.w  #-150,bag_is                    ; it lies there for a while
        bra     .none
.lies:  addq.w  #1,bag_is
.aboard:
        clr.w   sight_is
        tst.w   bag_is
        bne     .none
        move.w  pressed,d0
        and.w   #$000C,d0                       ; Space, X or Y
        bne.s   .throw
        cmp.l   #SIGHT,goal_away
        bhi     .none
        lea     bag_trial,a2                    ; where would it land?
        bsr     bag_thrown
        move.w  #240-1,d7                       ; (high up it is not looked at every frame how far it is to the ground)
        moveq   #0,d1
.trial: movem.w d1/d7,-(sp)
        lea     bag_trial,a2
        tst.w   d1
        beq.s   .look
        bsr     bag_move
        movem.w (sp)+,d1/d7
        subq.w  #1,d1
        dbf     d7,.trial
        bra.s   .none
.look:  bsr     bag_step
        beq.s   .falls
        addq.l  #4,sp
        lea     bag_trial,a2
        bsr     where_is
        addq.w  #1,d0
        move.w  d0,sight_is
        bra.s   .none
.falls: move.l  d1,d0
        movem.w (sp)+,d1/d7
        moveq   #10,d1
        lsr.l   d1,d0
        move.l  d0,d1
        dbf     d7,.trial
        bra.s   .none
.throw: tst.w   card_step                       ; (on the way there it puts the card one reads away)
        beq.s   .thrown
        cmp.l   #SIGHT,goal_away
        bls.s   .thrown
        cmp.w   #CARD_READ,card_step
        blo.s   .none
        move.w  #1,card_left
        bra.s   .none
.thrown:
        lea     bag_now,a2
        bsr.s   bag_thrown
        move.w  #1,bag_is
        move.w  #20,whoosh
.none:  move.l  pos_z,last_z
        rts

; A bag leaves the ship: A2 where it is kept
bag_thrown:
        move.l  yaw,d0
        bsr     way
        move.l  speed,d0
        lsr.l   #8,d0
        add.l   #THROW,d0
        fmove.d way_sin,fp0
        fmul.l  d0,fp0
        fmove.l fp0,d3
        neg.l   d3
        fmove.d way_cos,fp0
        fmul.l  d0,fp0
        fmove.l fp0,d4
        movem.l pos_x,d0-d2
        sub.l   #250,d2
        move.l  pos_z,d5
        sub.l   last_z,d5
        movem.l d0-d5,(a2)
        fmove.d way_sin,fp0
        fmul.l  #-GLIDE,fp0
        fmove.l fp0,B_GX(a2)
        fmove.d way_cos,fp0
        fmul.l  #GLIDE,fp0
        fmove.l fp0,B_GY(a2)
        rts

; The bag A2 a frame later → D0 = 1 if it has landed, or D1 how high above the ground it is
bag_step:
        bsr.s   bag_move
        bsr     ground
        move.l  d4,d1
        sub.l   d2,d1
        ble.s   .down
        moveq   #0,d0
        rts
.down:  move.l  d2,B_Z(a2)
        moveq   #1,d0
        rts

bag_move:
        movem.l (a2),d2-d7
        add.l   d5,d2
        and.l   #(MAP*TILE)-1,d2
        add.l   d6,d3
        and.l   #(MAP*TILE)-1,d3
        tst.w   opt_bag
        bne.s   .free
        move.l  B_GX(a2),d0                     ; the parachute brakes it
        sub.l   d5,d0
        asr.l   #3,d0
        add.l   d0,d5
        move.l  B_GY(a2),d0
        sub.l   d6,d0
        asr.l   #3,d0
        add.l   d0,d6
        move.l  #-FALL,d0
        bra.s   .falls
.free:  move.l  #-FREE_FALL,d0
.falls: sub.l   d7,d0
        asr.l   #4,d0
        add.l   d0,d7
        add.l   d7,d4
        movem.l d2-d7,(a2)
        rts

; Where the bag A2 has landed → D0: 0 on the square, 1 in the village, 2 in the sea, 3 somewhere else
where_is:
        movem.l (a2),d0-d2
        sub.l   goal,d0
        sub.l   goal+4,d1
        moveq   #11,d3
        lsl.l   d3,d0
        asr.l   d3,d0
        lsl.l   d3,d1
        asr.l   d3,d1
        fmove.l d0,fp0
        fmul.x  fp0,fp0
        fmove.l d1,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d1
        lea     squares,a0
        move.w  opt_square,d0
        move.l  (a0,d0.w*4),d3
        moveq   #0,d0
        cmp.l   d3,d1
        bls.s   .is
        moveq   #1,d0
        cmp.l   #IN_VILLAGE,d1
        bls.s   .is
        moveq   #2,d0
        tst.l   d2
        ble.s   .is
        moveq   #3,d0
.is:    rts

; The bag is down, D0 where: it is read there, or nobody finds it
landed: lea     landings,a0
        move.l  (a0,d0.w*4),a0
        cmp.w   #1,d0
        bhi.s   .lost
        blo.s   .square
        bra.s   .there
.square:
        addq.l  #1,on_square
.there: movem.l a0,-(sp)
        move.w  #(4*8)+1,bells
        addq.l  #1,delivered
        bsr     card_here
        move.l  a0,card_read
        move.w  #S_LINES,card_step
        clr.w   lines_there
        clr.l   piece_at
        move.w  #CARD_TIME,card_left
        move.l  card_now,d0                     ; and the next one
        addq.l  #1,d0
        cmp.l   cards_there,d0
        blo.s   .more
        moveq   #0,d0
.more:  move.l  d0,card_now
        bsr     settings_save
        movem.l (sp)+,a0
.lost:  bra     say

; ── What is seen of it ─────────────────────────────────────────────────────────

; The ring on the ground where the bag would land
sight:  tst.w   sight_is
        beq     .none
        cmp.w   #M_POST,mode
        bne     .none
        tst.w   opt_ring
        bne     .none
        bsr     whole_turn
        lea     ring_points,a3
        lea     sight_rings,a2
        moveq   #2-1,d7
.circle:
        fmove.w (a2)+,fp6
        lea     sines,a1
        moveq   #8-1,d6
.point: fmove.s (a1)+,fp0
        fmul.x  fp6,fp0
        fmove.s (a1)+,fp1
        fmul.x  fp6,fp1
        addq.l  #8,a1                           ; (every other of the ring's)
        fmove.l fp0,d0
        add.l   bag_trial+B_X,d0
        fmove.l fp1,d1
        add.l   bag_trial+B_Y,d1
        move.l  d0,d2
        move.l  d1,d3
        and.l   #(MAP*TILE)-1,d2
        and.l   #(MAP*TILE)-1,d3
        bsr     ground
        bsr     on_screen
        beq     .none
        move.l  d0,(a3)+
        move.l  d1,(a3)+
        dbf     d6,.point
        dbf     d7,.circle
        move.w  sight_is,d0                     ; on the square it flashes
        lea     sight_inks,a0
        moveq   #0,d1
        move.b  -1(a0,d0.w),d1
        cmp.w   #1,d0
        bne.s   .still
        move.l  clock,d0
        and.w   #8,d0
        beq.s   .still
        moveq   #1,d1
.still: lea     fours,a0
        move.l  (a0,d1.w*4),d5
        lea     ring_points,a4
        moveq   #0,d6
.piece: move.w  d6,d3
        addq.w  #1,d3
        and.w   #7,d3
        lea     shape,a0
        move.l  (a4,d6.w*8),(a0)+
        move.l  4(a4,d6.w*8),(a0)+
        move.l  (a4,d3.w*8),(a0)+
        move.l  4(a4,d3.w*8),(a0)+
        move.l  64(a4,d3.w*8),(a0)+
        move.l  68(a4,d3.w*8),(a0)+
        move.l  64(a4,d6.w*8),(a0)+
        move.l  68(a4,d6.w*8),(a0)+
        movem.l d5-d6/a4,-(sp)
        move.l  d5,a5
        moveq   #4,d7
        bsr     polygon
        movem.l (sp)+,d5-d6/a4
        addq.w  #1,d6
        cmp.w   #8,d6
        blo.s   .piece
.none:  rts

; The bag under its parachute, or on the ground with the parachute beside it
bag:    tst.w   bag_is
        beq     .none
        cmp.w   #M_TITLE,mode
        beq     .none
        bsr     whole_turn
        movem.l bag_now,d0-d2
        bsr     on_screen
        beq     .none
        move.l  d0,d5                           ; D5, D6 where, and D4 how large: 65536 times
        move.l  d1,d6
        move.l  #LENS*16*65536/8,d4             ; (an eighth of it: the shapes are in eighths)
        divs.l  d3,d4
        moveq   #0,d0
        tst.w   bag_is
        smi     d0
        and.w   #1,d0
        tst.w   opt_bag
        beq.s   .under
        addq.w  #2,d0
.under: lea     bag_shapes,a2
        move.l  (a2,d0.w*4),a2
.shape: move.w  (a2)+,d7                        ; each part: how many corners, its colour, and they
        beq.s   .none
        move.w  (a2)+,d1
        lea     fours,a0
        move.l  (a0,d1.w*4),a5
        lea     shape,a0
        move.w  d7,d3
        subq.w  #1,d3
.point: move.w  (a2)+,d0
        ext.l   d0
        muls.l  d4,d0
        swap    d0
        ext.l   d0
        add.l   d5,d0
        move.l  d0,(a0)+
        move.w  (a2)+,d0
        ext.l   d0
        muls.l  d4,d0
        swap    d0
        ext.l   d0
        neg.l   d0
        add.l   d6,d0
        move.l  d0,(a0)+
        dbf     d3,.point
        ext.l   d7
        movem.l d4-d6/a2,-(sp)
        bsr     polygon
        movem.l (sp)+,d4-d6/a2
        bra.s   .shape
.none:  rts

; ── The card ───────────────────────────────────────────────────────────────────

; card_step: a little of it each frame, so that no frame is missed
S_LINES         equ     1                       ; its text parted into lines, a line a frame
S_PAPER         equ     2                       ; the paper, …
S_EDGE          equ     3                       ; … its edge and what is printed on it, …
S_TEXT          equ     4                       ; … each of its lines and who it is to, …
S_COLUMNS       equ     S_TEXT+LINES_MOST+1     ; … and each column as the sprites want it
CARD_READ       equ     S_COLUMNS+(CARD_W/64)   ; from here on it is seen

card:   move.w  card_step,d0
        beq     .none
        cmp.w   #S_LINES,d0
        beq     card_lines
        cmp.w   #S_PAPER,d0
        beq     card_paper
        cmp.w   #S_EDGE,d0
        beq     card_edge
        cmp.w   #S_COLUMNS,d0
        blo     card_text
        cmp.w   #CARD_READ,d0
        blo     card_column
        move.l  #CARD_Y<<16,d1                  ; it comes down from the top, and goes up again
        cmp.w   #M_POST,mode
        bne.s   .away
        subq.w  #1,card_left
        bpl.s   .stays
.away:  clr.w   card_left
        move.l  #-(CARD_H+8)<<16,d1
.stays: move.l  card_y,d2
        sub.l   d2,d1
        asr.l   #3,d1
        add.l   d1,d2
        move.l  d2,card_y
        tst.w   card_left
        bne.s   .seen
        cmp.l   #-(CARD_H)<<16,d2
        bgt.s   .seen
        clr.w   card_step
        moveq   #0,d3
        bra.s   .put
.seen:  moveq   #SPR_ON|(3<<SPR_PRIO),d3
.put:   lea     VID+VID_SPRITE+(CARD_SPRITE*VID_SPRITE_SIZE),a0
        lea     card_pixels,a1
        move.l  #CARD_X<<16,d0
        moveq   #(CARD_W/64)-1,d7
.column:
        move.w  d3,SPR_CTRL(a0)
        clr.w   SPR_ALPHA(a0)
        move.l  d0,SPR_X(a0)
        move.l  d2,SPR_Y(a0)
        move.l  a1,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        lea     64*64(a1),a1
        move.w  d3,SPR_CTRL(a0)
        clr.w   SPR_ALPHA(a0)
        move.l  d0,SPR_X(a0)
        move.l  d2,d1
        add.l   #64<<16,d1
        move.l  d1,SPR_Y(a0)
        move.l  a1,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #CARD_H-64,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        lea     64*(CARD_H-64)(a1),a1
        add.l   #64<<16,d0
        dbf     d7,.column
.none:  rts

; What is written on it is parted into lines that have room: one more each time
card_lines:
        move.l  card_read,a0
        move.l  C_END(a0),a4
        move.w  lines_there,d7
        bne.s   .on
        move.l  C_TEXT(a0),line_at
.on:    move.l  line_at,a2
        move.w  d7,d0
        mulu.w  #LINE_MOST,d0
        lea     line_texts,a3
        add.l   d0,a3
.line:  cmp.l   a4,a2                           ; to where there is something
        bhs.s   .end
        move.b  (a2),d0
        beq.s   .next
        cmp.b   #" ",d0
        beq.s   .next
        cmp.b   #"#",d0
        bne.s   .piece
.skip:  tst.b   (a2)+
        bne.s   .skip
        bra.s   .line
.next:  addq.l  #1,a2
        bra.s   .line
.piece: move.l  a2,a0
        move.l  a3,a1
        move.w  #LINE_MOST-2,d0
.copy:  move.b  (a0)+,(a1)+
        beq.s   .copied
        dbf     d0,.copy
        clr.b   (a1)                            ; (there is more: not in the middle of a word)
        bra.s   .back
.copied:
        subq.l  #1,a1                           ; A1 its end
.measure:
        move.l  a3,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.l   #CARD_TEXT,d0
        bls.s   .fits
.back:  cmp.l   a3,a1                           ; a word less
        bls.s   .fits
        cmp.b   #" ",-(a1)
        bne.s   .back
        clr.b   (a1)
        bra.s   .measure
.fits:  move.l  a1,d0
        sub.l   a3,d0
        bne.s   .some
        moveq   #1,d0
.some:  add.l   d0,a2
        move.l  a2,line_at
        addq.w  #1,d7
        move.w  d7,lines_there
        cmp.w   #LINES_MOST,d7
        blo.s   .more
.end:   move.w  #S_PAPER,card_step
.more:  rts

card_paper:
        move.l  #-(CARD_H+8)<<16,card_y
        move.l  #PAPER*$01010101,d0             ; the paper, and its edge
        move.l  d0,d1
        move.l  d0,d2
        move.l  d0,d3
        lea     card_whole+(CARD_W*CARD_H),a0
        move.w  #(CARD_W*CARD_H/64)-1,d4
.fill:  movem.l d0-d3,-(a0)
        movem.l d0-d3,-(a0)
        movem.l d0-d3,-(a0)
        movem.l d0-d3,-(a0)
        dbf     d4,.fill
        addq.w  #1,card_step
        rts

card_edge:
        bsr     card_canvas
        moveq   #EDGE-256,d5
        and.l   #$FF,d5
        moveq   #0,d1
        moveq   #0,d2
        move.l  #CARD_W,d3
        moveq   #CARD_H,d4
        rom     ROM_GFXFRAME
        moveq   #1,d1
        moveq   #1,d2
        move.l  #CARD_W-2,d3
        moveq   #CARD_H-2,d4
        rom     ROM_GFXFRAME
        move.l  #EDGE,d5                        ; the line down it, and three to write on
        move.l  #372,d1
        moveq   #12,d2
        moveq   #1,d3
        moveq   #CARD_H-24,d4
        rom     ROM_GFXFILL
        moveq   #58,d2
        moveq   #3-1,d7
.rule:  move.l  #388,d1
        moveq   #108,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
        add.l   #14,d2
        dbf     d7,.rule
        lea     stamp,a0
        move.l  #CARD_W-50,d1
        moveq   #8,d2
        moveq   #40,d3
        moveq   #44,d4
        rom     ROM_GFXPICTURE
        addq.w  #1,card_step
        rts

card_canvas:
        lea     card_whole,a0
        move.l  #CARD_W,d1
        move.l  #CARD_W,d2
        moveq   #CARD_H,d3
        rom     ROM_GFXCANVAS
        rts

; Its line D0 − S_TEXT, some words of it each time, or who it is to
card_text:
        subq.w  #S_TEXT,d0
        move.w  d0,d7
        bsr     card_canvas
        cmp.w   #LINES_MOST,d7
        beq     .to
        cmp.w   lines_there,d7
        bhs     .none
        movem.l piece_x,d2/d5                   ; (D5 where it goes on and D2 how far down)
        exg     d2,d5
        move.l  piece_at,a2
        move.l  a2,d0
        bne.s   .text
        moveq   #15,d2
        mulu.w  d7,d2
        add.l   #12,d2
        move.w  d7,d0
        mulu.w  #LINE_MOST,d0
        lea     line_texts,a2
        add.l   d0,a2
        moveq   #18,d5
        cmp.b   #"-",(a2)                       ; who it is from: to the right, at the foot
        bne.s   .text
        move.l  a2,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #CARD_TEXT+20,d5
        sub.l   d0,d5
        moveq   #CARD_H-22,d2
.text:  lea     piece,a1
        moveq   #0,d0
.letter:
        move.b  (a2)+,d1
        beq.s   .last
        move.b  d1,(a1)+
        addq.w  #1,d0
        cmp.w   #14,d0
        blo.s   .letter
        cmp.b   #" ",d1
        bne.s   .letter
        clr.b   (a1)
        lea     piece,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        add.l   d5,d0
        move.l  d0,piece_x
        move.l  d2,piece_y
        move.l  a2,piece_at
        bra.s   .draw
.last:  clr.b   (a1)
        clr.l   piece_at
        addq.w  #1,card_step
.draw:  lea     piece,a0
        move.l  d5,d1
        move.l  #INK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts
.none:  addq.w  #1,card_step
        rts
.to:    addq.w  #1,card_step
        move.l  card_read,a0
        move.l  C_TO(a0),d0
        lea     village_names,a0
        move.l  (a0,d0.w*4),a0
        move.l  #390,d1
        moveq   #45,d2
        move.l  #INK,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        rts

; Its column D0 − S_COLUMNS is put where its two sprites have it
card_column:
        addq.w  #1,card_step
        sub.w   #S_COLUMNS,d0
        ext.l   d0
        lea     card_whole,a0
        lsl.l   #6,d0
        add.l   d0,a0
        lea     card_pixels,a1
        mulu.w  #CARD_H,d0
        add.l   d0,a1
        moveq   #CARD_H-1,d1
.line:  movem.l (a0)+,d2-d7/a2-a3
        movem.l d2-d7/a2-a3,(a1)
        movem.l (a0)+,d2-d7/a2-a3
        movem.l d2-d7/a2-a3,32(a1)
        lea     64(a1),a1
        lea     CARD_W-64(a0),a0
        dbf     d1,.line
        rts

        data
        even
villages:       incbin  "villages.bin"
village_names:  dc.l    vn_0,vn_1,vn_2,vn_3,vn_4,vn_5,vn_6,vn_7,vn_8
landings:       dc.l    txt_square,txt_there,txt_sea,txt_lost
sight_rings:    dc.w    3300,2500                ; (wide enough to be seen round the ship)
sight_inks:     dc.b    CORAL,LAMP,1,1
                even
; the bag's parts, in eighths of its real size from its middle: how many corners, the colour, x and y against the clock
squares:        dc.l    12000,7500,4500         ; so near its middle is on the square: large, as built, small
bag_shapes:     dc.l    bag_up,bag_down, bag_alone,bag_lies
bag_alone:      dc.w    4,BAG_DARK, -1500,-1500, 1500,-1500, 1300,1500, -1300,1500
                dc.w    4,BAG_LIGHT, -1200,-1300, 1200,-1300, 1050,1300, -1050,1300
                dc.w    0
bag_up:         dc.w    4,EDGE, -4600,7600, -500,1500, -300,1500, -4200,7600
                dc.w    4,EDGE, 4200,7600, 300,1500, 500,1500, 4600,7600
                dc.w    4,BAG_DARK, -1500,-1500, 1500,-1500, 1300,1500, -1300,1500
                dc.w    4,BAG_LIGHT, -1200,-1300, 1200,-1300, 1050,1300, -1050,1300
                dc.w    5,CORAL, -4800,7400, -2400,8000, -1700,11300, -3000,10700, -4300,9400
                dc.w    5,PAPER, -2400,8000, 0,8200, 0,11600, -900,11600, -1700,11300
                dc.w    5,CORAL, 0,8200, 2400,8000, 1700,11300, 900,11600, 0,11600
                dc.w    5,PAPER, 2400,8000, 4800,7400, 4300,9400, 3000,10700, 1700,11300
                dc.w    0
bag_down:       dc.w    5,CORAL, 1500,-100, 7000,-100, 6200,1300, 4200,2000, 2400,1200
                dc.w    4,PAPER, 3000,-100, 5000,-100, 4800,1700, 3600,1700
bag_lies:       dc.w    4,BAG_DARK, -1500,-300, 1500,-300, 1300,2700, -1300,2700
                dc.w    4,BAG_LIGHT, -1200,-100, 1200,-100, 1050,2500, -1050,2500
                dc.w    0
vn_0:           dc.b    "Fern Hollow",0
vn_1:           dc.b    "Heron Bay",0
vn_2:           dc.b    "Saltmarsh",0
vn_3:           dc.b    "Plum Harbour",0
vn_4:           dc.b    "Thistle Down",0
vn_5:           dc.b    "Far End",0
vn_6:           dc.b    "Kettle Point",0
vn_7:           dc.b    "Owl's Reach",0
vn_8:           dc.b    "Little Hours",0
txt_square:     dc.b    "RIGHT ON THE SQUARE!",0
txt_there:      dc.b    "THERE. THEY HAVE FOUND IT",0
txt_sea:        dc.b    "IN THE SEA. TRY AGAIN",0
txt_lost:       dc.b    "NOBODY FINDS IT THERE. TRY AGAIN",0
name_mine:      dc.b    "my postcards.txt",0
name_cards:     dc.b    "postcards.txt",0
                even
stamp:          incbin  "stamp.bin"
own_cards:      incbin  "postcards.txt"
own_cards_end:
                even

        bss
        even
card_now:       ds.l    1                       ; which card is flown
cards_there:    ds.l    1
card_read:      ds.l    1                       ; the one that is read
card_y:         ds.l    1
line_at:        ds.l    1                       ; … and where its next line begins
piece_at:       ds.l    1                       ; the rest of the line that is being written, and where
piece_x:        ds.l    1
piece_y:        ds.l    1                       ; (right after it)
goal:           ds.l    3                       ; what the arrow is over
goal_away:      ds.l    1
last_z:         ds.l    1
bag_now:        ds.b    B_SIZE
bag_trial:      ds.b    B_SIZE
card_step:      ds.w    1
card_left:      ds.w    1
lines_there:    ds.w    1
bag_is:         ds.w    1                       ; 0 aboard, 1 in the air, less than 0 on the ground
sight_is:       ds.w    1                       ; 0 not seen, 1 it would be on the square, 2 in the village, 3 in the sea, 4
whoosh:         ds.w    1
                ds.b    C_SIZE
cards:          ds.b    C_SIZE*CARDS_MOST
line_texts:     ds.b    LINE_MOST*LINES_MOST
piece:          ds.b    LINE_MOST
post_text:      ds.b    POST_MOST
                even
card_whole:     ds.b    CARD_W*CARD_H
card_pixels:    ds.b    CARD_W*CARD_H
