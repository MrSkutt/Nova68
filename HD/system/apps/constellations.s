; Constellations: a memory game over the night sky; a game, an app (see the manual's Apps).
;
; Cards lie face down over a starry sky. Turn two over (a click, or the arrows and Space): the
; same picture and they go, showing the sky behind them; else they turn back (at once with the
; next click). When all are found, the constellation the cards hid lights up, its name shown.
; 1, 2 and 3 choose 6, 12 or 20 pairs, N another sky. The fewest turns for each size are kept with
; the window; the time runs from the first card turned, while its window is in front.
;
; The sky is drawn once a game, into the memory after the BSS (APP_MEMORY); a card's cell is drawn
; by putting the sky there and the card over it. Only what changed is drawn (the window keeps the
; rest), all of it when something new is shown.
;
; Build:  rmac -p -m68040 -i../../../sdk -o constellations.app constellations.s

        include "nova68.i"

FIELD_X         equ     16                      ; the sky, under the cards
FIELD_Y         equ     26
FIELD_W         equ     352
FIELD_H         equ     230
W               equ     (FIELD_X+FIELD_W+16)
H               equ     (FIELD_Y+FIELD_H+8)
SKY             equ     (FIELD_W*FIELD_H)       ; its pixels, after the BSS
MAX_CARDS       equ     40
ICON            equ     32                      ; a card's picture, 32 × 32 …
SYMBOLS         equ     20                      ; … of so many
CONSTELLATIONS  equ     6
FLIP            equ     8                       ; frames a card takes to turn …
VANISH          equ     10                      ; … and to go
SHOW_TIME       equ     60                      ; frames two that differ stay turned
MATCH_TIME      equ     16                      ; frames two the same stay before they go
DIM_STARS       equ     120
BANNER_H        equ     34

S_PLAY          equ     0
S_WON           equ     1

; The colour cube's numbers (76 + r·30 + g·5 + b, worked out: rmac reads + and * left to right)
C_WHITE         equ     255                     ; (white in every look)
C_SPACE         equ     76
C_SKY           equ     77
C_FRAME         equ     119
C_DIMTEXT       equ     155
C_BACK          equ     83                      ; a card's back …
C_BACKEDGE      equ     125
C_EMBLEM        equ     190
C_FACE          equ     113                     ; … and its face
C_FACEEDGE      equ     184
C_CURSOR        equ     246
C_LINE          equ     114                     ; the constellation's lines: while hidden …
C_LINE_LIT      equ     190                     ; … and lit
C_STARARM       equ     190
C_BAND          equ     83

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    SKY                             ; memory after its BSS: the sky
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    keep
        dc.l    APPF_FILLS|APPK_GAMES

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   tst.l   d1
        bne.s   .kept
        lea     keep,a0                         ; (no file; no best yet; the middle size)
        moveq   #(K_SIZE/2),d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        move.w  #1,keep+K_SIZE
.kept:  move.l  SYS+SYS_FRAME_COUNT,seed
        clr.l   HOST+HOST_ARG0                  ; (the time only)
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        eor.l   d0,seed
        or.l    #1,seed
        move.w  #-1,con
        bsr     new_game
        bra     none

; ── The game ────────────────────────────────────────────────────────────────

; A new game of the size kept: the cards shuffled, face down, over another constellation
new_game:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  keep+K_SIZE,d0                  ; the size's grid
        cmp.w   #2,d0
        bls.s   .size
        moveq   #1,d0
        move.w  d0,keep+K_SIZE
.size:  mulu.w  #12,d0
        lea     sizes,a0
        add.w   d0,a0
        move.w  (a0)+,cols
        move.w  (a0)+,rows
        move.w  (a0)+,cw
        move.w  (a0)+,ch
        move.w  (a0)+,gx
        move.w  (a0)+,gy
        move.w  cols,d0
        mulu.w  rows,d0
        move.w  d0,ncards
        lsr.w   #1,d0
        move.w  d0,pairs
        lea     order,a0                        ; the pictures: SYMBOLS shuffled …
        moveq   #SYMBOLS-1,d0
.ord:   move.b  d0,(a0,d0.w)
        dbf     d0,.ord
        moveq   #SYMBOLS,d0
        bsr     shuffle
        lea     order,a0                        ; … the first ones twice each …
        lea     sym,a1
        move.w  pairs,d1
        subq.w  #1,d1
.two:   move.b  (a0),(a1)+
        move.b  (a0)+,(a1)+
        dbf     d1,.two
        lea     sym,a0                          ; … shuffled into the cards
        move.w  ncards,d0
        bsr     shuffle
        lea     cstate,a0                       ; all face down, still
        move.w  #(MAX_CARDS*4)-1,d0             ; (cstate, anim, akind, dirty)
.clr:   clr.b   (a0)+
        dbf     d0,.clr
.con:   bsr     random                          ; another constellation than the last
        and.l   #$FFFF,d0
        divu.w  #CONSTELLATIONS,d0
        swap    d0
        cmp.w   con,d0
        beq.s   .con
        move.w  d0,con
        clr.w   found
        clr.w   turns
        clr.l   frames
        move.w  #-1,pick1
        move.w  #-1,pick2
        clr.w   wait_t
        clr.w   won_t
        clr.w   cursor
        clr.w   new_best
        move.w  #S_PLAY,state
        clr.w   lit
        bsr     make_sky
        move.w  #1,full
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The D0 bytes at A0 shuffled (Fisher and Yates)
shuffle:
        movem.l d0-d3,-(sp)
        move.w  d0,d2
.next:  subq.w  #1,d2
        ble.s   .done
        bsr     random
        and.l   #$FFFF,d0
        move.w  d2,d1
        addq.w  #1,d1
        divu.w  d1,d0
        swap    d0                              ; (0 to D2)
        move.b  (a0,d2.w),d3
        move.b  (a0,d0.w),(a0,d2.w)
        move.b  d3,(a0,d0.w)
        bra.s   .next
.done:  movem.l (sp)+,d0-d3
        rts

; → D0: a random number (xorshift)
random: move.l  seed,d0
        move.l  d1,-(sp)
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #8,d1
        lsr.l   #1,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,seed
        move.l  (sp)+,d1
        rts

; Card D0 turned over, if it may be: two already turned (and found the same, or not) settled at
; once; the second one a turn, and whether they are the same
pick:   movem.l d0-d2/a0,-(sp)
        cmp.w   #S_PLAY,state
        bne     .done
        tst.w   pick2                           ; two turned: settled now
        bmi.s   .free
        bsr     settle
.free:  lea     cstate,a0
        tst.b   (a0,d0.w)                       ; (face down, and still)
        bne     .done
        tst.b   akind-cstate(a0,d0.w)
        bne     .done
        move.b  #1,(a0,d0.w)
        move.b  #FLIP,anim-cstate(a0,d0.w)
        move.b  #1,akind-cstate(a0,d0.w)
        bsr     mark
        bsr     sound_flip
        tst.w   pick1
        bpl.s   .second
        move.w  d0,pick1
        bra.s   .done
.second:
        move.w  d0,pick2
        addq.w  #1,turns
        lea     sym,a0
        move.w  pick1,d1
        move.b  (a0,d0.w),d2
        cmp.b   (a0,d1.w),d2
        bne.s   .differ
        move.w  #FLIP+MATCH_TIME,wait_t
        move.w  #1,same
        bra.s   .done
.differ:
        move.w  #FLIP+SHOW_TIME,wait_t
        clr.w   same
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The two turned settled: the same, they go (all gone: the game won, when they have); else they
; turn back
settle: movem.l d0-d1/a0,-(sp)
        clr.w   wait_t
        lea     cstate,a0
        move.w  pick1,d0
        move.w  pick2,d1
        move.w  #-1,pick1
        move.w  #-1,pick2
        tst.w   same
        beq.s   .back
        move.b  #VANISH,anim-cstate(a0,d0.w)
        move.b  #3,akind-cstate(a0,d0.w)
        move.b  #VANISH,anim-cstate(a0,d1.w)
        move.b  #3,akind-cstate(a0,d1.w)
        addq.w  #1,found
        bsr     sound_match
        move.w  found,d0
        cmp.w   pairs,d0
        blo.s   .done
        move.w  #VANISH+20,won_t                 ; (the last two gone first)
        bra.s   .done
.back:  clr.b   (a0,d0.w)
        move.b  #FLIP,anim-cstate(a0,d0.w)
        move.b  #2,akind-cstate(a0,d0.w)
        clr.b   (a0,d1.w)
        move.b  #FLIP,anim-cstate(a0,d1.w)
        move.b  #2,akind-cstate(a0,d1.w)
        bsr     sound_back
.done:  movem.l (sp)+,d0-d1/a0
        rts

; All found: the constellation lit, its name; the fewest turns kept
won:    movem.l d0/a0,-(sp)
        move.w  #S_WON,state
        move.w  #1,lit
        bsr     make_sky
        lea     keep+K_BEST,a0
        move.w  keep+K_SIZE,d0
        add.w   d0,d0
        add.w   d0,a0
        move.w  (a0),d0
        beq.s   .best
        cmp.w   turns,d0
        bls.s   .sound
.best:  move.w  turns,(a0)
        move.w  #1,new_best
.sound: bsr     sound_won
        move.w  #1,full
        movem.l (sp)+,d0/a0
        rts

; Card D0 to be drawn again
mark:   move.l  a0,-(sp)
        lea     dirty,a0
        st      (a0,d0.w)
        st      changed
        move.l  (sp)+,a0
        rts

; ── The sky ─────────────────────────────────────────────────────────────────

; The sky drawn into its memory: dark, faint stars at random, the constellation's lines (dim, or
; lit when all is found) and its stars
make_sky:
        movem.l d0-d7/a0-a1,-(sp)
        lea     sky,a0
        move.l  #C_SKY*$01010101,d0
        move.w  #(SKY/4)-1,d1
.fill:  move.l  d0,(a0)+
        dbf     d1,.fill
        move.w  #DIM_STARS-1,d7                 ; faint stars (the same in a game: seeded by its
        move.l  seed,-(sp)                      ; constellation, so that lit it is the same sky)
        moveq   #0,d0
        move.w  con,d0
        mulu.w  #40503,d0
        addq.l  #1,d0
        move.l  d0,seed
.dim:   bsr     random
        and.l   #$FFFF,d0
        divu.w  #FIELD_W,d0
        swap    d0
        move.w  d0,d1
        bsr     random
        and.l   #$FFFF,d0
        divu.w  #FIELD_H-BANNER_H,d0
        swap    d0
        move.w  d0,d2
        bsr     random
        and.w   #3,d0
        lea     dim_colours,a0
        move.b  (a0,d0.w),pen+1
        bsr     plot
        dbf     d7,.dim
        move.l  (sp)+,seed
        bsr     con_data                        ; → A0 its stars, A1 its lines
        move.w  #C_LINE,pen
        tst.w   lit
        beq.s   .lines
        move.w  #C_LINE_LIT,pen
.lines: moveq   #0,d7
        move.b  (a1)+,d7                        ; how many lines
        bra.s   .nextline
.line:  moveq   #0,d0
        move.b  (a1)+,d0
        bsr     star_xy                         ; → D1, D2
        move.w  d1,d3
        move.w  d2,d4
        move.b  (a1)+,d0
        bsr     star_xy
        bsr     line
.nextline:
        dbf     d7,.line
        moveq   #0,d7                           ; its stars
        move.b  (a0),d7
        moveq   #0,d0
        bra.s   .nextstar
.star:  bsr     star_xy
        move.w  d0,d3
        mulu.w  #3,d3
        moveq   #0,d4
        move.b  3(a0,d3.w),d4                   ; (its size)
        bsr     big_star
        addq.w  #1,d0
.nextstar:
        dbf     d7,.star
        movem.l (sp)+,d0-d7/a0-a1
        rts

; → A0: the constellation's stars (how many, then x, y in hundredths, size each), A1: its lines
; (how many, then two stars each)
con_data:
        movem.l d0-d1,-(sp)
        move.w  con,d0
        lea     cons,a0
        bra.s   .count
.skip:  moveq   #0,d1                           ; (past its stars and lines)
        move.b  (a0),d1
        mulu.w  #3,d1
        lea     1(a0,d1.w),a0
        moveq   #0,d1
        move.b  (a0),d1
        add.w   d1,d1
        lea     1(a0,d1.w),a0
.count: dbf     d0,.skip
        moveq   #0,d0
        move.b  (a0),d0
        mulu.w  #3,d0
        lea     1(a0,d0.w),a1
        movem.l (sp)+,d0-d1
        rts

; → D1, D2: where star D0 (of A0's) is in the sky
star_xy:
        move.l  d3,-(sp)
        move.w  d0,d3
        mulu.w  #3,d3
        moveq   #0,d1
        move.b  1(a0,d3.w),d1
        mulu.w  #FIELD_W-40,d1
        divu.w  #100,d1
        add.w   #20,d1
        moveq   #0,d2
        move.b  2(a0,d3.w),d2
        mulu.w  #FIELD_H-BANNER_H-26,d2
        divu.w  #100,d2
        add.w   #12,d2
        move.l  (sp)+,d3
        rts

; A star of the constellation at D1, D2, D4 large (1 or 2): a cross of light, white in the middle
big_star:
        movem.l d1-d2,-(sp)
        move.w  #C_STARARM,pen
        subq.w  #1,d1
        bsr     plot
        addq.w  #2,d1
        bsr     plot
        subq.w  #1,d1
        subq.w  #1,d2
        bsr     plot
        addq.w  #2,d2
        bsr     plot
        subq.w  #1,d2
        cmp.w   #2,d4
        blo.s   .heart
        move.w  #C_DIMTEXT,pen                  ; (large: longer arms)
        subq.w  #2,d1
        bsr     plot
        addq.w  #4,d1
        bsr     plot
        subq.w  #2,d1
        subq.w  #2,d2
        bsr     plot
        addq.w  #4,d2
        bsr     plot
        subq.w  #2,d2
.heart: move.w  #C_WHITE,pen
        bsr     plot
        movem.l (sp)+,d1-d2
        rts

; A line in the sky from D1, D2 to D3, D4, in the colour pen (Bresenham's)
line:   movem.l d0-d7/a0-a1,-(sp)
        moveq   #1,d0
        move.w  d3,d6
        sub.w   d1,d6                           ; across …
        bpl.s   .right
        neg.w   d6
        moveq   #-1,d0
.right: move.w  d0,a0                           ; (its way)
        moveq   #1,d0
        move.w  d4,d7
        sub.w   d2,d7                           ; … and down (as less than 0)
        bpl.s   .down
        neg.w   d7
        moveq   #-1,d0
.down:  move.w  d0,a1
        neg.w   d7
        move.w  d6,d0                           ; the error
        add.w   d7,d0
.dot:   bsr     plot
        cmp.w   d1,d3
        bne.s   .on
        cmp.w   d2,d4
        beq.s   .done
.on:    move.w  d0,d5
        add.w   d5,d5
        cmp.w   d7,d5
        blt.s   .across
        add.w   d7,d0
        add.w   a0,d1
.across:
        cmp.w   d6,d5
        bgt.s   .dot
        add.w   d6,d0
        add.w   a1,d2
        bra.s   .dot
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The pixel D1, D2 of the sky in the colour pen (none outside it)
plot:   movem.l d0-d2/a0,-(sp)
        cmp.w   #FIELD_W,d1
        bhs.s   .out
        cmp.w   #FIELD_H,d2
        bhs.s   .out
        moveq   #0,d0
        move.w  d2,d0
        mulu.w  #FIELD_W,d0
        moveq   #0,d2
        move.w  d1,d2
        add.l   d2,d0
        lea     sky,a0
        move.b  pen+1,(a0,d0.l)
.out:   movem.l (sp)+,d0-d2/a0
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; D1 = 1 with its window in front: the time runs (from the first card turned), the cards turn and
; go, the two turned are settled when their time is up
tick:   cmp.w   #S_PLAY,state
        bne     .shown
        tst.l   d1
        beq.s   .anim
        tst.w   turns                           ; (the time from the first card turned)
        bne.s   .time
        tst.w   pick1
        bmi.s   .anim
.time:  addq.l  #1,frames
.anim:  lea     cstate,a0                       ; the cards turning or going
        move.w  ncards,d0
        subq.w  #1,d0
.card:  tst.b   anim-cstate(a0,d0.w)
        beq.s   .still
        subq.b  #1,anim-cstate(a0,d0.w)
        bsr     mark
        tst.b   anim-cstate(a0,d0.w)
        bne.s   .still
        cmp.b   #3,akind-cstate(a0,d0.w)        ; (gone: so it stays)
        bne.s   .turned
        move.b  #2,(a0,d0.w)
.turned:
        clr.b   akind-cstate(a0,d0.w)
.still: dbf     d0,.card
        tst.w   wait_t
        beq.s   .won
        subq.w  #1,wait_t
        bne.s   .won
        bsr     settle
.won:   tst.w   won_t
        beq.s   .shown
        subq.w  #1,won_t
        bne.s   .shown
        bsr     won
.shown: tst.w   full                            ; drawn again if anything changed
        bne     redraw
        move.w  state,d0
        cmp.w   drawn_state,d0
        bne     redraw
        tst.b   changed
        bne     redraw
        bsr     bar_sum
        cmp.l   drawn_sum,d0
        bne     redraw
        bra     none

; A click: the card there turned (after the end: another game)
press:  cmp.w   #S_WON,state
        bne.s   .play
        bsr     new_game
        bra     redraw
.play:  move.l  d1,d3                           ; its cell
        sub.l   #FIELD_X,d3
        sub.w   gx,d3
        bmi     none
        move.l  d2,d4
        sub.l   #FIELD_Y,d4
        sub.w   gy,d4
        bmi     none
        ext.l   d3
        divu.w  cw,d3
        cmp.w   cols,d3
        bhs     none
        ext.l   d4
        divu.w  ch,d4
        cmp.w   rows,d4
        bhs     none
        move.w  d4,d0
        mulu.w  cols,d0
        add.w   d3,d0
        tst.w   show_cur                        ; (the pointer: no keyboard's frame)
        beq.s   .pick
        clr.w   show_cur
        move.l  d0,-(sp)
        move.w  cursor,d0
        bsr     mark
        move.l  (sp)+,d0
.pick:  move.w  d0,cursor
        bsr     pick
        bra     redraw

; Keys: the arrows move the frame, Space or Return turns the card in it; N another game, 1, 2, 3
; its size
key:    tst.l   d1
        beq.s   .key
        or.b    #$20,d1                         ; (letters as small ones)
        cmp.b   #'n',d1
        beq.s   .again
        cmp.b   #' ',d1
        beq.s   .turn
        cmp.b   #'1',d1
        blo     none
        cmp.b   #'3',d1
        bhi     none
        sub.b   #'1',d1
        ext.w   d1
        move.w  d1,keep+K_SIZE
.again: bsr     new_game
        bra     redraw
.key:   cmp.w   #KEY_RETURN,d2
        bne.s   .arrow
        cmp.w   #S_WON,state
        beq.s   .again
.turn:  cmp.w   #S_PLAY,state
        bne     none
        move.w  cursor,d0
        tst.w   show_cur
        bne.s   .shown
        move.w  #1,show_cur                     ; (first: the frame shown, where it is)
        bsr     mark
        bra     redraw
.shown: bsr     pick
        bra     redraw
.arrow: cmp.w   #S_PLAY,state
        bne     none
        move.w  cursor,d0                       ; the frame moved, within the grid
        moveq   #0,d3
        move.w  d0,d3
        divu.w  cols,d3                         ; D3 its row, D4 its column
        move.l  d3,d4
        swap    d4
        cmp.w   #KEY_LEFT,d2
        bne.s   .notleft
        subq.w  #1,d4
.notleft:
        cmp.w   #KEY_RIGHT,d2
        bne.s   .notright
        addq.w  #1,d4
.notright:
        cmp.w   #KEY_UP,d2
        bne.s   .notup
        subq.w  #1,d3
.notup: cmp.w   #KEY_DOWN,d2
        bne.s   .notdown
        addq.w  #1,d3
.notdown:
        cmp.w   cols,d4                         ; (−1 is past it too)
        bhs     none
        cmp.w   rows,d3
        bhs     none
        bsr     mark                            ; (where it was)
        mulu.w  cols,d3
        add.w   d4,d3
        move.w  d3,cursor
        move.w  #1,show_cur
        move.w  d3,d0
        bsr     mark
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

; All of it drawn again when something new is shown (a game, the end); else the cards marked, and
; the bar if what it shows changed
draw:   moveq   #0,d1                           ; the window's pixels, to put the sky on
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,stride
        tst.w   full
        bne.s   .all
        move.w  state,d0
        cmp.w   drawn_state,d0
        bne.s   .all
        lea     dirty,a2                        ; the cards marked
        moveq   #0,d0
.cell:  tst.b   (a2,d0.w)
        beq.s   .next
        bsr     draw_card
.next:  addq.w  #1,d0
        cmp.w   ncards,d0
        blo.s   .cell
        bsr     bar_sum
        cmp.l   drawn_sum,d0
        beq.s   .drawn
        bsr     draw_bar
        bra.s   .drawn
.all:   lea     frame_rects,a1                  ; the window round the sky, its frame
.rect:  moveq   #0,d1
        move.w  (a1)+,d1
        bmi.s   .framed
        moveq   #0,d2
        move.w  (a1)+,d2
        moveq   #0,d3
        move.w  (a1)+,d3
        moveq   #0,d4
        move.w  (a1)+,d4
        moveq   #0,d5
        move.w  (a1)+,d5
        rom     ROM_GFXFILL
        bra.s   .rect
.framed:
        moveq   #0,d1                           ; the sky
        moveq   #0,d2
        move.w  #FIELD_W,d3
        move.w  #FIELD_H,d4
        bsr     put_sky
        bsr     draw_bar
        moveq   #0,d0
.card:  bsr     draw_card
        addq.w  #1,d0
        cmp.w   ncards,d0
        blo.s   .card
        bsr     draw_banner
        clr.w   full
        move.w  state,drawn_state
.drawn: bsr     bar_sum                         ; what was drawn: the bar's sum; no card marked
        move.l  d0,drawn_sum
        lea     dirty,a0
        moveq   #MAX_CARDS-1,d0
.clean: clr.b   (a0)+
        dbf     d0,.clean
        clr.b   changed
        bra     none

; → D0: a sum of what the bar shows (the pairs found, the turns, the seconds, the size)
bar_sum:
        move.l  frames,d0
        divul.l #60,d0
        rol.l   #6,d0
        add.w   found,d0
        rol.l   #6,d0
        add.w   turns,d0
        rol.l   #2,d0
        add.w   keep+K_SIZE,d0
        rts

; The sky's rectangle D1, D2 (from the sky's top left), D3 × D4 (words), onto the window
put_sky:
        movem.l d0-d4/a0-a3,-(sp)
        lea     sky,a0
        moveq   #0,d0
        move.w  d2,d0
        mulu.w  #FIELD_W,d0
        add.l   d0,a0
        add.w   d1,a0
        move.l  canvas,a1
        moveq   #0,d0
        move.w  d2,d0
        add.w   #FIELD_Y,d0
        mulu.w  stride+2,d0
        add.l   d0,a1
        add.w   d1,a1
        add.w   #FIELD_X,a1
        subq.w  #1,d4
.row:   move.l  a0,a2
        move.l  a1,a3
        move.w  d3,d0
        lsr.w   #2,d0                           ; (longs, then the bytes left)
        bra.s   .l4
.long:  move.l  (a2)+,(a3)+
.l4:    dbf     d0,.long
        move.w  d3,d0
        and.w   #3,d0
        bra.s   .l1
.byte:  move.b  (a2)+,(a3)+
.l1:    dbf     d0,.byte
        add.w   #FIELD_W,a0
        add.l   stride,a1
        dbf     d4,.row
        movem.l (sp)+,d0-d4/a0-a3
        rts

; → D1, D2: card D0's cell's top left in the sky
cell_of:
        move.l  d3,-(sp)
        moveq   #0,d3
        move.w  d0,d3
        divu.w  cols,d3                         ; its row, its column
        move.w  d3,d2
        mulu.w  ch,d2
        add.w   gy,d2
        swap    d3
        move.w  d3,d1
        mulu.w  cw,d1
        add.w   gx,d1
        move.l  (sp)+,d3
        rts

; Card D0's cell: the sky, the card over it as it is (face down, face up, turning, going, gone),
; and the keyboard's frame round it
draw_card:
        movem.l d0-d7/a0,-(sp)
        move.w  d0,d7                           ; (D7: the card, past the ROM's calls)
        bsr     cell_of
        move.w  cw,d3
        move.w  ch,d4
        bsr     put_sky
        lea     cstate,a0
        moveq   #0,d5
        move.b  (a0,d7.w),d5                    ; D5 its state …
        moveq   #0,d6
        move.b  anim-cstate(a0,d7.w),d6         ; … D6 how far it has to go …
        moveq   #0,d0
        move.b  akind-cstate(a0,d7.w),d0        ; … in turning up, down, or going
        add.w   #FIELD_X+2,d1                   ; the card: its place …
        add.w   #FIELD_Y+2,d2
        move.w  cw,d3                           ; … and size
        subq.w  #4,d3
        move.w  ch,d4
        subq.w  #4,d4
        tst.w   d0
        bne.s   .moving
        cmp.b   #2,d5                           ; still: gone, face down or up
        beq     .cursor
        move.w  d5,d0
        moveq   #1,d5                           ; (whole: its picture)
        bra     .side
.moving:
        cmp.w   #3,d0
        bne.s   .turning
        mulu.w  d6,d3                           ; going: smaller, the face plain
        divu.w  #VANISH,d3
        mulu.w  d6,d4
        divu.w  #VANISH,d4
        moveq   #1,d0
        moveq   #0,d5
        bra.s   .side
.turning:
        cmp.w   #FLIP/2,d6                      ; the side it leaves, narrower …
        bls.s   .new
        subq.w  #FLIP/2,d6
        subq.w  #1,d0                           ; (up: the back, down: the face)
        bra.s   .narrow
.new:   neg.w   d6                              ; … then the side it shows, wider
        addq.w  #FLIP/2+1,d6
        neg.w   d0                              ; (up: the face, down: the back)
        addq.w  #2,d0
        cmp.w   #FLIP/2,d6
        blo.s   .narrow
        moveq   #FLIP/2,d6
.narrow:
        mulu.w  d6,d3
        divu.w  #FLIP/2,d3
        moveq   #0,d5
.side:  tst.w   d3                              ; (nothing of it left)
        beq     .cursor
        tst.w   d4
        beq     .cursor
        move.w  cw,d6                           ; in the middle of its place
        subq.w  #4,d6
        sub.w   d3,d6
        lsr.w   #1,d6
        add.w   d6,d1
        move.w  ch,d6
        subq.w  #4,d6
        sub.w   d4,d6
        lsr.w   #1,d6
        add.w   d6,d2
        and.l   #$FFFF,d1
        and.l   #$FFFF,d2
        and.l   #$FFFF,d3
        and.l   #$FFFF,d4
        tst.w   d0
        bne.s   .face
        bsr     card_back
        bra.s   .cursor
.face:  move.w  d7,d0
        bsr     card_face
.cursor:
        tst.w   show_cur
        beq.s   .done
        cmp.w   cursor,d7
        bne.s   .done
        move.w  d7,d0
        bsr     cell_of
        add.w   #FIELD_X,d1
        add.w   #FIELD_Y,d2
        and.l   #$FFFF,d1
        and.l   #$FFFF,d2
        moveq   #0,d3
        move.w  cw,d3
        moveq   #0,d4
        move.w  ch,d4
        move.l  #C_CURSOR,d5
        rom     ROM_GFXFRAME
.done:  movem.l (sp)+,d0-d7/a0
        rts

; A card's back at D1, D2, D3 × D4 (rounded): dark blue, a light edge, a star in its middle when
; whole (D5 = 1)
card_back:
        movem.l d1-d5,-(sp)
        move.l  #C_BACKEDGE,d0
        bsr     rounded
        move.l  d5,-(sp)
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #C_BACK,d0
        bsr     rounded
        move.l  (sp)+,d5
        tst.w   d5
        beq.s   .done
        add.w   d3,d1                           ; (its middle)
        lsr.w   #1,d3
        sub.w   d3,d1
        add.w   d4,d2
        lsr.w   #1,d4
        sub.w   d4,d2
        subq.l  #3,d1
        moveq   #7,d3
        moveq   #1,d4
        move.l  #C_EMBLEM,d5
        rom     ROM_GFXFILL
        addq.l  #3,d1
        subq.l  #3,d2
        moveq   #1,d3
        moveq   #7,d4
        rom     ROM_GFXFILL
        addq.l  #3,d2
        moveq   #1,d4
        move.l  #C_WHITE,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d1-d5
        rts

; Card D0's face at D1, D2, D3 × D4 (rounded): its picture in its middle when whole (D5 = 1)
card_face:
        movem.l d0-d5/a0,-(sp)
        move.l  d0,-(sp)
        move.l  #C_FACEEDGE,d0
        bsr     rounded
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #C_FACE,d0
        bsr     rounded
        move.l  (sp)+,d0
        tst.w   d5
        beq.s   .done
        lea     sym,a0                          ; its picture
        moveq   #0,d5
        move.b  (a0,d0.w),d5
        mulu.w  #ICON*ICON,d5
        lea     cards,a0
        add.l   d5,a0
        sub.w   #ICON-2,d3                      ; (in its middle)
        lsr.w   #1,d3
        add.w   d3,d1
        subq.w  #1,d1
        sub.w   #ICON-2,d4
        lsr.w   #1,d4
        add.w   d4,d2
        subq.w  #1,d2
        moveq   #ICON,d3
        moveq   #ICON,d4
        rom     ROM_GFXPICTURE
.done:  movem.l (sp)+,d0-d5/a0
        rts

; D1, D2, D3 × D4 filled in colour D0, its corners cut
rounded:
        movem.l d1-d5,-(sp)
        move.l  d0,d5
        cmp.w   #3,d3
        blo.s   .plain
        cmp.w   #3,d4
        blo.s   .plain
        addq.l  #1,d1
        subq.l  #2,d3
        rom     ROM_GFXFILL
        subq.l  #1,d1
        addq.l  #2,d3
        addq.l  #1,d2
        subq.l  #2,d4
.plain: rom     ROM_GFXFILL
        movem.l (sp)+,d1-d5
        rts

; Over the sky: the pairs found, the turns, the time, the fewest turns for this size
draw_bar:
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        moveq   #FIELD_Y-2,d4
        moveq   #C_SPACE,d5
        rom     ROM_GFXFILL
        lea     line_buf,a1                     ; "3/12"
        moveq   #0,d0
        move.w  found,d0
        bsr     put_num
        move.b  #'/',(a1)+
        move.w  pairs,d0
        bsr     put_num
        moveq   #FIELD_X,d1
        lea     txt_pairs,a0
        bsr     stat
        lea     line_buf,a1
        moveq   #0,d0
        move.w  turns,d0
        bsr     put_num
        move.l  #FIELD_X+86,d1
        lea     txt_turns,a0
        bsr     stat
        lea     line_buf,a1                     ; "1:05"
        move.l  frames,d0
        divul.l #60,d0
        bsr     put_time
        move.l  #FIELD_X+164,d1
        lea     txt_time,a0
        bsr     stat
        lea     line_buf,a1                     ; the fewest turns (– none yet)
        move.w  keep+K_SIZE,d0
        add.w   d0,d0
        lea     keep+K_BEST,a0
        move.w  (a0,d0.w),d0
        bne.s   .best
        move.b  #'-',(a1)+
        clr.b   (a1)
        bra.s   .shown
.best:  and.l   #$FFFF,d0
        bsr     put_num
.shown: move.l  #FIELD_X+244,d1
        lea     txt_best,a0
        bsr     stat
        lea     size_names,a0                   ; the size, dim, at the right
        move.w  keep+K_SIZE,d0
.size:  subq.w  #1,d0
        bmi.s   .named
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .size
.named: move.l  a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,a0
        move.l  #FIELD_X+FIELD_W,d1
        sub.l   d0,d1
        moveq   #6,d2
        move.l  #C_DIMTEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; Its name A0 at x D1 (dim), the text in line_buf after it (white)
stat:   movem.l d0-d4,-(sp)
        moveq   #6,d2
        move.l  #C_DIMTEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT                     ; → D0, the x after it
        move.l  d0,d1
        addq.l  #6,d1
        lea     line_buf,a0
        move.l  #C_WHITE,d3
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4
        rts

; After the end, over the sky's foot: the constellation's name; the turns and the time
draw_banner:
        cmp.w   #S_WON,state
        bne     .done
        moveq   #FIELD_X,d1
        move.l  #FIELD_Y+FIELD_H-BANNER_H,d2
        move.l  #FIELD_W,d3
        moveq   #BANNER_H,d4
        moveq   #C_BAND,d5
        rom     ROM_GFXFILL
        lea     con_names,a0                    ; its name
        move.w  con,d0
.name:  subq.w  #1,d0
        bmi.s   .named
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .name
.named: moveq   #STYLE_BOLD,d1
        bsr     centred
        move.l  #FIELD_Y+FIELD_H-BANNER_H+5,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        lea     line_buf,a1                     ; "All found in 14 turns, 1:23. N: another sky"
        lea     txt_found,a0
        tst.w   new_best
        beq.s   .said
        lea     txt_bestyet,a0
.said:  bsr     append
        moveq   #0,d0
        move.w  turns,d0
        bsr     put_num
        lea     txt_turnsin,a0
        bsr     append
        move.l  frames,d0
        divul.l #60,d0
        bsr     put_time
        lea     txt_another,a0
        bsr     append
        lea     line_buf,a0
        moveq   #0,d1
        bsr     centred
        move.l  #FIELD_Y+FIELD_H-BANNER_H+20,d2
        move.l  #C_DIMTEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; → D1: the x at which the text A0, in style D1, stands in the sky's middle
centred:
        move.l  d0,-(sp)
        rom     ROM_GFXTEXTW
        move.l  #FIELD_W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        add.l   #FIELD_X,d1
        move.l  (sp)+,d0
        rts

; ── Sounds ──────────────────────────────────────────────────────────────────

sound_flip:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #81<<16,d2
        moveq   #12,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_back:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #67<<16,d2
        moveq   #10,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_match:
        movem.l d0-d3/a0,-(sp)
        moveq   #29,d0
        moveq   #WAVE_SINE,d1
        move.l  #84<<16,d2
        moveq   #18,d3
        bsr     blip
        move.l  #300<<16,AUD_DECAY(a0)
        moveq   #30,d0
        move.l  #91<<16,d2
        bsr     blip
        move.l  #400<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_won:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_SINE,d1
        move.l  #72<<16,d2
        moveq   #20,d3
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)
        moveq   #28,d0
        move.l  #79<<16,d2
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)
        moveq   #29,d0
        move.l  #84<<16,d2
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)
        moveq   #30,d0
        move.l  #88<<16,d2
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

; Voice D0 sounds wave D1 at note D2 (16.16), at volume D3, short → A0 the voice
blip:   move.l  d0,-(sp)
        lea     AUD,a0
        mulu.w  #AUD_VOICE,d0
        add.l   d0,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  d1,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  d2,AUD_PITCH(a0)
        move.l  d3,d0
        swap    d0
        clr.w   d0
        move.l  d0,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #80<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        move.l  (sp)+,d0
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The number D0 (unsigned) at A1, A1 after it
put_num:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        movem.l (sp)+,d0-d2/a0
        rts

; D0 seconds as "m:ss" at A1, A1 after it
put_time:
        movem.l d0-d1,-(sp)
        divu.w  #60,d0
        move.l  d0,d1
        and.l   #$FFFF,d0
        bsr     put_num
        move.b  #':',(a1)+
        swap    d1
        cmp.w   #10,d1
        bhs.s   .two
        move.b  #'0',(a1)+
.two:   moveq   #0,d0
        move.w  d1,d0
        bsr     put_num
        movem.l (sp)+,d0-d1
        rts

; The text A0 at A1 (its 0 too), A1 left at that 0
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

        data

; Each size: columns, rows, a cell's width and height, the grid's place in the sky
sizes:  dc.w    4,3,88,76,0,1
        dc.w    6,4,58,57,2,1
        dc.w    8,5,44,46,0,0

; The faint stars' colours
dim_colours:
        dc.b    113,149,119,184
        even

; The window round the sky, the frame: x, y, width, height, colour, −1 after (the bar over it
; draw_bar fills)
frame_rects:
        dc.w    0,FIELD_Y-2,FIELD_X-2,H-FIELD_Y+2,C_SPACE
        dc.w    FIELD_X+FIELD_W+2,FIELD_Y-2,W-FIELD_X-FIELD_W-2,H-FIELD_Y+2,C_SPACE
        dc.w    FIELD_X-2,FIELD_Y+FIELD_H+2,FIELD_W+4,H-FIELD_Y-FIELD_H-2,C_SPACE
        dc.w    FIELD_X-2,FIELD_Y-2,FIELD_W+4,2,C_FRAME
        dc.w    FIELD_X-2,FIELD_Y+FIELD_H,FIELD_W+4,2,C_FRAME
        dc.w    FIELD_X-2,FIELD_Y,2,FIELD_H,C_FRAME
        dc.w    FIELD_X+FIELD_W,FIELD_Y,2,FIELD_H,C_FRAME
        dc.w    -1

; The constellations: their stars (how many, then x, y in hundredths of the sky, size 1 or 2
; each), their lines (how many, then the two stars each)
cons:   dc.b    8                               ; Orion
        dc.b    28,18,2, 68,22,2, 42,52,1, 50,49,1, 58,46,1, 36,88,1, 74,84,2, 47,6,1
        dc.b    8, 7,0, 7,1, 0,2, 1,4, 2,3, 3,4, 2,5, 4,6
        dc.b    7                               ; the Big Dipper
        dc.b    6,30,1, 22,22,1, 36,26,1, 50,36,1, 52,62,1, 80,68,2, 78,34,2
        dc.b    7, 0,1, 1,2, 2,3, 3,4, 4,5, 5,6, 6,3
        dc.b    5                               ; Cassiopeia
        dc.b    8,38,1, 28,72,2, 48,44,2, 68,66,1, 90,30,1
        dc.b    4, 0,1, 1,2, 2,3, 3,4
        dc.b    7                               ; Cygnus
        dc.b    50,6,2, 50,40,1, 53,94,1, 32,32,1, 12,22,1, 70,50,1, 88,64,1
        dc.b    6, 0,1, 1,2, 1,3, 3,4, 1,5, 5,6
        dc.b    8                               ; Leo
        dc.b    22,78,2, 18,58,1, 25,40,2, 18,24,1, 27,10,1, 62,38,1, 88,58,2, 60,62,1
        dc.b    8, 0,1, 1,2, 2,3, 3,4, 2,5, 5,6, 6,7, 7,0
        dc.b    12                              ; Scorpius
        dc.b    10,10,1, 14,24,1, 9,38,1, 26,27,1, 37,36,2, 44,50,1, 49,64,1, 57,76,1, 68,86,1
        dc.b    80,88,1, 89,78,1, 85,64,2
        dc.b    11, 0,1, 1,2, 1,3, 3,4, 4,5, 5,6, 6,7, 7,8, 8,9, 9,10, 10,11

con_names:
        dc.b    "Orion",0
        dc.b    "The Big Dipper",0
        dc.b    "Cassiopeia",0
        dc.b    "Cygnus, the Swan",0
        dc.b    "Leo, the Lion",0
        dc.b    "Scorpius",0

size_names:
        dc.b    "6 pairs",0
        dc.b    "12 pairs",0
        dc.b    "20 pairs",0

title:          dc.b    "Constellations",0
txt_pairs:      dc.b    "PAIRS",0
txt_turns:      dc.b    "TURNS",0
txt_time:       dc.b    "TIME",0
txt_best:       dc.b    "BEST",0
txt_found:      dc.b    "All found in ",0
txt_bestyet:    dc.b    "Best yet! ",0
txt_turnsin:    dc.b    " turns, ",0
txt_another:    dc.b    ". N: another sky",0
        even
icon_pic:       incbin  "constellations_icon.bin"
cards:          incbin  "constellations_cards.bin"  ; (make_assets.py draws them)

        bss

K_BEST          equ     4                       ; in the keep block (no file before): the fewest
K_SIZE          equ     10                      ; turns for each size (0 none); the size chosen

keep:           ds.b    APP_KEEPSIZE
seed:           ds.l    1
frames:         ds.l    1                       ; the time played
canvas:         ds.l    1                       ; the window's pixels …
stride:         ds.l    1                       ; … and its bytes a line
drawn_sum:      ds.l    1                       ; what the bar showed (bar_sum)
state:          ds.w    1
cols:           ds.w    1                       ; the grid: its columns and rows …
rows:           ds.w    1
cw:             ds.w    1                       ; … its cells' width and height …
ch:             ds.w    1
gx:             ds.w    1                       ; … and where it is in the sky
gy:             ds.w    1
ncards:         ds.w    1
pairs:          ds.w    1
found:          ds.w    1
turns:          ds.w    1
pick1:          ds.w    1                       ; the cards turned (−1 none) …
pick2:          ds.w    1
same:           ds.w    1                       ; … whether they are the same …
wait_t:         ds.w    1                       ; … and the frames before they are settled
won_t:          ds.w    1                       ; (frames before the end is shown)
con:            ds.w    1                       ; the constellation …
lit:            ds.w    1                       ; … its lines lit
pen:            ds.w    1                       ; (the colour the sky is drawn in)
cursor:         ds.w    1                       ; the keyboard's frame: its card …
show_cur:       ds.w    1                       ; … shown
new_best:       ds.w    1
full:           ds.w    1                       ; 1: all of it drawn the next time …
drawn_state:    ds.w    1                       ; … else what changed since the state drawn
changed:        ds.w    1                       ; (a card marked)
cstate:         ds.b    MAX_CARDS               ; each card: 0 face down, 1 up, 2 gone …
anim:           ds.b    MAX_CARDS               ; … frames it has still to turn or go …
akind:          ds.b    MAX_CARDS               ; … turning up 1, down 2, going 3 …
dirty:          ds.b    MAX_CARDS               ; … to be drawn again
sym:            ds.b    MAX_CARDS               ; each card's picture
order:          ds.b    SYMBOLS
num_buf:        ds.b    16
line_buf:       ds.b    80
        even
sky:            ds.l    1                       ; the sky: in the memory after the BSS
                                                ; (APP_MEMORY), not cleared
