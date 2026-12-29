; Eclipse: the old game of turning the other's discs, played with suns and moons; a game, an app (see the
; manual's Apps).
;
; Put a sun so that a row of moons, across, down or aslant, stands between it and another of your suns, and
; they are eclipsed: each becomes a sun; so do the moons with suns. Who cannot turn any passes; when nobody
; can, who has the most has won. A click puts one, or the arrows and Space. Against the computer, as the suns
; or the moons, at four levels (Cadet, Pilot, Captain, Admiral: 1–4), two at the same machine, or two over
; the net (eclipse_net.i). N another game, U or Cmd+Z takes a move back, H a hint, M shows or hides where you can
; go. The game, the level and what was won and lost at each are kept with the window.
;
; The computer looks ahead (negamax with alpha and beta): 1, 2, 4 or 6 moves, and near the end to the last.
; Its thinking has a stack of its own and is gone on with for a while each frame (resume, yield), so that
; NovaOS and the other windows go on meanwhile.
;
; The pictures are made by tools/assets/system/make_eclipse.py: all of the window behind (sky), a sun turning
; into a moon in 13 pictures (discs), the score's digits. Only what changed is drawn (the window keeps the
; rest), all of it when something new is shown.
;
; Build:  rmac -p -m68040 -i../../../sdk -o eclipse.app eclipse.s

        include "nova68.i"

W               equ     400                     ; the window, the sky's size
H               equ     268
BOARD_X         equ     14
BOARD_Y         equ     14
CELL            equ     30
BOARD_W         equ     (CELL*8)
PANEL_X         equ     270                     ; at the right: the scores, what is going on, the buttons
PANEL_W         equ     116
SCORE1_Y        equ     14                      ; (the glass in the sky picture)
SCORE2_Y        equ     70
SCORE_H         equ     50
SAY_Y           equ     130
BUTTON_Y        equ     192
BUTTON_STEP     equ     22
BUTTON_H        equ     18
DISC            equ     26                      ; a disc's picture …
P_SUN           equ     0                       ; … the first a sun …
P_MOON          equ     12                      ; … the last a moon
DIGIT_W         equ     12
DIGIT_H         equ     16

SUN             equ     1                       ; what a place of the board holds, and whose turn it is
MOON            equ     2                       ; (the other: eor 3)

S_PLAY          equ     0
S_COUNT         equ     1                       ; the end: the discs lined up and counted …
S_OVER          equ     2                       ; … and who won

ONE_SUN         equ     0                       ; who plays: you the suns …
ONE_MOON        equ     1                       ; … the moons …
TWO             equ     2                       ; … or two (NET, over the net: eclipse_net.i)

T_MOVE          equ     1                       ; what the computer thinks of: its move …
T_HINT          equ     2                       ; … or yours

RIPPLE          equ     5                       ; frames between one disc turning and the next beyond it
TURN_STEP       equ     2                       ; frames each picture of the turning is shown
THINK_LEAST     equ     40                      ; frames it takes over a move at least …
THINK_MOST      equ     300                     ; … and at most: then the best it has found
PASS_TIME       equ     75                      ; frames a pass is told of
HIST_SIZE       equ     104                     ; a move to take back: the board (100), whose turn, the last put
HIST_MAX        equ     64
WORK            equ     3000                    ; what it does in a frame: positions × (their empty places + 20)
TO_END          equ     99                      ; as many moves ahead as there are
INFINITE        equ     100000000
STACK           equ     8192                    ; the thinking's

M_NEW           equ     1                       ; the menu's
M_BACK          equ     2
M_HINT          equ     3
M_SHOW          equ     4
M_LEAVE         equ     5                       ; (not in the menu: the buttons of a game over the net)
M_WAVE          equ     6
M_MODE          equ     10                      ; (to 13)
M_LEVEL         equ     20                      ; (to 23)

; The colour cube's numbers (76 + r·30 + g·5 + b, worked out: rmac reads + and * left to right)
C_WHITE         equ     255
C_DIM           equ     184                     ; 3,3,3
C_GOLD          equ     246                     ; 5,4,0
C_SILVER        equ     219                     ; 4,4,3
C_SUNDOT        equ     211                     ; 4,3,0
C_MOONDOT       equ     154                     ; 2,3,3
C_LAST          equ     128                     ; 1,4,2
C_CURSOR        equ     255
C_BAND          equ     77                      ; 0,0,1
C_BANDEDGE      equ     124                     ; 1,3,3

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    0
        dc.l    icon_pic
        dc.l    menu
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
        cmp.l   #EV_MENU,d0
        beq     chosen
        cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_CLOSE,d0
        beq     close
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   move.l  d1,d7
        move.l  SYS+SYS_FRAME_COUNT,seed
        clr.l   HOST+HOST_ARG0                  ; (the time only)
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        eor.l   d0,seed
        or.l    #1,seed
        tst.l   d7
        beq.s   .first
        cmp.l   #"ECLP",keep
        beq.s   .kept
.first: lea     keep,a0                         ; nothing kept: against Pilot, as the suns
        moveq   #(K_SIZE/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.l  #"ECLP",keep
        move.w  #1,keep+K_LEVEL
        move.w  #1,keep+K_SHOW
.kept:  bsr     restore
        bra     none

close:  bsr     net_leave
        bra     none

; The game that was going on at this machine (or another), as it was kept
restore:
        move.w  keep+K_MODE,mode
        tst.w   keep+K_PLAYING
        beq     new_game
        bsr     clear_game
        lea     keep+K_BOARD,a0
        lea     bd,a1
        moveq   #(100/4)-1,d0
.board: move.l  (a0)+,(a1)+
        dbf     d0,.board
        move.w  keep+K_TURN,turn
        move.w  keep+K_LAST,last
        bsr     show_board
        bra     find_legal

; ── The game ────────────────────────────────────────────────────────────────

; Another game: two suns and two moons in the middle, the suns first
new_game:
        movem.l d0-d1/a0,-(sp)
        bsr     clear_game
        move.b  #MOON,bd+44
        move.b  #SUN,bd+45
        move.b  #SUN,bd+54
        move.b  #MOON,bd+55
        move.w  #SUN,turn
        bsr     show_board
        bsr     find_legal
        bsr     keep_game
        movem.l (sp)+,d0-d1/a0
        rts

clear_game:
        lea     bd,a0
        moveq   #(100/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.w  #-1,last
        move.w  #-1,hint
        move.w  #-1,hover
        clr.w   hist_n
        clr.w   moving
        clr.w   wait_t
        clr.w   passed
        clr.w   thinking
        move.w  #S_PLAY,state
        move.w  #1,full
        rts

; The discs shown as the board is, still
show_board:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #63,d0
.cell:  bsr     place_of                        ; → D1
        moveq   #-1,d2
        lea     bd,a0
        move.b  (a0,d1.w),d1
        beq.s   .put
        moveq   #P_SUN,d2
        cmp.b   #SUN,d1
        beq.s   .put
        moveq   #P_MOON,d2
.put:   lea     shown,a1
        move.b  d2,(a1,d0.w)
        lea     goal,a1
        move.b  d2,(a1,d0.w)
        dbf     d0,.cell
        bsr     mark_all
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Cell D0 (0–63) → D1 its place in the board (which has a border: 10 × 10)
place_of:
        move.w  d0,d1
        lsr.w   #3,d1
        add.w   d1,d1                           ; (row × 10 + column + 11 = cell + row × 2 + 11)
        add.w   d0,d1
        add.w   #11,d1
        rts

; Place D1 in the board → D0 its cell
cell_of:
        move.l  d2,-(sp)
        moveq   #0,d0
        move.w  d1,d0
        divu.w  #10,d0
        move.w  d0,d2
        subq.w  #1,d2
        lsl.w   #3,d2                           ; its row × 8 …
        swap    d0
        subq.w  #1,d0                           ; … its column
        add.w   d2,d0
        and.l   #$FF,d0
        move.l  (sp)+,d2
        rts

; Whether the computer plays the one whose turn it is, or the other over the net does: Z clear if so
computers_turn:
        move.w  d0,-(sp)
        move.w  mode,d0
        cmp.w   #TWO,d0
        beq.s   .not
        blo.s   .one
        tst.w   net_ready
        beq.s   .so
        move.w  net_side,d0
        cmp.w   turn,d0
        beq.s   .not
        bra.s   .so
.one:
        addq.w  #1,d0                           ; (you: 1 the suns, 2 the moons)
        cmp.w   turn,d0
        beq.s   .not
.so:    move.w  (sp)+,d0
        and.b   #$FB,ccr
        rts
.not:   move.w  (sp)+,d0
        or.b    #4,ccr
        rts

; The places the one whose turn it is can put a disc: legal, nlegal
find_legal:
        movem.l d0-d4/a0-a3,-(sp)
        clr.w   nlegal
        lea     bd,a0
        moveq   #63,d4
.cell:  move.w  d4,d0
        bsr     place_of
        move.w  d1,d0
        move.w  turn,d1
        moveq   #0,d3
        tst.b   (a0,d0.w)
        bne.s   .put
        bsr     can_put
        beq.s   .put
        moveq   #1,d3
        addq.w  #1,nlegal
.put:   lea     legal,a3
        move.b  d3,(a3,d4.w)
        dbf     d4,.cell
        bsr     mark_all
        movem.l (sp)+,d0-d4/a0-a3
        rts

; The disc of the one whose turn it is put in cell D0, if it may be
put_disc:
        movem.l d0-d6/a0-a3,-(sp)
        lea     legal,a0
        tst.b   (a0,d0.w)
        beq     .done
        bsr     remember
        clr.w   thinking
        move.w  #-1,hint
        clr.w   passed
        move.w  d0,last
        move.w  d0,d6                           ; D6 the cell
        bsr     place_of
        move.w  d1,d0
        move.w  turn,d1
        lea     bd,a0
        lea     turned,a2
        bsr     flips                           ; the others' it turns: their places from turned to A2
        move.b  d1,(a0,d0.w)
        moveq   #P_SUN,d5                       ; D5 the picture they become
        cmp.w   #SUN,d1
        beq.s   .pic
        moveq   #P_MOON,d5
.pic:   lea     shown,a1
        move.b  d5,(a1,d6.w)
        lea     goal,a1
        move.b  d5,(a1,d6.w)
        lea     turned,a3
.each:  cmp.l   a2,a3
        beq.s   .put
        move.l  (a3)+,a1
        move.b  d1,(a1)
        move.l  d1,-(sp)
        move.l  a1,d1
        sub.l   #bd,d1
        bsr     cell_of                         ; → D0
        lea     goal,a1
        move.b  d5,(a1,d0.w)
        bsr     far_from                        ; → D1: how far from the one put
        mulu.w  #RIPPLE,d1
        lea     delay,a1
        move.b  d1,(a1,d0.w)
        move.l  (sp)+,d1
        bra.s   .each
.put:   clr.w   flip_n
        move.w  #1,moving
        move.w  #1,panel
        bsr     mark_all
        bsr     sound_put
.done:  movem.l (sp)+,d0-d6/a0-a3
        rts

; → D1: how many cells it is from cell D0 to cell D6, across, down or aslant
far_from:
        movem.l d2-d3,-(sp)
        move.w  d0,d1
        and.w   #7,d1
        move.w  d6,d2
        and.w   #7,d2
        sub.w   d2,d1
        bpl.s   .across
        neg.w   d1
.across:
        move.w  d0,d2
        lsr.w   #3,d2
        move.w  d6,d3
        lsr.w   #3,d3
        sub.w   d3,d2
        bpl.s   .down
        neg.w   d2
.down:  cmp.w   d2,d1
        bhs.s   .done
        move.w  d2,d1
.done:  movem.l (sp)+,d2-d3
        rts

; The discs have turned: the other's turn, unless they can turn none (then they pass; neither: the end)
next_turn:
        movem.l d0-d1/a0,-(sp)
        eor.w   #3,turn
        bsr     find_legal
        tst.w   nlegal
        bne.s   .go
        eor.w   #3,turn
        bsr     find_legal
        tst.w   nlegal
        beq.s   .over
        move.w  turn,d0
        eor.w   #3,d0
        move.w  d0,passed
        move.w  #PASS_TIME,wait_t
        bsr     sound_pass
.go:    move.w  #1,panel
        bsr     keep_game
        bra.s   .done
.over:  bsr     count_discs
        move.w  #S_COUNT,state                  ; (a moment first, the last one seen)
        move.w  #50,wait_t
        clr.w   counted
        move.w  #1,panel
        bsr     keep_game
        cmp.w   #NET,mode
        bne.s   .done
        bsr     net_over
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The suns and moons on the board → suns, moons
count_discs:
        movem.l d0-d2/a0,-(sp)
        clr.w   suns
        clr.w   moons
        lea     bd,a0
        moveq   #99,d0
.cell:  move.b  (a0)+,d1
        beq.s   .next
        cmp.b   #SUN,d1
        bne.s   .moon
        addq.w  #1,suns
        bra.s   .next
.moon:  addq.w  #1,moons
.next:  dbf     d0,.cell
        movem.l (sp)+,d0-d2/a0
        rts

; The end: the board emptied, then the suns lined up from its top and the moons from its foot, one of each at a
; time; then who won
count_step:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  counted,d0
        bne.s   .on
        lea     shown,a0                        ; (first: all taken up)
        lea     goal,a1
        moveq   #63,d1
.empty: move.b  #-1,(a0)+
        move.b  #-1,(a1)+
        dbf     d1,.empty
        move.w  #-1,last
        bsr     mark_all
        move.w  #1,counted
        move.w  #20,wait_t
        bra     .done
.on:    subq.w  #1,d0                           ; D0: how many of each there are
        moveq   #0,d3                           ; (D3: one put)
        cmp.w   suns,d0
        bhs.s   .moon
        lea     shown,a0
        move.b  #P_SUN,(a0,d0.w)
        lea     goal,a0
        move.b  #P_SUN,(a0,d0.w)
        bsr     mark
        moveq   #1,d3
.moon:  cmp.w   moons,d0
        bhs.s   .put
        move.l  d0,-(sp)
        neg.w   d0
        add.w   #63,d0
        lea     shown,a0
        move.b  #P_MOON,(a0,d0.w)
        lea     goal,a0
        move.b  #P_MOON,(a0,d0.w)
        bsr     mark
        move.l  (sp)+,d0
        moveq   #1,d3
.put:   tst.w   d3
        beq.s   .over
        bsr     sound_count
        addq.w  #1,counted
        move.w  #1,panel
        move.w  #2,wait_t
        bra.s   .done
.over:  move.w  #S_OVER,state
        move.w  mode,d0                         ; against the computer (or over the net): won, lost or even
        cmp.w   #TWO,d0
        beq.s   .drawn
        moveq   #4,d1                           ; (even)
        move.w  suns,d2
        sub.w   moons,d2
        beq.s   .told
        cmp.w   #NET,d0                         ; (as the moons: the other way)
        bne.s   .side
        move.w  net_side,d0
        subq.w  #1,d0
.side:  tst.w   d0
        beq.s   .way
        neg.w   d2
.way:   moveq   #0,d1
        tst.w   d2
        bpl.s   .told
        moveq   #2,d1
.told:  move.w  d1,outcome
        bsr     tally
        addq.w  #1,(a0,d1.w)
        cmp.w   #2,d1
        bne.s   .drawn
        bsr     sound_lost
        bra.s   .full
.drawn: bsr     sound_won
.full:  move.w  #1,full
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; → A0: how many games you have won, lost and even, at this level or against the one over the net
tally:  move.l  d0,-(sp)
        lea     net_won,a0
        cmp.w   #NET,mode
        beq.s   .done
        lea     keep+K_WON,a0
        move.w  keep+K_LEVEL,d0
        mulu.w  #6,d0
        add.w   d0,a0
.done:  move.l  (sp)+,d0
        rts

; The board as it is put among those to take back
remember:
        movem.l d0/a0-a1,-(sp)
        move.w  hist_n,d0
        cmp.w   #HIST_MAX,d0
        bhs.s   .done
        mulu.w  #HIST_SIZE,d0
        lea     hist,a1
        add.l   d0,a1
        lea     bd,a0
        moveq   #(100/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  turn,(a1)+
        move.w  last,(a1)
        addq.w  #1,hist_n
.done:  movem.l (sp)+,d0/a0-a1
        rts

; A move taken back (against the computer: to your last)
take_back:
        movem.l d0/a0-a1,-(sp)
        cmp.w   #S_PLAY,state
        bne     .done
        cmp.w   #NET,mode                       ; (not over the net)
        beq     .done
        tst.w   moving
        bne     .done
        tst.w   hist_n
        beq     .done
        clr.w   thinking
.again: subq.w  #1,hist_n
        move.w  hist_n,d0
        mulu.w  #HIST_SIZE,d0
        lea     hist,a0
        add.l   d0,a0
        lea     bd,a1
        moveq   #(100/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  (a0)+,turn
        move.w  (a0),last
        bsr     computers_turn
        beq.s   .yours
        tst.w   hist_n
        bne.s   .again
.yours: move.w  #-1,hint
        clr.w   passed
        clr.w   wait_t
        bsr     show_board
        bsr     find_legal
        bsr     keep_game
        bsr     sound_back
        move.w  #1,panel
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The game into what NovaOS keeps for the window
keep_game:
        movem.l d0/a0-a1,-(sp)
        cmp.w   #NET,mode                       ; (one over the net is not: the one before it still is)
        beq.s   .done
        lea     bd,a0
        lea     keep+K_BOARD,a1
        moveq   #(100/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  turn,keep+K_TURN
        move.w  last,keep+K_LAST
        clr.w   keep+K_PLAYING
        cmp.w   #S_PLAY,state
        bne.s   .done
        move.w  #1,keep+K_PLAYING
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Cell D0 to be drawn again; all of them
mark:   move.l  a0,-(sp)
        lea     dirty,a0
        st      (a0,d0.w)
        st      changed
        move.l  (sp)+,a0
        rts
mark_all:
        movem.l d0/a0,-(sp)
        lea     dirty,a0
        moveq   #(64/4)-1,d0
.each:  move.l  #-1,(a0)+
        dbf     d0,.each
        st      changed
        movem.l (sp)+,d0/a0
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

; ── The rule ────────────────────────────────────────────────────────────────

; D1's disc put at place D0 of the board A0: those it turns, their addresses at A2, A2 after them (none: it
; may not be put there). All else kept
flips:  movem.l d2-d4/a1/a3-a4,-(sp)
        moveq   #3,d2
        eor.b   d1,d2                           ; D2 the other's
        lea     (a0,d0.w),a4
        lea     ways,a3
        moveq   #7,d3
.way:   move.w  (a3)+,d4
        lea     (a4,d4.w),a1
        cmp.b   (a1),d2
        bne.s   .next
.on:    add.w   d4,a1                           ; past the other's …
        cmp.b   (a1),d2
        beq.s   .on
        cmp.b   (a1),d1                         ; … to one of one's own: those between
        bne.s   .next
.back:  sub.w   d4,a1
        cmp.l   a4,a1
        beq.s   .next
        move.l  a1,(a2)+
        bra.s   .back
.next:  dbf     d3,.way
        movem.l (sp)+,d2-d4/a1/a3-a4
        rts

; Whether D1's disc turns any at place D0 of the board A0 (empty): Z clear if it does. All kept
can_put:
        movem.l d2-d4/a1/a3-a4,-(sp)
        moveq   #3,d2
        eor.b   d1,d2
        lea     (a0,d0.w),a4
        lea     ways,a3
        moveq   #7,d3
.way:   move.w  (a3)+,d4
        lea     (a4,d4.w),a1
        cmp.b   (a1),d2
        bne.s   .next
.on:    add.w   d4,a1
        cmp.b   (a1),d2
        beq.s   .on
        cmp.b   (a1),d1
        beq.s   .yes
.next:  dbf     d3,.way
        moveq   #0,d2                           ; (movem leaves the flags)
        bra.s   .done
.yes:   moveq   #1,d2
.done:  movem.l (sp)+,d2-d4/a1/a3-a4
        rts

; ── The computer's thinking ─────────────────────────────────────────────────

; It begins to think of a move for the one whose turn it is: D0 = T_MOVE or T_HINT
start_thinking:
        movem.l d0/a0-a1,-(sp)
        move.w  d0,thinking
        clr.w   think_t
        clr.w   think_done
        move.w  #-1,best_move
        lea     bd,a0                           ; (on a board of its own)
        lea     sb,a1
        moveq   #(100/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  turn,think_me
        move.w  keep+K_LEVEL,d0
        cmp.w   #T_HINT,thinking                ; (a hint: Captain's)
        bne.s   .level
        moveq   #2,d0
.level: move.w  d0,think_level
        move.w  #1,nodes                        ; (until it has counted the empty places)
        lea     think_stack+STACK,a0
        move.l  #think,-(a0)                    ; where it begins, its registers as they are
        lea     -60(a0),a0
        move.l  a0,think_sp
        move.w  #1,panel
        movem.l (sp)+,d0/a0-a1
        rts

; The thinking gone on with, until it has done its share of the frame or is done
resume: movem.l d0-d7/a0-a6,-(sp)
        move.w  nodes,budget
        move.l  sp,main_sp
        move.l  think_sp,sp
        movem.l (sp)+,d0-d7/a0-a6
        rts
yield:  movem.l d0-d7/a0-a6,-(sp)
        move.l  sp,think_sp
        move.l  main_sp,sp
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The best move for think_me on sb → best_move (a place), then think_done
think:  lea     sb,a0
        lea     undo,a2
        moveq   #0,d3                           ; D3: the empty places
        moveq   #63,d0
.empty: bsr     place_of
        tst.b   (a0,d1.w)
        bne.s   .taken
        addq.w  #1,d3
.taken: dbf     d0,.empty
        move.l  #WORK,d0
        move.w  d3,d1
        add.w   #20,d1
        divu.w  d1,d0
        move.w  d0,nodes
        move.w  think_level,d2                  ; how far it looks, and to the end from how many left
        lsl.w   #3,d2
        lea     levels,a1
        add.w   d2,a1
        moveq   #0,d7
        move.w  (a1)+,d7
        cmp.w   (a1)+,d3
        bhi.s   .far
        moveq   #TO_END,d7
.far:   move.w  (a1),think_noise
        move.w  d7,think_to
        lea     order,a1
        lea     tries,a3
        moveq   #(60/4)-1,d0
.tries: move.l  (a1)+,(a3)+
        dbf     d0,.tries
        cmp.w   #2,d7                           ; two moves ahead first, then four … : the best then is tried first
        bls.s   .look                           ; the next time, and less is left to look at
        moveq   #2,d7
.look:  move.w  think_me,d1
        move.l  #-INFINITE*2,d2                 ; D2 the best so far
        lea     tries,a1
        moveq   #59,d3
.cell:  moveq   #0,d0
        move.b  (a1)+,d0
        tst.b   (a0,d0.w)
        bne     .next
        move.l  a2,a3
        bsr     flips
        cmp.l   a3,a2
        beq     .next
        bsr     make
        move.l  d0,-(sp)
        moveq   #0,d6                           ; (beta: what chance could still make better than the best is
        move.w  think_noise,d6                  ; known well enough)
        sub.l   d2,d6
        move.l  #-INFINITE*2,d5
        eor.w   #3,d1
        subq.w  #1,d7
        moveq   #0,d4
        bsr     nega
        addq.w  #1,d7
        eor.w   #3,d1
        neg.l   d0
        move.l  d0,d4
        bsr     random                          ; a little chance: not the same game each time
        and.l   #$FFFF,d0
        divu.w  think_noise,d0
        clr.w   d0
        swap    d0
        add.l   d0,d4
        move.l  (sp)+,d0
        bsr     unmake
        cmp.l   d2,d4
        ble.s   .next
        move.l  d4,d2
        move.w  d0,best_move
.next:  dbf     d3,.cell
        cmp.w   think_to,d7
        beq.s   .found
        lea     tries,a1                        ; the best to the front
        move.b  best_move+1,d0
        move.b  d0,d3
.shift: move.b  (a1),d2
        move.b  d3,(a1)+
        move.b  d2,d3
        cmp.b   d0,d2
        bne.s   .shift
        addq.w  #2,d7
        cmp.w   #6,d7                           ; (from six on to the end)
        bhi.s   .last
        cmp.w   think_to,d7
        bls     .look
.last:  move.w  think_to,d7
        bra     .look
.found: move.w  #1,think_done
.over:  bsr     yield
        bra.s   .over

; D1's disc at place D0, the discs from A3 to A2 turned
make:   movem.l a4-a5,-(sp)
        move.b  d1,(a0,d0.w)
        move.l  a3,a4
.each:  move.l  (a4)+,a5
        move.b  d1,(a5)
        cmp.l   a2,a4
        bne.s   .each
        movem.l (sp)+,a4-a5
        rts

; … and taken back; A2 = A3
unmake: movem.l d2/a4,-(sp)
        clr.b   (a0,d0.w)
        moveq   #3,d2
        eor.b   d1,d2
.each:  move.l  -(a2),a4
        move.b  d2,(a4)
        cmp.l   a3,a2
        bne.s   .each
        movem.l (sp)+,d2/a4
        rts

; How good the board A0 is for D1, whose turn it is, D7 moves on, between D5 and D6 (alpha and beta); D4 = 1
; when the other has just passed; A2 where what is turned is kept → D0. All else kept
nega:   subq.w  #1,budget
        bne.s   .go
        bsr     yield
.go:    tst.w   d7
        beq     worth
        movem.l d1-d7/a1-a3,-(sp)
        move.l  #-INFINITE*2,d2                 ; D2 the best so far
        lea     order,a1
        moveq   #59,d3
.cell:  moveq   #0,d0
        move.b  (a1)+,d0
        tst.b   (a0,d0.w)
        bne.s   .next
        move.l  a2,a3
        bsr     flips
        cmp.l   a3,a2
        beq.s   .next
        bsr     make
        movem.l d0/d5-d6,-(sp)
        exg     d5,d6
        neg.l   d5
        neg.l   d6
        eor.w   #3,d1
        subq.w  #1,d7
        moveq   #0,d4
        bsr     nega
        addq.w  #1,d7
        eor.w   #3,d1
        move.l  d0,d4
        neg.l   d4
        movem.l (sp)+,d0/d5-d6
        bsr     unmake
        cmp.l   d2,d4
        ble.s   .next
        move.l  d4,d2
        cmp.l   d5,d4
        ble.s   .next
        move.l  d4,d5
        cmp.l   d6,d4
        bge.s   .best                           ; (the other would not let it come to this)
.next:  dbf     d3,.cell
        cmp.l   #-INFINITE*2,d2
        bne.s   .best
        tst.l   12(sp)                          ; no move: a pass, or after one the end (D4 as it came)
        bne.s   .end
        exg     d5,d6
        neg.l   d5
        neg.l   d6
        eor.w   #3,d1
        moveq   #1,d4
        bsr     nega
        neg.l   d0
        bra.s   .done
.end:   bsr     difference
        muls.l  #1000,d0
        bra.s   .done
.best:  move.l  d2,d0
.done:  movem.l (sp)+,d1-d7/a1-a3
        rts

; → D0: D1's discs less the other's on the board A0
difference:
        movem.l d2-d3/a1,-(sp)
        moveq   #0,d0
        lea     11(a0),a1
        moveq   #77,d3
.cell:  move.b  (a1)+,d2
        beq.s   .next
        cmp.b   d1,d2
        beq.s   .mine
        subq.l  #2,d0
.mine:  addq.l  #1,d0
.next:  dbf     d3,.cell
        movem.l (sp)+,d2-d3/a1
        rts

; → D0: what the board A0 is worth to D1, as it stands: where the discs are (the corners are kept for good, those
; beside an empty one give it away), and how many moves each has
worth:  movem.l d1-d6/a1-a3,-(sp)
        moveq   #0,d0
        lea     11(a0),a1
        lea     weights,a2
        moveq   #77,d3
.cell:  move.b  (a2)+,d4
        move.b  (a1)+,d2
        beq.s   .next
        ext.w   d4
        ext.l   d4
        cmp.b   d1,d2
        beq.s   .mine
        neg.l   d4
.mine:  add.l   d4,d0
.next:  dbf     d3,.cell
        lea     corners,a2                      ; a corner taken: those beside it do no harm
        moveq   #3,d3
.corner:
        movem.w (a2)+,d2/d4-d6                  ; (the corner, the two beside it, the one aslant)
        tst.b   (a0,d2.w)
        beq.s   .free
        move.w  d4,d2
        moveq   #20,d4
        bsr.s   .forgive
        move.w  d5,d2
        bsr.s   .forgive
        move.w  d6,d2
        moveq   #50,d4
        bsr.s   .forgive
.free:  dbf     d3,.corner
        moveq   #0,d5                           ; the moves: D1's less the other's
        move.l  d0,-(sp)
        lea     order,a1
        moveq   #59,d3
.move:  moveq   #0,d0
        move.b  (a1)+,d0
        tst.b   (a0,d0.w)
        bne.s   .full
        bsr     can_put
        beq.s   .others
        addq.w  #1,d5
.others:
        eor.w   #3,d1
        bsr     can_put
        beq.s   .counted
        subq.w  #1,d5
.counted:
        eor.w   #3,d1
.full:  dbf     d3,.move
        move.l  (sp)+,d0
        muls.w  #8,d5
        add.l   d5,d0
        movem.l (sp)+,d1-d6/a1-a3
        rts
.forgive:
        move.b  (a0,d2.w),d2
        beq.s   .no
        cmp.b   d1,d2
        beq.s   .add
        sub.l   d4,d0
.no:    rts
.add:   add.l   d4,d0
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; D1 = 1 with its window in front, D2, D3 the pointer: the discs turn; then the next one's turn, the
; computer's thinking gone on with, the end counted; the place under the pointer
tick:   tst.w   form
        bne     .shown
        move.l  d1,d5
        move.w  d2,d6
        move.w  d3,d7
        cmp.w   #NET,mode
        bne.s   .discs
        bsr     net_tick
.discs: bsr     turn_discs
        tst.w   turning
        bne     .shown
        tst.w   moving
        beq.s   .still
        clr.w   moving
        bsr     next_turn
        bra     .shown
.still: tst.w   wait_t
        beq.s   .now
        subq.w  #1,wait_t
        bne     .shown
        cmp.w   #S_PLAY,state                   ; (a pass has been told of)
        bne     .shown
        clr.w   passed
        move.w  #1,panel
        bsr     mark_all
        bra     .shown
.now:   cmp.w   #S_COUNT,state
        bne.s   .play
        bsr     count_step
        bra     .shown
.play:  cmp.w   #S_PLAY,state
        bne     .shown
        cmp.w   #NET,mode
        beq     .net
        tst.w   thinking
        bne.s   .think
        bsr     computers_turn
        beq     .yours
        moveq   #T_MOVE,d0
        bsr     start_thinking
.think: addq.w  #1,think_t
        tst.w   think_done
        bne.s   .thought
        cmp.w   #THINK_MOST,think_t
        bhs.s   .thought
        bsr     resume
        bra     .shown
.thought:
        cmp.w   #T_HINT,thinking
        beq.s   .hint
        cmp.w   #THINK_LEAST,think_t
        blo     .shown
        move.w  best_move,d1
        bsr     cell_of
        bsr     put_disc
        bra     .shown
.hint:  clr.w   thinking
        move.w  best_move,d1
        bsr     cell_of
        move.w  d0,hint
        bsr     mark
        move.w  #1,panel
        bsr     sound_hint
        bra     .shown
.net:   bsr     net_turn
        bsr     may_play
        beq.s   .yours
        moveq   #-1,d0
        bra.s   .over
.yours: moveq   #-1,d0                          ; the place under the pointer, if a disc may be put there
        tst.l   d5
        beq.s   .over
        move.w  d6,d1
        move.w  d7,d2
        bsr     cell_at                         ; → D0
        tst.w   d0
        bmi.s   .over
        lea     legal,a0
        tst.b   (a0,d0.w)
        bne.s   .over
        moveq   #-1,d0
.over:  bsr     set_hover
.shown: tst.w   full
        bne     redraw
        tst.w   panel
        bne     redraw
        tst.b   changed
        bne     redraw
        bra     none

; The place under the pointer is cell D0 (−1 none)
set_hover:
        move.w  hover,d1
        cmp.w   d1,d0
        beq.s   .done
        move.w  d0,hover
        bmi.s   .left
        bsr     mark
.left:  move.w  d1,d0
        bmi.s   .done
        bsr     mark
.done:  rts

; The cell at D1, D2 in the window → D0 (−1 none)
cell_at:
        movem.l d1-d2,-(sp)
        moveq   #-1,d0
        sub.w   #BOARD_X,d1
        bmi.s   .done
        sub.w   #BOARD_Y,d2
        bmi.s   .done
        cmp.w   #BOARD_W,d1
        bge.s   .done
        cmp.w   #BOARD_W,d2
        bge.s   .done
        ext.l   d1
        divu.w  #CELL,d1
        ext.l   d2
        divu.w  #CELL,d2
        moveq   #0,d0
        move.w  d2,d0
        lsl.w   #3,d0
        add.w   d1,d0
.done:  movem.l (sp)+,d1-d2
        rts

; The discs on their way from one side to the other a step further; turning: whether any is
turn_discs:
        movem.l d0-d3/a0-a3,-(sp)
        clr.w   turning
        eor.w   #1,turn_t
        lea     shown,a0
        lea     goal,a1
        lea     delay,a2
        moveq   #63,d0
        moveq   #0,d3                           ; (D3: one has begun, in this frame)
.cell:  move.b  (a0,d0.w),d1
        cmp.b   (a1,d0.w),d1
        beq.s   .next
        move.w  #1,turning
        tst.b   (a2,d0.w)
        beq.s   .go
        subq.b  #1,(a2,d0.w)
        bra.s   .next
.go:    tst.w   turn_t                          ; (every other frame)
        bne.s   .next
        tst.b   d1                              ; (it begins: heard)
        beq.s   .begins
        cmp.b   #P_MOON,d1
        bne.s   .step
.begins:
        tst.w   d3
        bne.s   .step
        moveq   #1,d3
        bsr     sound_turn
.step:  moveq   #1,d2
        cmp.b   (a1,d0.w),d1
        blt.s   .on
        moveq   #-1,d2
.on:    add.b   d2,(a0,d0.w)
        bsr     mark
.next:  dbf     d0,.cell
        movem.l (sp)+,d0-d3/a0-a3
        rts

; ── The mouse, the keys, the menu ───────────────────────────────────────────

; A click: a disc put there, a button; after the end another game
press:  tst.w   form
        beq.s   .play
        cmp.w   #PANEL_X,d1
        blt     form_press
.play:  cmp.w   #PANEL_X,d1                     ; a button?
        blt.s   .board
        cmp.w   #PANEL_X+PANEL_W,d1
        bge     none
        sub.w   #BUTTON_Y,d2
        bmi     none
        ext.l   d2
        divu.w  #BUTTON_STEP,d2
        move.l  d2,d0
        swap    d0
        cmp.w   #BUTTON_H,d0
        bhs     none
        cmp.w   #3,d2
        bhs     none
        cmp.w   #NET,mode                       ; (New Game, Take Back, Hint; over the net Leave, Wave, Play Again)
        bne.s   .own
        addq.w  #3,d2
.own:   moveq   #0,d1
        lea     button_items,a0
        move.b  (a0,d2.w),d1
        bra     chosen
.board: cmp.w   #S_OVER,state
        beq     again
        bsr     may_play
        bne     none
        bsr     cell_at
        tst.w   d0
        bmi     none
        bsr     hide_cursor
        bsr     play_cell
        bra     redraw

; Another game (over the net: when the other wants it too)
again:  cmp.w   #NET,mode
        beq.s   .net
        bsr     new_game
        bra     redraw
.net:   cmp.w   #S_OVER,state
        bne     none
        tst.w   net_ready
        beq     none
        tst.w   net_want
        bne     none
        move.w  #1,net_want
        move.w  #1,full
        bsr     net_say_again
        tst.w   net_wants
        beq     redraw
        bsr     net_next
        bra     redraw

; Your disc in cell D0, if it may be put there: told to the other over the net
play_cell:
        cmp.w   #NET,mode
        bne     put_disc
        move.l  a0,-(sp)
        lea     legal,a0
        tst.b   (a0,d0.w)
        beq.s   .not
        bsr     net_say_move
        bsr     put_disc
.not:   move.l  (sp)+,a0
        rts

; Whether you may put a disc now: Z set if you may
may_play:
        cmp.w   #S_PLAY,state
        bne.s   .done
        tst.w   moving
        bne.s   .done
        tst.w   wait_t
        bne.s   .done
        bsr     computers_turn
.done:  rts

hide_cursor:
        move.l  d0,-(sp)
        tst.w   show_cur
        beq.s   .done
        clr.w   show_cur
        move.w  cursor,d0
        bsr     mark
.done:  move.l  (sp)+,d0
        rts

key:    tst.w   form
        bne     form_key
        btst    #3,d3                           ; Cmd+Z
        beq.s   .plain
        cmp.w   #KEY_Z,d2
        bne     none
        moveq   #M_BACK,d1
        bra     chosen
.plain: tst.l   d1
        beq.s   .key
        cmp.b   #' ',d1
        beq     .put
        cmp.b   #'1',d1
        blo.s   .letter
        cmp.b   #'4',d1
        bhi.s   .letter
        sub.b   #'1'-M_LEVEL,d1
        and.l   #$FF,d1
        bra     chosen
.letter:
        or.b    #$20,d1                         ; (letters as small ones)
        lea     letters,a0
.find:  move.b  (a0)+,d0
        beq     none
        move.b  (a0)+,d2
        cmp.b   d0,d1
        bne.s   .find
        moveq   #0,d1
        move.b  d2,d1
        bra     chosen
.key:   cmp.w   #KEY_RETURN,d2
        beq.s   .put
        cmp.w   #S_PLAY,state
        bne     none
        move.w  cursor,d0                       ; the arrows: the frame moved, on the board
        move.w  d0,d4
        and.w   #7,d4                           ; D4 its column, D0 its row
        lsr.w   #3,d0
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
        subq.w  #1,d0
.notup: cmp.w   #KEY_DOWN,d2
        bne.s   .notdown
        addq.w  #1,d0
.notdown:
        cmp.w   #8,d4                           ; (−1 is past it too)
        bhs     none
        cmp.w   #8,d0
        bhs     none
        lsl.w   #3,d0
        add.w   d4,d0
        move.w  d0,d4
        move.w  cursor,d0
        bsr     mark
        move.w  d4,cursor
        move.w  d4,d0
        bsr     mark
        move.w  #1,show_cur
        bra     redraw
.put:   cmp.w   #S_OVER,state
        beq     again
        cmp.w   #S_PLAY,state
        bne     none
        move.w  cursor,d0
        tst.w   show_cur
        bne.s   .there
        move.w  #1,show_cur                     ; (first: the frame shown, where it is)
        bsr     mark
        bra     redraw
.there: bsr     may_play
        bne     none
        move.w  cursor,d0
        bsr     play_cell
        bra     redraw

; An item of the menu, or its key or button: D1
chosen: tst.w   form
        beq.s   .formed
        cmp.w   #M_MODE+NET,d1
        beq     none
        bsr     close_form
.formed:
        cmp.w   #M_NEW,d1
        beq     again
        cmp.w   #M_LEAVE,d1
        bne.s   .notleave
        bsr     net_leave
        bsr     restore
        bra     redraw
.notleave:
        cmp.w   #M_WAVE,d1
        bne.s   .notwave
        cmp.w   #NET,mode
        bne     none
        tst.w   net_other
        beq     none
        bsr     net_say_wave
        bsr     sound_wave
        bra     none
.notwave:
        cmp.w   #M_BACK,d1
        bne.s   .notback
        bsr     take_back
        bra     redraw
.notback:
        cmp.w   #M_HINT,d1
        bne.s   .nothint
        cmp.w   #NET,mode
        beq     none
        bsr     may_play
        bne     none
        tst.w   thinking
        bne     none
        moveq   #T_HINT,d0
        bsr     start_thinking
        bra     redraw
.nothint:
        cmp.w   #M_SHOW,d1
        bne.s   .notshow
        eor.w   #1,keep+K_SHOW
        bsr     mark_all
        bra     redraw
.notshow:
        cmp.w   #M_LEVEL,d1
        blo.s   .mode
        sub.w   #M_LEVEL,d1                     ; another level: from its next move on
        move.w  d1,keep+K_LEVEL
        move.w  #1,panel
        bra     redraw
.mode:  sub.w   #M_MODE,d1                      ; who plays: another game
        bmi     none
        cmp.w   #NET,d1
        bne.s   .here
        cmp.w   mode,d1
        beq     none
        bsr     open_form
        bra     redraw
.here:  bsr     net_leave
        move.w  d1,keep+K_MODE
        move.w  d1,mode
        bra     again

; ── Drawn ───────────────────────────────────────────────────────────────────

; All of it when something new is shown (a game, the end); else the cells marked, and the panel if it changed
draw:   moveq   #0,d1                           ; the window's pixels
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,stride
        bsr     ticks
        tst.w   full
        beq.s   .some
        moveq   #0,d1
        moveq   #0,d2
        move.w  #W,d3
        move.w  #H,d4
        bsr     put_sky
        bsr     mark_all
        move.w  #1,panel
.some:  tst.w   panel
        beq.s   .cells
        bsr     draw_panel
.cells: lea     dirty,a3
        moveq   #0,d0
.cell:  tst.b   (a3,d0.w)
        beq.s   .next
        bsr     draw_cell
        clr.b   (a3,d0.w)
.next:  addq.w  #1,d0
        cmp.w   #64,d0
        blo.s   .cell
        tst.w   form
        beq.s   .band
        bsr     draw_form
        bra.s   .drawn
.band:  cmp.w   #NET,mode                       ; nobody there to play with?
        bne.s   .end
        tst.w   net_ready
        bne.s   .end
        bsr     net_band
        bsr     draw_band
        bra.s   .drawn
.end:   cmp.w   #S_OVER,state
        bne.s   .drawn
        bsr     draw_end
.drawn: clr.w   full
        clr.w   panel
        clr.b   changed
        bra     none

; The menu's ticks: who plays, the level, whether it is shown where you can go
ticks:  movem.l d0-d1/a0,-(sp)
        lea     mi_mode,a0
        moveq   #3,d1
        move.w  mode,d0
        bsr.s   .tick
        lea     mi_level,a0
        moveq   #3,d1
        move.w  keep+K_LEVEL,d0
        bsr.s   .tick
        lea     mi_show,a0
        moveq   #0,d1
        move.w  keep+K_SHOW,d0
        eor.w   #1,d0
        bsr.s   .tick
        movem.l (sp)+,d0-d1/a0
        rts
.tick:  and.w   #$FFFF-MENU_CHECKED,(a0)        ; (item D0 of the D1 + 1 at A0)
        tst.w   d0
        bne.s   .not
        or.w    #MENU_CHECKED,(a0)
.not:   addq.l  #6,a0
        subq.w  #1,d0
        dbf     d1,.tick
        rts

; The sky's rectangle D1, D2, D3 × D4 (words) onto the window
put_sky:
        movem.l d0-d5/a0-a3,-(sp)
        move.w  d2,d0
        mulu.w  #W,d0
        and.l   #$FFFF,d1
        add.l   d1,d0
        lea     sky,a0
        add.l   d0,a0
        move.w  d2,d0
        mulu.w  stride+2,d0
        add.l   d1,d0
        move.l  canvas,a1
        add.l   d0,a1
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
        add.w   #W,a0
        add.l   stride,a1
        dbf     d4,.row
        movem.l (sp)+,d0-d5/a0-a3
        rts

; Disc picture D0 at D1, D2 (longs); D3 = 1: only every other pixel of it, to be seen through
put_pic:
        movem.l d0-d6/a0-a2,-(sp)
        mulu.w  #DISC*DISC,d0
        lea     discs,a0
        add.l   d0,a0
        move.w  d2,d0
        mulu.w  stride+2,d0
        add.l   d1,d0
        move.l  canvas,a1
        add.l   d0,a1
        moveq   #DISC-1,d4
.row:   move.l  a1,a2
        moveq   #DISC-1,d5
.dot:   move.b  (a0)+,d6
        beq.s   .none
        tst.w   d3
        beq.s   .put
        move.w  d4,d0
        eor.w   d5,d0
        btst    #0,d0
        bne.s   .none
.put:   move.b  d6,(a2)
.none:  addq.l  #1,a2
        dbf     d5,.dot
        add.l   stride,a1
        dbf     d4,.row
        movem.l (sp)+,d0-d6/a0-a2
        rts

; Cell D0: the sky, its disc as far as it has turned, or whether one may be put there; the marks round it
draw_cell:
        movem.l d0-d7/a0-a2,-(sp)
        move.w  d0,d7                           ; D7 the cell, D5, D6 its place
        moveq   #0,d5
        move.w  d0,d5
        and.w   #7,d5
        mulu.w  #CELL,d5
        add.w   #BOARD_X,d5
        moveq   #0,d6
        move.w  d0,d6
        lsr.w   #3,d6
        mulu.w  #CELL,d6
        add.w   #BOARD_Y,d6
        move.l  d5,d1
        move.l  d6,d2
        moveq   #CELL,d3
        moveq   #CELL,d4
        bsr     put_sky
        lea     shown,a0
        moveq   #0,d0
        move.b  (a0,d7.w),d0
        bmi.s   .empty
        addq.l  #2,d1
        addq.l  #2,d2
        moveq   #0,d3
        bsr     put_pic
        cmp.w   last,d7                         ; the last one put: a line round it
        bne     .cursor
        move.l  #C_LAST,d0
        moveq   #1,d3
        moveq   #CELL-1,d4
        bsr     .frame
        bra     .cursor
.empty: bsr     may_play                        ; empty: yours to put one in?
        bne     .cursor
        lea     legal,a0
        tst.b   (a0,d7.w)
        beq     .cursor
        cmp.w   hint,d7
        bne.s   .nohint
        move.l  #C_GOLD,d0
        moveq   #3,d3
        moveq   #CELL-5,d4
        bsr     .frame
.nohint:
        cmp.w   hover,d7
        bne.s   .dot
        moveq   #P_SUN,d0                       ; under the pointer: seen through
        cmp.w   #SUN,turn
        beq.s   .ghost
        moveq   #P_MOON,d0
.ghost: move.l  d5,d1
        addq.l  #2,d1
        move.l  d6,d2
        addq.l  #2,d2
        moveq   #1,d3
        bsr     put_pic
        bra.s   .cursor
.dot:   tst.w   keep+K_SHOW
        beq.s   .cursor
        move.l  d5,d1
        add.l   #14,d1
        move.l  d6,d2
        add.l   #13,d2
        moveq   #3,d3
        moveq   #5,d4
        move.l  d5,-(sp)
        move.l  #C_SUNDOT,d5
        cmp.w   #SUN,turn
        beq.s   .col
        move.l  #C_MOONDOT,d5
.col:   movem.l d1-d5,-(sp)
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d5
        subq.l  #1,d1
        addq.l  #1,d2
        moveq   #5,d3
        moveq   #3,d4
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
.cursor:
        tst.w   show_cur
        beq.s   .done
        cmp.w   cursor,d7
        bne.s   .done
        move.l  #C_CURSOR,d0
        moveq   #1,d3
        moveq   #CELL-1,d4
        bsr.s   .frame
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
.frame: movem.l d1-d5,-(sp)                     ; (a frame D3 in from its edge, D4 wide, in colour D0)
        move.l  d5,d1
        add.l   d3,d1
        move.l  d6,d2
        add.l   d3,d2
        move.l  d4,d3
        move.l  d0,d5
        rom     ROM_GFXFRAME
        movem.l (sp)+,d1-d5
        rts

; At the right: how many suns and moons, whose they are and whose turn it is; what is going on; the buttons' names
draw_panel:
        movem.l d0-d7/a0-a2,-(sp)
        move.w  #PANEL_X-2,d1                   ; (with the lines round the scores)
        moveq   #SCORE1_Y-2,d2
        move.w  #PANEL_W+4,d3
        move.w  #H-SCORE1_Y+2,d4
        bsr     put_sky
        cmp.w   #S_PLAY,state                   ; (at the end: those lined up so far)
        bne.s   .counted
        bsr     count_discs
.counted:
        move.w  suns,d0
        bsr     so_far
        moveq   #SCORE1_Y,d6
        moveq   #P_SUN,d1
        moveq   #SUN,d5
        bsr     draw_score
        move.w  moons,d0
        bsr     so_far
        moveq   #SCORE2_Y,d6
        moveq   #P_MOON,d1
        moveq   #MOON,d5
        bsr     draw_score
        bsr     say                             ; → A0, what is going on
        move.l  #SAY_Y,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        bsr     in_panel
        cmp.w   #TWO,mode                       ; "Won 3, lost 1" at this level, or against the other
        beq     .buttons
        lea     line_buf,a1
        lea     txt_won,a0
        bsr     append
        bsr     tally
        move.l  a0,a2
        moveq   #0,d0
        move.w  (a2)+,d0
        bsr     put_num
        lea     txt_lost,a0
        bsr     append
        move.w  (a2)+,d0
        bsr     put_num
        tst.w   (a2)
        beq.s   .record
        lea     txt_even,a0
        bsr     append
        move.w  (a2),d0
        bsr     put_num
.record:
        lea     line_buf,a0
        move.l  #SAY_Y+18,d2
        move.l  #C_DIM,d3
        moveq   #0,d4
        bsr     in_panel
.buttons:
        lea     buttons,a2
        cmp.w   #NET,mode
        bne.s   .names
        lea     net_buttons,a2
.names: move.l  #BUTTON_Y+4,d2
.button:
        move.l  (a2)+,d0
        beq.s   .done
        move.l  d0,a0
        move.l  #C_WHITE,d3
        moveq   #0,d4
        bsr     in_panel
        add.l   #BUTTON_STEP,d2
        bra.s   .button
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; D0 discs → those of them lined up so far, at the end
so_far: cmp.w   #S_COUNT,state
        bne.s   .done
        tst.w   counted
        beq.s   .done
        move.w  counted,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        bls.s   .done
        move.w  d1,d0
.done:  rts

; The text A0 in the panel's middle at y D2, in colour D3, style D4
in_panel:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  a0,-(sp)
        move.l  d4,d1
        movem.l d2-d4,-(sp)
        rom     ROM_GFXTEXTW
        movem.l (sp)+,d2-d4
        move.l  (sp)+,a0
        move.l  #PANEL_W,d1
        sub.l   d0,d1
        asr.l   #1,d1
        add.l   #PANEL_X,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a1
        rts

; A score's glass at y D6: picture D1, D0 of them, whose D5 is (SUN, MOON), and a line round it when it is
; their turn
draw_score:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d0,d7
        move.w  d1,d0
        move.l  #PANEL_X+8,d1
        moveq   #0,d2
        move.w  d6,d2
        add.l   #12,d2
        moveq   #0,d3
        bsr     put_pic
        moveq   #0,d0                           ; how many: two digits, or one
        move.w  d7,d0
        divu.w  #10,d0
        move.l  #PANEL_X+44,d1
        subq.l  #4,d2
        lea     digits,a1
        cmp.w   #SUN,d5
        beq.s   .gold
        lea     digits+(DIGIT_W*DIGIT_H*10),a1
.gold:  tst.w   d0
        beq.s   .ones
        bsr.s   .digit
        add.l   #DIGIT_W,d1
.ones:  swap    d0
        bsr.s   .digit
        bsr     name_of                         ; → A0, who has them
        move.l  #PANEL_X+45,d1
        add.l   #20,d2
        move.l  #C_GOLD,d3
        cmp.w   #SUN,d5
        beq.s   .name
        move.l  #C_SILVER,d3
.name:  moveq   #0,d4
        movem.l d1-d6,-(sp)
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d6
        cmp.w   #S_PLAY,state
        bne.s   .done
        cmp.w   turn,d5
        bne.s   .done
        move.l  d3,d5                           ; its turn
        move.l  #PANEL_X-2,d1
        moveq   #0,d2
        move.w  d6,d2
        subq.l  #2,d2
        move.l  #PANEL_W+4,d3
        moveq   #SCORE_H+4,d4
        rom     ROM_GFXFRAME
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
.digit: movem.l d0-d4/a0,-(sp)                  ; (digit D0 of A1's at D1, D2)
        mulu.w  #DIGIT_W*DIGIT_H,d0
        lea     (a1,d0.l),a0
        moveq   #DIGIT_W,d3
        moveq   #DIGIT_H,d4
        move.l  a1,-(sp)
        rom     ROM_GFXPICTURE
        move.l  (sp)+,a1
        movem.l (sp)+,d0-d4/a0
        rts

; → A0: the name of who plays D5 (SUN, MOON): You, the computer's level, or Suns, Moons
name_of:
        move.l  d0,-(sp)
        move.w  mode,d0
        cmp.w   #TWO,d0
        beq.s   .two
        blo.s   .one
        lea     txt_you,a0                      ; over the net: you, or what the other is called
        cmp.w   net_side,d5
        beq.s   .done
        lea     net_name,a0
        bra.s   .done
.one:   lea     txt_you,a0
        addq.w  #1,d0
        cmp.w   d5,d0
        beq.s   .done
        move.w  keep+K_LEVEL,d0
        lsl.w   #2,d0
        lea     level_names,a0
        move.l  (a0,d0.w),a0
        bra.s   .done
.two:   lea     txt_suns,a0
        cmp.w   #SUN,d5
        beq.s   .done
        lea     txt_moons,a0
.done:  move.l  (sp)+,d0
        rts

; → A0: what is going on, in a few words
say:    movem.l d0/d5/a1,-(sp)
        cmp.w   #S_PLAY,state
        beq.s   .play
        lea     txt_blank,a0
        bra     .done
.play:  lea     txt_blank,a0
        tst.w   moving
        bne     .done
        cmp.w   #NET,mode
        bne.s   .pass
        tst.w   net_ready
        beq     .done
        tst.w   net_waved
        beq.s   .pass
        lea     line_buf+40,a1                  ; "Bo waves"
        lea     net_name,a0
        bsr     append
        lea     txt_n_waves,a0
        bsr     append
        lea     line_buf+40,a0
        bra     .done
.pass:  tst.w   passed
        beq.s   .turn
        lea     line_buf+40,a1                  ; "No move for You"
        lea     txt_nomove,a0
        bsr     append
        move.w  passed,d5
        bsr     name_of
        bsr     append
        lea     line_buf+40,a0
        bra.s   .done
.turn:  lea     txt_hinting,a0
        cmp.w   #T_HINT,thinking
        beq.s   .done
        lea     txt_theirturn,a0
        cmp.w   #NET,mode
        beq.s   .whose
        lea     txt_thinking,a0
.whose: bsr     computers_turn
        bne.s   .done
        lea     txt_yourturn,a0
        cmp.w   #TWO,mode
        bne.s   .done
        lea     txt_sunsturn,a0
        cmp.w   #SUN,turn
        beq.s   .done
        lea     txt_moonsturn,a0
.done:  movem.l (sp)+,d0/d5/a1
        rts

; The end, over the board's middle: who won, how to play again
draw_end:
        movem.l d0/d5/a0-a1,-(sp)
        move.w  suns,d0
        cmp.w   moons,d0
        beq.s   .even
        cmp.w   #TWO,mode
        beq.s   .two
        lea     txt_youwin,a0
        tst.w   outcome
        beq.s   .said
        lea     txt_youlose,a0
        cmp.w   #NET,mode
        bne.s   .said
        lea     line_buf,a1                     ; "Bo wins"
        lea     net_name,a0
        bsr     append
        lea     txt_wins,a0
        bsr     append
        lea     line_buf,a0
        bra.s   .said
.two:   lea     txt_sunswin,a0
        cmp.w   moons,d0
        bhi.s   .said
        lea     txt_moonswin,a0
        bra.s   .said
.even:  lea     txt_drawn,a0
.said:  lea     txt_again,a1
        cmp.w   #NET,mode
        bne.s   .band
        move.l  a0,-(sp)
        bsr     net_again
        move.l  (sp)+,a0
.band:  bsr.s   draw_band
        movem.l (sp)+,d0/d5/a0-a1
        rts

; A band over the board's middle: A0, and under it A1
draw_band:
        movem.l d0-d5/a0,-(sp)
        move.l  a0,-(sp)
        moveq   #BOARD_X+20,d1
        moveq   #BOARD_Y+96,d2
        move.l  #BOARD_W-40,d3
        moveq   #48,d4
        moveq   #C_BAND,d5
        rom     ROM_GFXFILL
        moveq   #BOARD_X+20,d1
        moveq   #BOARD_Y+96,d2
        move.l  #BOARD_W-40,d3
        moveq   #48,d4
        moveq   #C_BANDEDGE,d5
        rom     ROM_GFXFRAME
        move.l  (sp)+,a0
        moveq   #BOARD_Y+107,d2
        move.l  #C_GOLD,d3
        moveq   #STYLE_BOLD,d4
        bsr.s   on_board
        move.l  a1,a0
        move.l  #BOARD_Y+124,d2
        move.l  #C_DIM,d3
        moveq   #0,d4
        bsr.s   on_board
        movem.l (sp)+,d0-d5/a0
        rts

; The text A0 in the board's middle at y D2, in colour D3, style D4
on_board:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  a0,-(sp)
        move.l  d4,d1
        movem.l d2-d4,-(sp)
        rom     ROM_GFXTEXTW
        movem.l (sp)+,d2-d4
        move.l  (sp)+,a0
        move.l  #BOARD_W,d1
        sub.l   d0,d1
        asr.l   #1,d1
        add.l   #BOARD_X,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a1
        rts

; ── Sounds ──────────────────────────────────────────────────────────────────

sound_put:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #62<<16,d2
        moveq   #16,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

; A disc begins to turn: a note, higher for each of a move's
sound_turn:
        movem.l d0-d3/a0,-(sp)
        move.w  flip_n,d0
        cmp.w   #11,d0
        bls.s   .note
        moveq   #11,d0
.note:  addq.w  #1,flip_n
        lea     scale,a0
        moveq   #0,d2
        move.b  (a0,d0.w),d2
        swap    d2
        and.w   #3,d0
        add.w   #27,d0
        moveq   #WAVE_SINE,d1
        moveq   #13,d3
        bsr     blip
        move.l  #350<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_count:
        movem.l d0-d3/a0,-(sp)
        moveq   #0,d2
        move.w  counted,d2
        lsr.w   #1,d2
        add.w   #60,d2
        swap    d2
        moveq   #30,d0
        moveq   #WAVE_TRIANGLE,d1
        moveq   #11,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_back:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #55<<16,d2
        moveq   #12,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_hint:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_SINE,d1
        move.l  #91<<16,d2
        moveq   #12,d3
        bsr     blip
        move.l  #300<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_wave:
        lea     chord_wave,a0
        bra.s   chord
sound_pass:
        lea     chord_pass,a0
        bra.s   chord
sound_won:
        lea     chord_won,a0
        bra.s   chord
sound_lost:
        lea     chord_lost,a0

; The four notes at A0 together, long (A0 changed)
chord:  movem.l d0-d3/a0-a1,-(sp)
        move.l  a0,a1
        moveq   #27,d0
.note:  moveq   #0,d2
        move.b  (a1)+,d2
        swap    d2
        moveq   #WAVE_SINE,d1
        moveq   #17,d3
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)
        addq.l  #1,d0
        cmp.w   #31,d0
        blo.s   .note
        movem.l (sp)+,d0-d3/a0-a1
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

; The text A0 at A1 (its 0 too), A1 left at that 0
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

        include "eclipse_net.i"

        data

ways:   dc.w    -11,-10,-9,-1,1,9,10,11         ; from a place to those round it

; The computer's levels: how many moves it looks ahead, from how many empty places it looks to the end, how
; much chance there is in what it thinks a move worth (at least 1), 0
levels: dc.w    1,0,60,0
        dc.w    2,4,16,0
        dc.w    4,8,4,0
        dc.w    6,10,4,0

; The places in the order they are tried: the best first, most often (alpha and beta cut the more)
order:  dc.b    11,18,81,88                     ; the corners …
        dc.b    13,16,31,38,61,68,83,86         ; … the edges …
        dc.b    14,15,41,48,51,58,84,85
        dc.b    33,36,63,66,34,35,43,46,53,56,64,65 ; … the middle …
        dc.b    24,25,42,47,52,57,74,75,23,26,32,37,62,67,73,76
        dc.b    12,17,21,28,71,78,82,87         ; … and those beside the corners last
        dc.b    22,27,72,77

; What a disc is worth where it is: from place 11 on, the border's 0
weights:
        dc.b    100,-20,10,5,5,10,-20,100,0,0
        dc.b    -20,-50,-2,-2,-2,-2,-50,-20,0,0
        dc.b    10,-2,1,1,1,1,-2,10,0,0
        dc.b    5,-2,1,0,0,1,-2,5,0,0
        dc.b    5,-2,1,0,0,1,-2,5,0,0
        dc.b    10,-2,1,1,1,1,-2,10,0,0
        dc.b    -20,-50,-2,-2,-2,-2,-50,-20,0,0
        dc.b    100,-20,10,5,5,10,-20,100
        even
corners:
        dc.w    11,12,21,22, 18,17,28,27, 81,82,71,72, 88,87,78,77

scale:  dc.b    72,74,76,79,81,84,86,88,91,93,96,98
chord_wave:
        dc.b    76,81,88,93
chord_pass:
        dc.b    52,55,59,64
chord_won:
        dc.b    72,76,79,84
chord_lost:
        dc.b    57,60,64,69
letters:
        dc.b    'n',M_NEW,'u',M_BACK,'h',M_HINT,'m',M_SHOW,'w',M_WAVE,0
        even

button_items:
        dc.b    M_NEW,M_BACK,M_HINT,M_LEAVE,M_WAVE,M_NEW
net_buttons:
        dc.l    txt_b_leave,txt_b_wave,txt_b_again,0
buttons:
        dc.l    txt_b_new,txt_b_back,txt_b_hint,0
level_names:
        dc.l    txt_cadet,txt_pilot,txt_captain,txt_admiral

menu:   dc.l    txt_menu
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_BACK
        dc.l    txt_m_back
        dc.w    M_HINT
        dc.l    txt_m_hint
        dc.w    0
        dc.l    0
mi_mode:
        dc.w    M_MODE
        dc.l    txt_m_sun
        dc.w    M_MODE+1
        dc.l    txt_m_moon
        dc.w    M_MODE+2
        dc.l    txt_m_two
        dc.w    M_MODE+3
        dc.l    txt_m_net
        dc.w    0
        dc.l    0
mi_level:
        dc.w    M_LEVEL
        dc.l    txt_m_cadet
        dc.w    M_LEVEL+1
        dc.l    txt_m_pilot
        dc.w    M_LEVEL+2
        dc.l    txt_m_captain
        dc.w    M_LEVEL+3
        dc.l    txt_m_admiral
        dc.w    0
        dc.l    0
mi_show:
        dc.w    M_SHOW
        dc.l    txt_m_show
        dc.w    -1

title:          dc.b    "Eclipse",0
txt_menu:       dc.b    "Game",0
txt_m_new:      dc.b    "New Game",9,"N",0
txt_m_back:     dc.b    "Take Back",9,"Cmd+Z",0
txt_m_hint:     dc.b    "Hint",9,"H",0
txt_m_sun:      dc.b    "Play the Suns",0
txt_m_moon:     dc.b    "Play the Moons",0
txt_m_two:      dc.b    "Two Players",0
txt_m_net:      dc.b    "Over the Net...",0
txt_m_cadet:    dc.b    "Cadet",9,"1",0
txt_m_pilot:    dc.b    "Pilot",9,"2",0
txt_m_captain:  dc.b    "Captain",9,"3",0
txt_m_admiral:  dc.b    "Admiral",9,"4",0
txt_m_show:     dc.b    "Show Where You Can Go",9,"M",0
txt_b_new:      dc.b    "New Game",0
txt_b_back:     dc.b    "Take Back",0
txt_b_hint:     dc.b    "Hint",0
txt_b_leave:    dc.b    "Leave",0
txt_b_wave:     dc.b    "Wave",0
txt_b_again:    dc.b    "Play Again",0
txt_cadet:      dc.b    "Cadet",0
txt_pilot:      dc.b    "Pilot",0
txt_captain:    dc.b    "Captain",0
txt_admiral:    dc.b    "Admiral",0
txt_you:        dc.b    "You",0
txt_suns:       dc.b    "Suns",0
txt_moons:      dc.b    "Moons",0
txt_yourturn:   dc.b    "Your turn",0
txt_theirturn:  dc.b    "Their turn",0
txt_sunsturn:   dc.b    "The suns' turn",0
txt_moonsturn:  dc.b    "The moons' turn",0
txt_thinking:   dc.b    "Thinking...",0
txt_hinting:    dc.b    "Let me see...",0
txt_nomove:     dc.b    "No move for ",0
txt_won:        dc.b    "Won ",0
txt_lost:       dc.b    ", lost ",0
txt_even:       dc.b    ", even ",0
txt_youwin:     dc.b    "You win!",0
txt_youlose:    dc.b    "The computer wins",0
txt_wins:       dc.b    " wins",0
txt_sunswin:    dc.b    "The suns win!",0
txt_moonswin:   dc.b    "The moons win!",0
txt_drawn:      dc.b    "As many of each",0
txt_again:      dc.b    "A click or N: play again",0
txt_blank:      dc.b    0
        even
icon_pic:       incbin  "eclipse_icon.bin"      ; (make_eclipse.py draws them)
sky:            incbin  "eclipse_sky.bin"
discs:          incbin  "eclipse_discs.bin"
digits:         incbin  "eclipse_digits.bin"

        bss

K_LEVEL         equ     4                       ; in the keep block, after "ECLP": the level …
K_MODE          equ     6                       ; … who plays …
K_SHOW          equ     8                       ; … whether it is shown where you can go …
K_TURN          equ     10                      ; … the game going on: whose turn …
K_LAST          equ     12                      ; … the last cell a disc was put in …
K_PLAYING       equ     14                      ; … 1 while it goes on …
K_WON           equ     16                      ; … what was won, lost and even at each level (words) …
K_BOARD         equ     40                      ; … the board (100) …
K_NAME          equ     140                     ; … and for the net: your name …
K_ROOM          equ     154                     ; … the room …
K_SERVER        equ     172                     ; … and the server
K_SIZE          equ     216

keep:           ds.b    APP_KEEPSIZE
seed:           ds.l    1
canvas:         ds.l    1                       ; the window's pixels …
stride:         ds.l    1                       ; … and its bytes a line
main_sp:        ds.l    1                       ; the stack while the computer thinks on its own …
think_sp:       ds.l    1                       ; … and its own while it does not
bd:             ds.b    100                     ; the board, with a border: 0 empty, SUN, MOON
sb:             ds.b    100                     ; … and the one it thinks on
state:          ds.w    1
mode:           ds.w    1                       ; who plays: K_MODE, or NET over the net
turn:           ds.w    1                       ; SUN or MOON
last:           ds.w    1                       ; the cell the last disc was put in, −1 none
hint:           ds.w    1                       ; the cell hinted at, −1 none
hover:          ds.w    1                       ; the cell under the pointer, −1 none
cursor:         ds.w    1                       ; the keyboard's frame: its cell …
show_cur:       ds.w    1                       ; … shown
nlegal:         ds.w    1                       ; how many places there are to put one in
moving:         ds.w    1                       ; a disc put, the others turning
turning:        ds.w    1                       ; (some turned in this frame)
turn_t:         ds.w    1
flip_n:         ds.w    1                       ; how many have begun to
wait_t:         ds.w    1                       ; frames before it goes on
passed:         ds.w    1                       ; who had to pass, 0 nobody
suns:           ds.w    1
moons:          ds.w    1
counted:        ds.w    1                       ; the end: how many lined up of each, and one; 0 not begun
outcome:        ds.w    1                       ; … 0 you won, 2 lost, 4 even
thinking:       ds.w    1                       ; T_MOVE, T_HINT, 0 not
think_t:        ds.w    1                       ; for how many frames
think_done:     ds.w    1
think_me:       ds.w    1                       ; for whom
think_level:    ds.w    1
think_noise:    ds.w    1
think_to:       ds.w    1                       ; how many moves ahead
best_move:      ds.w    1                       ; (a place)
nodes:          ds.w    1                       ; positions to look at in a frame …
budget:         ds.w    1                       ; … and left of them in this one
hist_n:         ds.w    1                       ; the moves to take back
full:           ds.w    1                       ; 1: all of it drawn the next time …
panel:          ds.w    1                       ; … the panel …
changed:        ds.w    1                       ; … a cell marked
legal:          ds.b    64                      ; each cell: whether a disc may be put there …
shown:          ds.b    64                      ; … the picture shown, −1 none …
goal:           ds.b    64                      ; … the one it turns to …
delay:          ds.b    64                      ; … after so many frames …
dirty:          ds.b    64                      ; … to be drawn again
tries:          ds.b    60                      ; the places in the order they are tried in
turned:         ds.l    24                      ; the discs a move turns
undo:           ds.l    1024                    ; … and those of the moves thought of
num_buf:        ds.b    16
line_buf:       ds.b    80
hist:           ds.b    HIST_SIZE*HIST_MAX
                even
think_stack:    ds.b    STACK
