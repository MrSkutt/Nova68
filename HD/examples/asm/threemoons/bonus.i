; Three Moons: the bonus rounds, after every second round of a game here (online there are none). In the one small
; moons come flying from both sides, each colour at its own height, which has its own blows; in the other fireworks
; are thrown onto the deck, to be swept out over the sea before their fuses have burnt down. Only the players are on
; the deck; the same moves, the same blows. A hundred points each, and a thousand for all of them.

        text
BONUS_MOONS     equ     24                      ; how many come
BONUS_FIRES     equ     16
N_THINGS        equ     8                       ; at most at once
N_SPARKS        equ     128
MOON_LOW        equ     12                      ; the three heights: a sweep's, a kick's, a high one's
MOON_MID        equ     56
MOON_HIGH       equ     92
FIRE_MID        equ     16                      ; a firework's middle, when it stands on the deck

; a moon or a firework
BT_KIND         equ     0                       ; W  0 none, 1 here, 2 struck: on its way up and out
BT_LOOK         equ     2                       ; W  its colour
BT_X            equ     4                       ; L  16.16
BT_Y            equ     8                       ; L  16.16: its middle, over the deck
BT_VX           equ     12                      ; L
BT_VY           equ     16                      ; L
BT_T            equ     20                      ; W  frames: since it was struck, or left of a fuse
BT_FULL         equ     22                      ; W  the whole fuse
BT_SIZE         equ     24

; a spark
SK_LIFE         equ     0                       ; W  frames left
SK_LOOK         equ     2                       ; W  its colour, 0–4
SK_X            equ     4                       ; L  16.16 on the screen
SK_Y            equ     8                       ; L
SK_VX           equ     12                      ; L
SK_VY           equ     16                      ; L
SK_FLASH        equ     20                      ; W  1: the flash itself: large, and soon gone
SK_SIZE         equ     22
SPARK_LIFE      equ     56

; In LEVEL is the round to come: the bonus round before it
bonus_open:
        movem.l d0-d1/a0/a6,-(sp)
        bsr     new_round
        move.w  #ST_BONUS,state
        clr.w   bonus_step
        clr.w   bonus_got
        move.w  #30,bonus_wait
        moveq   #0,d0                           ; before the third, the seventh …: the moons; the others the fireworks
        moveq   #BONUS_MOONS,d1
        btst    #1,level+1
        bne.s   .kind
        moveq   #1,d0
        moveq   #BONUS_FIRES,d1
.kind:  move.w  d0,bonus_kind
        move.w  d1,bonus_all
        move.w  d1,bonus_left
        lea     things,a0
        move.w  #((N_THINGS*BT_SIZE)+(N_SPARKS*SK_SIZE))/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        move.w  #320,fighters+FT_POS            ; alone in the middle; two a little apart, back to back
        tst.w   fighters+FT_WHO
        beq.s   .blue
        tst.w   fighters+(2*FT_SIZE)+FT_WHO
        beq.s   .placed
        move.w  #270,fighters+FT_POS
        move.w  #-1,fighters+FT_FACE
        move.w  #1,fighters+(2*FT_SIZE)+FT_FACE
        move.w  #370,fighters+(2*FT_SIZE)+FT_POS
        bra.s   .placed
.blue:  move.w  #320,fighters+(2*FT_SIZE)+FT_POS
.placed:
        movem.l (sp)+,d0-d1/a0/a6
        rts

; → Z set: A6 is not on the deck (in a bonus round only the players are)
is_here:
        cmp.w   #ST_BONUS,state
        bne.s   .yes
        tst.w   FT_WHO(a6)
.yes:   rts

run_bonus:
        tst.w   esc_new
        bne     game_end
        move.w  bonus_step,d0
        beq.s   .intro
        cmp.w   #1,d0
        beq     .play
        ; how it went, then the next round
        bsr     poses
        bsr     sparks_on
        cmp.w   #60,state_t
        blo.s   .done
        tst.w   start_new
        bne     new_round
        cmp.w   #300,state_t
        bhs     new_round
.done:  rts
        ; what is to be done (a kick: at once)
.intro: lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.bow:   bsr     advance
        lea     FT_SIZE(a6),a6
        dbf     d7,.bow
        cmp.w   #230,state_t
        bhs.s   .begin
        cmp.w   #30,state_t
        blo.s   .done
        tst.w   start_new
        beq.s   .done
.begin: move.w  #1,bonus_step
        clr.w   state_t
        lea     fighters,a6                     ; (still bowing, some of them)
        moveq   #N_FIGHT-1,d7
.stand: moveq   #M_STAND,d0
        bsr     set_move
        lea     FT_SIZE(a6),a6
        dbf     d7,.stand
        moveq   #5,d0
        bra     sfx
.play:  moveq   #3,d0                           ; as fast as the fights are
        add.b   opts+OPT_SPEED,d0
        add.w   d0,speed_n
.step:  cmp.w   #4,speed_n
        blo.s   .done
        subq.w  #4,speed_n
        bsr.s   bonus_on
        cmp.w   #1,bonus_step
        beq.s   .step
        rts

; One frame of it
bonus_on:
        tst.w   stop
        beq.s   .go
        subq.w  #1,stop
        rts
.go:    lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.one:   move.w  #1,FT_DOWN(a6)                  ; (those not here are in nobody's way)
        tst.w   FT_WHO(a6)
        beq.s   .next
        clr.w   FT_DOWN(a6)
        cmp.w   #M_FALL,FT_MOVE(a6)
        blo.s   .up
        cmp.w   #M_TRIP,FT_MOVE(a6)
        bhi.s   .up
        move.w  #1,FT_DOWN(a6)
.up:    bsr     advance
        bsr     bonus_turn
        bsr     played
        bsr     act
        bsr     move_body
.next:  lea     FT_SIZE(a6),a6
        dbf     d7,.one
        bsr     apart
        bsr     bonus_new
        bsr     things_on
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.blows: tst.w   FT_WHO(a6)
        beq.s   .none
        bsr     bonus_blow
        bsr     bonus_hurt
.none:  lea     FT_SIZE(a6),a6
        dbf     d7,.blows
        bsr     sparks_on
        ; over, when all have come and gone?
        tst.w   bonus_left
        bne.s   .done
        lea     things,a0
        moveq   #N_THINGS-1,d0
.left:  tst.w   (a0)
        bne.s   .done
        lea     BT_SIZE(a0),a0
        dbf     d0,.left
        bra.s   bonus_end
.done:  rts

bonus_end:
        movem.l d0-d2/a0,-(sp)
        move.w  #2,bonus_step
        clr.w   state_t
        move.w  fighters+FT_POINTS,d0
        move.w  fighters+(2*FT_SIZE)+FT_POINTS,d1
        move.w  d0,d2
        add.w   d1,d2
        move.w  d2,bonus_got
        cmp.w   bonus_all,d2                    ; every one of them: a thousand more
        bne.s   .some
        lea     fighters,a0
        tst.w   FT_WHO(a0)
        beq.s   .blue
        add.l   #1000,score
.blue:  tst.w   FT_WHO+(2*FT_SIZE)(a0)
        beq.s   .some
        add.l   #1000,score2
.some:  move.w  #-1,winner                      ; whose arm goes up: with two the one with the most, …
        tst.w   fighters+FT_WHO
        beq.s   .one
        tst.w   fighters+(2*FT_SIZE)+FT_WHO
        beq.s   .one
        cmp.w   d1,d0
        beq.s   .best
        sge     d2
        addq.b  #1,d2                           ; (0 White, 1)
        and.w   #1,d2
        add.w   d2,d2
        move.w  d2,winner
        bra.s   .best
.one:   add.w   d2,d2                           ; … alone if it was half of them
        cmp.w   bonus_all,d2
        blo.s   .best
        clr.w   winner
        tst.w   fighters+FT_WHO
        bne.s   .best
        move.w  #2,winner
.best:  bsr     new_best
        moveq   #5,d0
        bsr     sfx
        movem.l (sp)+,d0-d2/a0
        rts

; ── The players ─────────────────────────────────────────────────────────────

; A6, if it is free, turns to the nearest: of the moons those that are coming
bonus_turn:
        movem.l d0-d6/a4,-(sp)
        bsr     is_free
        bne.s   .done
        move.w  #NEAR_NONE,d5
        move.w  #NEAR_NONE,d6
        lea     things,a4
        moveq   #N_THINGS-1,d2
.one:   cmp.w   #1,BT_KIND(a4)
        bne.s   .next
        move.w  BT_X(a4),d0
        sub.w   FT_POS(a6),d0
        move.w  BT_VX(a4),d1
        eor.w   d0,d1                           ; (the way it goes and the side it is on)
        bmi.s   .comes
        tst.w   bonus_kind
        beq.s   .next
.comes: muls.w  FT_FACE(a6),d0
        bmi.s   .behind
        cmp.w   d5,d0
        bge.s   .next
        move.w  d0,d5
        bra.s   .next
.behind:
        neg.w   d0
        cmp.w   d6,d0
        bge.s   .next
        move.w  d0,d6
.next:  lea     BT_SIZE(a4),a4
        dbf     d2,.one
        cmp.w   #NEAR_NONE,d6
        bge.s   .done
        add.w   #22,d6
        cmp.w   d6,d5
        blt.s   .done
        neg.w   FT_FACE(a6)
.done:  movem.l (sp)+,d0-d6/a4
        rts

; Does A6 strike any of them now?
bonus_blow:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  FT_LINE(a6),a2
        tst.w   MV_GIVES(a2)
        beq.s   .done
        tst.w   FT_DOWN(a6)
        bne.s   .done
        move.w  MV_X(a2),d6
        move.w  MV_Y(a2),d7
        bsr.s   .place
        move.w  MV_X2(a2),d6
        move.w  MV_Y2(a2),d7
        beq.s   .done
        bsr.s   .place
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
        ; D6, D7 = where the hand or the foot is, from A6's feet (as it faces)
.place: lea     things,a4
        moveq   #N_THINGS-1,d5
.one:   cmp.w   #1,BT_KIND(a4)
        bne.s   .next
        move.w  BT_X(a4),d0
        sub.w   FT_POS(a6),d0
        muls.w  FT_FACE(a6),d0
        move.w  d6,d1
        bpl.s   .ahead
        neg.w   d0
        neg.w   d1
.ahead: cmp.w   #-4,d0                          ; from the body to a little past the hand
        blt.s   .next
        add.w   #20,d1
        cmp.w   d1,d0
        bgt.s   .next
        move.w  BT_Y(a4),d2                     ; and as high as it
        sub.w   d7,d2
        sub.w   FT_AIR(a6),d2
        bpl.s   .high
        neg.w   d2
.high:  cmp.w   #18,d2
        bgt.s   .next
        bsr.s   bonus_struck
.next:  lea     BT_SIZE(a4),a4
        dbf     d5,.one
        rts

; A6 has struck A4: up and out it goes, a hundred points
bonus_struck:
        movem.l d0-d4/a0-a1,-(sp)
        addq.w  #1,FT_POINTS(a6)
        lea     fighters,a0                     ; (White is player 1, Blue player 2)
        cmp.l   a0,a6
        bne.s   .other
        add.l   #100,score
        bra.s   .away
.other: add.l   #100,score2
.away:  bsr     bonus_away
        moveq   #100,d0
        move.w  BT_X(a4),d1
        move.w  #FLOOR_Y-30,d2
        sub.w   BT_Y(a4),d2
        bsr     pop_at
        move.w  BT_X(a4),d1
        move.w  #FLOOR_Y,d2
        sub.w   BT_Y(a4),d2
        move.w  d1,burst_x
        move.w  d2,burst_y
        move.w  #16,burst_t
        moveq   #8,d0
        move.w  BT_LOOK(a4),d3
        move.w  #500,d4
        bsr     sparks
        move.w  #2,stop
        moveq   #6,d0
        bsr     sfx
        movem.l (sp)+,d0-d4/a0-a1
        rts

; A4 flies up, away from A6, and not out of the picture
OUT_TIME        equ     46                      ; frames till it is gone

bonus_away:
        movem.l d0-d1,-(sp)
        move.w  #2,BT_KIND(a4)
        clr.w   BT_T(a4)
        move.w  #160,d0                         ; how far to the side
        move.l  #$50000,d1
        tst.w   bonus_kind
        beq.s   .moon
        moveq   #92,d0
        move.l  #$70000,d1
.moon:  move.l  d1,BT_VY(a4)
        move.w  BT_X(a4),d1
        cmp.w   FT_POS(a6),d1
        bge.s   .right
        neg.w   d0
.right: add.w   d1,d0
        cmp.w   #64,d0
        bge.s   .left
        moveq   #64,d0
.left:  cmp.w   #SW-64,d0
        ble.s   .in
        move.w  #SW-64,d0
.in:    sub.w   d1,d0
        muls.w  #65536/(4*OUT_TIME),d0          ; (16.16 a frame)
        lsl.l   #2,d0
        move.l  d0,BT_VX(a4)
        movem.l (sp)+,d0-d1
        rts

; Is A6 struck by a moon? Parried they go up as well, but give nothing
bonus_hurt:
        movem.l d0-d5/a0-a4,-(sp)
        tst.w   bonus_kind
        bne     .done
        tst.w   FT_DOWN(a6)
        bne     .done
        move.l  FT_LINE(a6),a0                  ; where its body is
        move.w  MV_PIC(a0),d0
        mulu.w  #PC_SIZE,d0
        lea     frames_table,a3
        add.l   d0,a3
        lea     things,a4
        moveq   #N_THINGS-1,d5
.one:   cmp.w   #1,BT_KIND(a4)
        bne     .next
        move.w  PC_MID(a3),d0
        muls.w  FT_FACE(a6),d0
        add.w   FT_POS(a6),d0
        sub.w   BT_X(a4),d0
        bpl.s   .side
        neg.w   d0
.side:  cmp.w   #15,d0
        bgt     .next
        move.w  BT_Y(a4),d2
        sub.w   FT_AIR(a6),d2
        move.w  PC_LOW(a3),d3
        subq.w  #6,d3
        cmp.w   d3,d2
        blt     .next
        cmp.w   PC_HIGH(a3),d2
        bgt     .next
        cmp.w   #M_BLOCK,FT_MOVE(a6)            ; parried, if it looks that way and it is not at the feet
        bne.s   .falls
        cmp.w   #24,d2
        blt.s   .falls
        move.w  BT_VX(a4),d0
        muls.w  FT_FACE(a6),d0
        bpl.s   .falls
        moveq   #3,d0
        bsr     sfx
        bsr     bonus_away
        bra.s   .next
.falls: moveq   #M_FALL,d0
        cmp.w   #68,d2
        bge.s   .fall
        moveq   #M_TRIP,d0
        cmp.w   #30,d2
        blt.s   .fall
        moveq   #M_FOLD,d0
.fall:  move.l  #$20000,d1                      ; thrown the way it flew
        tst.w   BT_VX(a4)
        bpl.s   .push
        neg.l   d1
.push:  bsr.s   bonus_fall
        bsr     bonus_away
        bra.s   .done
.next:  lea     BT_SIZE(a4),a4
        dbf     d5,.one
.done:  movem.l (sp)+,d0-d5/a0-a4
        rts

; A6 falls: D0 = how (M_…), D1 = thrown so (16.16)
bonus_fall:
        movem.l d0-d1,-(sp)
        bsr     set_move
        move.w  #-1,FT_WANT(a6)
        clr.w   FT_HOLD(a6)
        clr.w   FT_DIR(a6)
        clr.w   FT_BUF(a6)
        move.w  #1,FT_DOWN(a6)
        move.l  d1,FT_PUSH(a6)
        moveq   #2,d0
        bsr     sfx
        movem.l (sp)+,d0-d1
        rts

; ── What comes ──────────────────────────────────────────────────────────────

; A new one, when it is time
bonus_new:
        movem.l d0-d7/a0/a4,-(sp)
        tst.w   bonus_left
        beq     .done
        subq.w  #1,bonus_wait
        bgt     .done
        lea     things,a0                       ; a place for it; how many are here
        sub.l   a4,a4
        moveq   #0,d2
        moveq   #N_THINGS-1,d0
.find:  tst.w   (a0)
        beq.s   .free
        addq.w  #1,d2
        bra.s   .taken
.free:  move.l  a0,a4
.taken: lea     BT_SIZE(a0),a0
        dbf     d0,.find
        move.l  a4,d0
        beq     .done
        move.w  bonus_all,d7                    ; D7: how many have come
        sub.w   bonus_left,d7
        tst.w   bonus_kind
        bne.s   .firework

        moveq   #3,d0                           ; a moon: which of the three heights
        bsr     chance
        move.w  d0,BT_LOOK(a4)
        lea     heights(pc),a0
        move.w  (a0,d0.w*2),BT_Y(a4)
        clr.w   BT_Y+2(a4)
        clr.l   BT_VY(a4)
        move.w  d7,d1                           ; quicker one after another, and from round to round
        mulu.w  #$1300,d1
        add.l   #$24000,d1
        move.w  level,d0
        mulu.w  #$1800,d0
        add.l   d0,d1
        cmp.l   #$60000,d1
        bls.s   .speed
        move.l  #$60000,d1
.speed: move.l  #-24<<16,d2
        moveq   #2,d0
        bsr     chance
        tst.w   d0
        beq.s   .side
        neg.l   d1
        move.l  #(SW+24)<<16,d2
.side:  move.l  d1,BT_VX(a4)
        move.l  d2,BT_X(a4)
        moveq   #74,d1                          ; and closer
        sub.w   d7,d1
        sub.w   d7,d1
        sub.w   level,d1
        cmp.w   #30,d1
        bge.s   .wait
        moveq   #30,d1
.wait:  moveq   #16,d0
        bra     .comes

.firework:
        moveq   #2,d1                           ; two at a time, later three
        cmp.w   #8,level
        blo.s   .most
        moveq   #3,d1
.most:  cmp.w   d1,d2
        bhs     .done
        moveq   #5,d0
        bsr     chance
        move.w  d0,BT_LOOK(a4)
        moveq   #12-1,d6                        ; somewhere not on top of a player or another one
.try:   move.w  #500,d0
        bsr     chance
        add.w   #70,d0
        lea     fighters,a0
        moveq   #N_FIGHT-1,d5
.player:
        tst.w   FT_WHO(a0)
        beq.s   .nobody
        move.w  FT_POS(a0),d1
        bsr     .near
        blt.s   .again
.nobody:
        lea     FT_SIZE(a0),a0
        dbf     d5,.player
        lea     things,a0
        moveq   #N_THINGS-1,d5
.other: cmp.w   #1,BT_KIND(a0)
        bne.s   .none
        move.w  BT_X(a0),d1
        bsr     .near
        blt.s   .again
.none:  lea     BT_SIZE(a0),a0
        dbf     d5,.other
        bra.s   .lands
.again: dbf     d6,.try
.lands: swap    d0
        clr.w   d0
        move.l  d0,BT_X(a4)
        move.l  #344<<16,BT_Y(a4)               ; (it comes down from above)
        clr.l   BT_VX(a4)
        clr.l   BT_VY(a4)
        move.w  level,d1                        ; its fuse: shorter and shorter
        lsl.w   #3,d1
        neg.w   d1
        add.w   #366,d1
        move.w  d7,d0
        lsl.w   #2,d0
        sub.w   d0,d1
        cmp.w   #180,d1
        bge.s   .fuse
        move.w  #180,d1
.fuse:  move.w  d1,BT_T(a4)
        move.w  d1,BT_FULL(a4)
        moveq   #80,d1
        sub.w   d7,d1
        sub.w   d7,d1
        sub.w   level,d1
        cmp.w   #36,d1
        bge.s   .soon
        moveq   #36,d1
.soon:  moveq   #20,d0
.comes: bsr     chance
        add.w   d1,d0
        move.w  d0,bonus_wait
        move.w  #1,BT_KIND(a4)
        subq.w  #1,bonus_left
.done:  movem.l (sp)+,d0-d7/a0/a4
        rts
        ; D0, D1 = two places → less than: too near each other
.near:  sub.w   d0,d1
        bpl.s   .far
        neg.w   d1
.far:   cmp.w   #64,d1
        rts

heights:        dc.w    MOON_LOW,MOON_MID,MOON_HIGH

; All of them a frame on
things_on:
        movem.l d0-d7/a0/a4,-(sp)
        lea     things,a4
        moveq   #N_THINGS-1,d7
.one:   move.w  BT_KIND(a4),d0
        beq     .next
        move.l  BT_VX(a4),d1
        add.l   d1,BT_X(a4)
        cmp.w   #1,d0
        bne.s   .struck
        tst.w   bonus_kind
        bne.s   .fuse
        move.w  BT_X(a4),d0                     ; a moon out at the other side: missed
        tst.w   BT_VX(a4)
        bpl.s   .right
        neg.w   d0
        add.w   #SW,d0
.right: cmp.w   #SW+26,d0
        blt     .next
        clr.w   BT_KIND(a4)
        bra     .next
.fuse:  move.l  BT_VY(a4),d1                    ; a firework falls, bounces, stands
        sub.l   #$3800,d1
        add.l   d1,BT_Y(a4)
        cmp.w   #FIRE_MID,BT_Y(a4)
        bge.s   .falls
        move.l  #FIRE_MID<<16,BT_Y(a4)
        neg.l   d1
        asr.l   #2,d1
        cmp.l   #$8000,d1
        bge.s   .bounce
        moveq   #0,d1
        bra.s   .falls
.bounce:
        moveq   #4,d0
        bsr     sfx
.falls: move.l  d1,BT_VY(a4)
        subq.w  #1,BT_T(a4)
        bgt     .next
        bsr     goes_off
        bra     .next
.struck:
        move.l  BT_VY(a4),d1
        add.l   d1,BT_Y(a4)
        move.l  #$2800,d2
        tst.w   bonus_kind
        beq.s   .slower
        move.l  #$1C00,d2
.slower:
        sub.l   d2,BT_VY(a4)
        addq.w  #1,BT_T(a4)
        cmp.w   #OUT_TIME,BT_T(a4)
        blo.s   .next
        clr.w   BT_KIND(a4)                     ; high over the sea: out it goes, …
        move.w  BT_X(a4),d1
        move.w  #FLOOR_Y,d2
        sub.w   BT_Y(a4),d2
        move.w  BT_LOOK(a4),d3
        moveq   #7,d0
        move.w  #300,d4
        tst.w   bonus_kind
        beq.s   .sparks
        bsr     flash                           ; … a firework as it was meant to
        moveq   #40,d0
        move.w  #800,d4
        bsr     sparks
        moveq   #20,d0
        addq.w  #2,d3
        cmp.w   #5,d3
        blo.s   .second
        subq.w  #5,d3
.second:
        move.w  #360,d4
        bsr     sparks
        moveq   #7,d0
        bsr     sfx
        bra.s   .next
.sparks:
        bsr     sparks
.next:  lea     BT_SIZE(a4),a4
        dbf     d7,.one
        movem.l (sp)+,d0-d7/a0/a4
        rts

; A4's fuse has burnt down: those near it fall
goes_off:
        movem.l d0-d7/a6,-(sp)
        clr.w   BT_KIND(a4)
        move.w  BT_X(a4),d1
        move.w  #FLOOR_Y,d2
        sub.w   BT_Y(a4),d2
        move.w  d1,burst_x
        move.w  d2,burst_y
        move.w  #16,burst_t
        move.w  BT_LOOK(a4),d3
        bsr     flash
        moveq   #44,d0
        move.w  #900,d4
        bsr     sparks
        move.w  #5,stop
        moveq   #7,d0
        bsr     sfx
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.one:   tst.w   FT_WHO(a6)
        beq.s   .next
        tst.w   FT_DOWN(a6)
        bne.s   .next
        cmp.w   #40,FT_AIR(a6)
        bgt.s   .next
        move.w  FT_POS(a6),d0
        sub.w   BT_X(a4),d0
        move.l  #$38000,d1
        tst.w   d0
        bpl.s   .away
        neg.w   d0
        neg.l   d1
.away:  cmp.w   #80,d0
        bgt.s   .next
        moveq   #M_FALL,d0                      ; on its back, or over itself from behind
        tst.l   d1
        smi     d2
        ext.w   d2
        tst.w   FT_FACE(a6)
        smi     d3
        ext.w   d3
        cmp.w   d2,d3
        bne.s   .falls
        moveq   #M_FOLD,d0
.falls: bsr     bonus_fall
.next:  lea     FT_SIZE(a6),a6
        dbf     d7,.one
        movem.l (sp)+,d0-d7/a6
        rts

; ── The sparks ──────────────────────────────────────────────────────────────

; D0 = how many, D1, D2 = from where on the screen, D3 = their colour, D4 = how fast at most (8.8)
sparks: movem.l d0-d7/a0-a1,-(sp)
        move.w  d0,d7
        subq.w  #1,d7
        lea     sine,a1
.one:   move.w  spark_next,d5                   ; (in turn: the oldest goes)
        move.w  d5,d6
        addq.w  #1,d6
        cmp.w   #N_SPARKS,d6
        blo.s   .turn
        moveq   #0,d6
.turn:  move.w  d6,spark_next
        mulu.w  #SK_SIZE,d5
        lea     spark_list,a0
        add.l   d5,a0
        moveq   #20,d0
        bsr     chance
        add.w   #SPARK_LIFE-20,d0
        move.w  d0,SK_LIFE(a0)
        move.w  d3,SK_LOOK(a0)
        clr.w   SK_FLASH(a0)
        move.w  d1,SK_X(a0)
        clr.w   SK_X+2(a0)
        move.w  d2,SK_Y(a0)
        clr.w   SK_Y+2(a0)
        move.w  #256,d0                         ; any way, a third to all of the speed
        bsr     chance
        move.w  d0,d5
        move.w  d4,d0
        bsr     chance
        add.w   d0,d0
        add.w   d4,d0
        ext.l   d0
        divu.w  #3,d0
        move.w  d0,d6
        move.w  (a1,d5.w*2),d0                  ; ±256 · 8.8: 16.16
        muls.w  d6,d0
        move.l  d0,SK_VY(a0)
        add.w   #64,d5
        and.w   #255,d5
        move.w  (a1,d5.w*2),d0
        muls.w  d6,d0
        move.l  d0,SK_VX(a0)
        dbf     d7,.one
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The flash of a firework, there too
flash:  movem.l d5/a0,-(sp)
        move.w  spark_next,d5
        mulu.w  #SK_SIZE,d5
        lea     spark_list,a0
        add.l   d5,a0
        move.w  #14,SK_LIFE(a0)
        move.w  d3,SK_LOOK(a0)
        move.w  #1,SK_FLASH(a0)
        move.w  d1,SK_X(a0)
        clr.w   SK_X+2(a0)
        move.w  d2,SK_Y(a0)
        clr.w   SK_Y+2(a0)
        clr.l   SK_VX(a0)
        clr.l   SK_VY(a0)
        move.w  spark_next,d5
        addq.w  #1,d5
        cmp.w   #N_SPARKS,d5
        blo.s   .turn
        moveq   #0,d5
.turn:  move.w  d5,spark_next
        movem.l (sp)+,d5/a0
        rts

sparks_on:
        movem.l d0-d1/a0,-(sp)
        lea     spark_list,a0
        moveq   #N_SPARKS-1,d1
.one:   tst.w   SK_LIFE(a0)
        beq.s   .next
        subq.w  #1,SK_LIFE(a0)
        move.l  SK_VX(a0),d0
        add.l   d0,SK_X(a0)
        asr.l   #5,d0                           ; the air slows them, and they fall
        sub.l   d0,SK_VX(a0)
        move.l  SK_VY(a0),d0
        add.l   d0,SK_Y(a0)
        asr.l   #5,d0
        sub.l   d0,SK_VY(a0)
        add.l   #$0A00,SK_VY(a0)
.next:  lea     SK_SIZE(a0),a0
        dbf     d1,.one
        movem.l (sp)+,d0-d1/a0
        rts

; ── The picture ─────────────────────────────────────────────────────────────

; On the page, under the fighters: what the deck shows of them
bonus_under:
        movem.l d0-d7/a0/a4,-(sp)
        lea     things,a4
        moveq   #N_THINGS-1,d7
.one:   cmp.w   #1,BT_KIND(a4)
        bne.s   .next
        lea     mirror+640,a0                   ; the picture upside down
        move.w  BT_LOOK(a4),d0
        tst.w   bonus_kind
        beq.s   .moon
        moveq   #3,d0
.moon:  mulu.w  #40*40*2,d0
        add.l   d0,a0
        move.w  BT_X(a4),d0
        sub.w   #20,d0
        move.w  #FLOOR_Y-20,d1
        add.w   BT_Y(a4),d1
        moveq   #40,d2
        moveq   #40,d3
        moveq   #80,d4
        moveq   #BLT_MASK|BLT_BLEND|BLT_FLIPY,d5
        moveq   #60,d6
        bsr     blit
        lea     mirror,a0                       ; its shadow, fainter the higher it is
        move.w  #FLOOR_Y-4,d1
        moveq   #8,d3
        moveq   #BLT_MASK|BLT_BLEND,d5
        move.w  #140,d6
        sub.w   BT_Y(a4),d6
        ble.s   .next
        bsr     blit
.next:  lea     BT_SIZE(a4),a4
        dbf     d7,.one
        movem.l (sp)+,d0-d7/a0/a4
        rts

; The sprites and the words
draw_bonus:
        bsr     bonus_words                     ; (first: should the sprites not be enough, sparks are missing)
        lea     things,a4
        moveq   #N_THINGS-1,d7
.one:   move.w  BT_KIND(a4),d0
        beq     .next
        move.w  BT_X(a4),d1
        move.w  #FLOOR_Y,d2
        sub.w   BT_Y(a4),d2
        moveq   #40,d3
        move.l  #$10000,d4
        moveq   #0,d5
        moveq   #0,d6
        cmp.w   #1,d0
        beq.s   .here
        move.w  BT_T(a4),d5                     ; on its way out: smaller, and gone
        move.w  d5,d0
        mulu.w  #$0390,d0
        sub.l   d0,d4
        mulu.w  #700,d5
        move.w  d5,d6
        tst.w   BT_VX(a4)
        bpl.s   .turns
        neg.w   d6
.turns: moveq   #0,d5
        tst.w   bonus_kind
        bne.s   .here
        move.w  BT_T(a4),d5
        lsl.w   #2,d5
.here:  lea     bonus_pics,a0
        tst.w   bonus_kind
        bne.s   .firework
        cmp.w   #1,BT_KIND(a4)
        bne.s   .look
        move.w  BT_X(a4),d6                     ; it turns as it comes: rolled along the deck, slower in the air
        muls.w  #900,d6
        cmp.w   #MOON_LOW,BT_Y(a4)
        beq.s   .look
        asr.w   #1,d6
        move.w  BT_X(a4),d0                     ; and sways a little
        add.w   d0,d0
        and.w   #255,d0
        lea     sine,a1
        move.w  (a1,d0.w*2),d0
        asr.w   #6,d0
        add.w   d0,d2
.look:  move.w  BT_LOOK(a4),d0
        mulu.w  #40*40,d0
        add.l   d0,a0
        bsr     sprite_at
        bra     .next
.firework:
        lea     3*40*40(a0),a0
        cmp.w   #1,BT_KIND(a4)
        bne.s   .tail
        move.w  BT_T(a4),d0                     ; how much of its fuse is left: four pictures
        ext.l   d0
        lsl.l   #2,d0
        divu.w  BT_FULL(a4),d0
        moveq   #3,d3
        sub.w   d0,d3
        bpl.s   .fuse
        moveq   #0,d3
.fuse:  move.w  d3,d0
        lea     fuse_tops(pc),a1
        move.b  (a1,d3.w),d3
        ext.w   d3
        mulu.w  #40*40,d0
        add.l   d0,a0
        cmp.w   #50,BT_T(a4)                    ; nearly: it shakes
        bhi.s   .calm
        btst    #1,clock+1
        beq.s   .calm
        addq.w  #1,d1
.calm:  movem.l d1-d2,-(sp)
        move.w  d3,-(sp)
        moveq   #40,d3
        bsr     sprite_at
        move.w  (sp)+,d3
        movem.l (sp)+,d1-d2
        add.w   d3,d2                           ; the flame at its end
        bra.s   .flame
.tail:  bsr     sprite_at                       ; (in the air: a tail of fire)
        move.w  BT_VX(a4),d0
        add.w   d0,d0
        add.w   d0,d0
        sub.w   d0,d1
        add.w   #14,d2
.flame: lea     bonus_pics+(7*40*40)+256,a0
        moveq   #16,d3
        move.w  clock,d0
        add.w   d7,d0
        and.w   #3,d0
        lea     flames(pc),a1
        move.l  (a1,d0.w*4),d4
        moveq   #0,d5
        moveq   #0,d6
        bsr     sprite_at
.next:  lea     BT_SIZE(a4),a4
        dbf     d7,.one

        lea     spark_list,a4
        moveq   #N_SPARKS-1,d7
.spark: move.w  SK_LIFE(a4),d0
        beq.s   .nospark
        lea     bonus_pics+(7*40*40),a0
        move.w  SK_LOOK(a4),d1
        lsl.w   #8,d1
        add.w   d1,a0
        move.w  SK_X(a4),d1
        move.w  SK_Y(a4),d2
        moveq   #16,d3
        moveq   #0,d6
        moveq   #0,d5
        tst.w   SK_FLASH(a4)
        beq.s   .small
        move.w  d0,d4                           ; the flash: eight times as large, and less and less
        mulu.w  #$9000,d4
        moveq   #14,d5
        sub.w   d0,d5
        lsl.w   #4,d5
        bsr.s   sprite_at
        bra.s   .nospark
.small: move.w  d0,d4                           ; smaller and fainter
        mulu.w  #$480,d4
        add.l   #$5000,d4
        cmp.w   #24,d0
        bhs.s   .bright
        moveq   #24,d5
        sub.w   d0,d5
        lsl.w   #3,d5
.bright:
        bsr.s   sprite_at
        btst    #0,d7                           ; every other one over the sea is seen in it, too
        beq.s   .nospark
        sub.w   #HORIZON-6,d2
        bge.s   .nospark
        asr.w   #1,d2
        neg.w   d2
        add.w   #HORIZON+3,d2
        lsr.w   #1,d5
        add.w   #150-12,d5
        bsr.s   sprite_at
.nospark:
        lea     SK_SIZE(a4),a4
        dbf     d7,.spark
        rts

; A0 = a picture, D1, D2 = where its middle is, D3 = its size, D4 = its scale, D5 = how see-through (0–255), D6 = turned so
sprite_at:
        movem.l d0-d2/a1,-(sp)
        move.w  d3,d0
        lsr.w   #1,d0
        sub.w   d0,d1
        sub.w   d0,d2
        cmp.l   #VID+VID_SPRITE+(VID_SPRITES*VID_SPRITE_SIZE),next_sprite
        bhs.s   .full
        bsr     sprite
        move.l  next_sprite,a1
        move.w  d5,SPR_ALPHA-VID_SPRITE_SIZE(a1)
        move.w  d6,SPR_ANGLE-VID_SPRITE_SIZE(a1)
.full:  movem.l (sp)+,d0-d2/a1
        rts

fuse_tops:      dc.b    -19,-16,-14,-11         ; the end of each fuse, from the picture's middle
flames:         dc.l    $C000,$12000,$E000,$15000

; Who has how many, how many are left; what to do, how it went
bonus_words:
        lea     fighters,a6
        moveq   #0,d7
.panel: tst.w   FT_WHO(a6)
        beq.s   .nobody
        move.w  d7,d6
        mulu.w  #245,d6
        add.w   #18,d6
        move.w  d7,d0
        bsr     name_of
        move.w  d6,d1
        moveq   #4,d2
        lea     name_sets(pc),a1
        move.w  (a1,d7.w*2),d3
        bsr     text
        moveq   #0,d0
        move.w  FT_POINTS(a6),d0
        bsr     number
        move.w  d6,d1
        moveq   #24,d2
        moveq   #1,d3
        bsr     text
        bsr     panel_score
.nobody:
        lea     FT_SIZE(a6),a6
        addq.w  #1,d7
        cmp.w   #N_FIGHT,d7
        bne.s   .panel
        lea     txt_bonus(pc),a0
        moveq   #14,d1
        move.w  #341,d2
        moveq   #0,d3
        bsr     text
        moveq   #0,d0
        move.w  bonus_left,d0
        bsr     number
        moveq   #1,d3
        bsr     text_c
        bsr     foot_score
        move.w  bonus_step,d0
        beq     .intro
        cmp.w   #1,d0
        beq     .done
        ; how it went: 17 OF 24
        lea     line_buf,a1
        moveq   #0,d0
        move.w  bonus_got,d0
        bsr     number
        bsr     copy
        lea     txt_of(pc),a0
        bsr     copy
        moveq   #0,d0
        move.w  bonus_all,d0
        bsr     number
        bsr     copy
        lea     line_buf,a0
        move.w  #84,d2
        moveq   #1,d3
        bsr     text_c
        move.w  bonus_got,d0
        cmp.w   bonus_all,d0
        bne.s   .some
        lea     txt_all(pc),a0
        bra.s   .second
.some:  tst.w   fighters+FT_WHO                 ; two: who had the most
        beq.s   .next
        tst.w   fighters+(2*FT_SIZE)+FT_WHO
        beq.s   .next
        lea     txt_draw(pc),a0
        move.w  winner,d0
        bmi.s   .second
        lea     line_buf,a1
        bsr     name_of
        bsr     copy
        lea     txt_wins(pc),a0
        bsr     copy
        lea     line_buf,a0
        bra.s   .second
.next:  lea     txt_next(pc),a0
.second:
        move.w  #110,d2
        moveq   #0,d3
        bra     text_c
.intro: lea     txt_bonus(pc),a0
        move.w  #72,d2
        moveq   #2,d3
        bsr     text_c
        lea     txt_moons(pc),a0
        lea     txt_moons2(pc),a2
        tst.w   bonus_kind
        beq.s   .what
        lea     txt_fires(pc),a0
        lea     txt_fires2(pc),a2
.what:  move.w  #100,d2
        moveq   #1,d3
        bsr     text_c
        move.l  a2,a0
        move.w  #126,d2
        moveq   #0,d3
        bra     text_c
.done:  rts

txt_bonus:      dc.b    "BONUS ROUND",0
txt_of:         dc.b    " OF ",0
txt_all:        dc.b    "EVERY ONE! 1000 MORE",0
txt_moons:      dc.b    "KNOCK THE MOONS OUT OF THE AIR",0
txt_moons2:     dc.b    "HIGH: PUNCH   MIDDLE: KICK   LOW: SWEEP",0
txt_fires:      dc.b    "SWEEP THE FIREWORKS OUT TO SEA",0
txt_fires2:     dc.b    "BEFORE THEIR FUSES BURN DOWN",0
        even

        data
        even
bonus_pics:     incbin  "bonus.bin"
        even
mirror:         incbin  "mirror.bin"

        bss
        even
bonus_kind:     ds.w    1                       ; 0 the moons, 1 the fireworks
bonus_step:     ds.w    1                       ; 0 what is to be done, 1 it goes on, 2 how it went
bonus_all:      ds.w    1                       ; how many in all
bonus_left:     ds.w    1                       ; still to come
bonus_got:      ds.w    1                       ; struck, by all
bonus_wait:     ds.w    1                       ; frames till the next
spark_next:     ds.w    1
things:         ds.b    N_THINGS*BT_SIZE
spark_list:     ds.b    N_SPARKS*SK_SIZE
        text
