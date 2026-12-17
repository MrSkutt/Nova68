; Comet Trail: a comet steered through space gathering stars, its trail longer with each; a game, an
; app (see the manual's Apps).
;
; The arrows steer the comet (a turn or two may be pressed ahead of it); it must meet neither the
; field's edge, nor a rock, nor its own trail. Each star makes the trail longer; now and then a
; golden one comes for a few seconds, worth five. Ten stars and a wormhole opens: into it, the
; comet goes on to the next level, faster, among other rocks, and another comet comes with it.
; Eight levels, then again; three comets. P pauses (as does another window in front), N or Return
; after the end starts again. The best score is kept with the window.
;
; It draws only what changed (as a window keeps what its app drew): the cells marked (dirty) as
; the comet moves, all of it when something new is shown.
;
; Build:  rmac -p -m68040 -i../../../sdk -o comettrail.app comettrail.s

        include "nova68.i"

CELL            equ     12                      ; the field: cells this wide and high …
COLS            equ     30
ROWS            equ     20
CELLS           equ     (COLS*ROWS)
FIELD_X         equ     12
FIELD_Y         equ     24
FIELD_W         equ     (COLS*CELL)             ; 360
FIELD_H         equ     (ROWS*CELL)             ; 240
W               equ     (FIELD_X+FIELD_W+12)
H               equ     (FIELD_Y+FIELD_H+10)
RING            equ     1024                    ; the comet's cells: a ring (a power of two)
START_LEN       equ     4
GROW            equ     2                       ; cells a star adds
STARS           equ     10                      ; stars a level
LEVELS          equ     8                       ; (a power of two)
LIVES           equ     3
MAX_LIVES       equ     5
GOLD_TIME       equ     360                     ; frames a golden star stays …
GOLD_BLINK      equ     120                     ; … blinking at its end
ENTER_STEP      equ     3                       ; frames a cell goes into the wormhole

G_ROCK          equ     1                       ; what a cell holds
G_STAR          equ     2
G_GOLD          equ     3
G_HOLE          equ     4
G_COMET         equ     5

S_READY         equ     0                       ; waiting for an arrow
S_MOVING        equ     1
S_PAUSED        equ     2
S_CRASHED       equ     3                       ; it met something: another soon
S_ENTERING      equ     4                       ; into the wormhole
S_OVER          equ     5

; The colour cube's numbers (76 + r·30 + g·5 + b, worked out: rmac reads + and * left to right)
C_WHITE         equ     255                     ; (white in every look)
C_SPACE         equ     76
C_FIELD         equ     77
C_FRAME         equ     119
C_STARDIM       equ     149
C_DIMTEXT       equ     155
C_STARARM       equ     253
C_GOLD          equ     246
C_GOLDLIGHT     equ     253
C_ROCK          equ     147
C_ROCKLIGHT     equ     183
C_ROCKDARK      equ     112
C_HEAD          equ     254
C_TRAIL         equ     201
C_BAND          equ     83

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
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
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   move.w  #1,full
        tst.l   d1
        bne.s   .kept
        clr.l   keep                            ; (no file)
        clr.l   keep+K_BEST
.kept:  move.l  SYS+SYS_FRAME_COUNT,seed
        clr.l   HOST+HOST_ARG0                  ; (the time only)
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        eor.l   d0,seed
        or.l    #1,seed
        bsr     new_game
        bra     none

; ── The game ────────────────────────────────────────────────────────────────

new_game:
        clr.l   score
        move.w  #LIVES,lives
        clr.w   level
        clr.w   new_best
        clr.w   len
        bra     start_level

; The level's rocks laid out, the comet at its start, a star; waiting for an arrow
start_level:
        movem.l d0-d7/a0-a1,-(sp)
        lea     grid,a0
        move.w  #CELLS-1,d0
.clear: clr.b   (a0)+
        dbf     d0,.clear
        clr.w   len
        lea     grid,a0
        bsr     level_data                      ; → A1
        moveq   #0,d7
        move.b  3(a1),d7
        addq.l  #4,a1
        bra.s   .next
.rock:  moveq   #0,d1                           ; x, y, width, height
        move.b  (a1)+,d1
        moveq   #0,d2
        move.b  (a1)+,d2
        moveq   #0,d3
        move.b  (a1)+,d3
        moveq   #0,d4
        move.b  (a1)+,d4
        subq.w  #1,d4
.row:   move.w  d2,d5
        mulu.w  #COLS,d5
        add.w   d1,d5
        move.w  d3,d6
        subq.w  #1,d6
.col:   move.b  #G_ROCK,(a0,d5.w)
        addq.w  #1,d5
        dbf     d6,.col
        addq.w  #1,d2
        dbf     d4,.row
.next:  dbf     d7,.rock
        clr.w   got
        clr.w   gold_t
        move.w  #-1,star_cell
        move.w  #-1,gold_cell
        move.w  #-1,hole_cell
        move.w  level,d0                        ; faster each level
        cmp.w   #15,d0
        bls.s   .speed
        moveq   #15,d0
.speed: lea     speeds,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        move.w  d1,speed
        bsr     reset_comet
        bsr     spawn_star
        move.w  #S_READY,state
        move.w  #1,full
        movem.l (sp)+,d0-d7/a0-a1
        rts

; → A1: the level's data (its start: x, y, way; its rocks: how many, then x, y, width, height each)
level_data:
        movem.l d0-d1,-(sp)
        lea     levels,a1
        move.w  level,d0
        and.w   #LEVELS-1,d0
        bra.s   .count
.skip:  moveq   #0,d1
        move.b  3(a1),d1
        lsl.w   #2,d1
        addq.w  #4,d1
        add.w   d1,a1
.count: dbf     d0,.skip
        movem.l (sp)+,d0-d1
        rts

; The comet at the level's start again, START_LEN cells long; a star, a golden one or the wormhole
; it was laid over found another place
reset_comet:
        movem.l d0-d3/a0-a1,-(sp)
        lea     grid,a0
        move.w  len,d1                          ; where it was: empty
        subq.w  #1,d1
        bmi.s   .lay
.clear: bsr     seg_cell
        cmp.b   #G_COMET,(a0,d0.w)
        bne.s   .kept
        clr.b   (a0,d0.w)
.kept:  dbf     d1,.clear
.lay:   bsr     level_data
        moveq   #0,d0                           ; its head
        move.b  1(a1),d0
        mulu.w  #COLS,d0
        moveq   #0,d1
        move.b  (a1),d1
        add.w   d1,d0
        moveq   #0,d2                           ; its way
        move.b  2(a1),d2
        move.w  d2,dir
        add.w   d2,d2
        lea     deltas,a1
        move.w  (a1,d2.w),d2
        clr.w   qn
        clr.w   grow
        clr.w   move_t
        move.w  #START_LEN,len
        move.w  #START_LEN-1,head
        lea     body,a1
        moveq   #START_LEN-1,d1                 ; its cells, from the head back
.put:   move.w  d1,d3
        add.w   d3,d3
        move.w  d0,(a1,d3.w)
        move.b  #G_COMET,(a0,d0.w)
        sub.w   d2,d0
        dbf     d1,.put
        move.w  star_cell,d0
        bmi.s   .gold
        cmp.b   #G_STAR,(a0,d0.w)
        beq.s   .gold
        bsr     spawn_star
.gold:  move.w  gold_cell,d0
        bmi.s   .hole
        cmp.b   #G_GOLD,(a0,d0.w)
        beq.s   .hole
        move.w  #-1,gold_cell
        clr.w   gold_t
.hole:  move.w  hole_cell,d0
        bmi.s   .done
        cmp.b   #G_HOLE,(a0,d0.w)
        beq.s   .done
        bsr     spawn_hole
.done:  move.w  #1,full
        movem.l (sp)+,d0-d3/a0-a1
        rts

; → D0: the cell of the comet D1 cells from its head
seg_cell:
        move.l  a0,-(sp)
        move.w  head,d0
        sub.w   d1,d0
        and.w   #RING-1,d0
        add.w   d0,d0
        lea     body,a0
        move.w  (a0,d0.w),d0
        and.l   #$FFFF,d0
        move.l  (sp)+,a0
        rts

; → D1: how far cell D0 is from the comet's head, or −1 (N set) if it is not the comet's
comet_dist:
        movem.l d2-d3/a0,-(sp)
        lea     body,a0
        move.w  head,d2
        moveq   #0,d1
.scan:  cmp.w   len,d1
        bhs.s   .none
        move.w  d2,d3
        sub.w   d1,d3
        and.w   #RING-1,d3
        add.w   d3,d3
        cmp.w   (a0,d3.w),d0
        beq.s   .found
        addq.w  #1,d1
        bra.s   .scan
.none:  moveq   #-1,d1
.found: movem.l (sp)+,d2-d3/a0
        tst.l   d1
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

; D1 (G_…) put in a free cell found at random → D0 that cell, or −1 (N set) if none is free
spawn:  movem.l d2/a0,-(sp)
        bsr     random
        and.l   #$FFFF,d0
        divu.w  #CELLS,d0
        clr.w   d0
        swap    d0
        lea     grid,a0
        move.w  #CELLS-1,d2
.try:   tst.b   (a0,d0.w)
        beq.s   .free
        addq.w  #1,d0
        cmp.w   #CELLS,d0
        blo.s   .on
        moveq   #0,d0
.on:    dbf     d2,.try
        moveq   #-1,d0
        bra.s   .done
.free:  move.b  d1,(a0,d0.w)
        bsr     mark
.done:  movem.l (sp)+,d2/a0
        tst.l   d0
        rts

spawn_star:
        movem.l d0-d1,-(sp)
        moveq   #G_STAR,d1
        bsr     spawn
        move.w  d0,star_cell
        movem.l (sp)+,d0-d1
        rts

spawn_gold:
        movem.l d0-d1,-(sp)
        moveq   #G_GOLD,d1
        bsr     spawn
        move.w  d0,gold_cell
        bmi.s   .done
        move.w  #GOLD_TIME,gold_t
        bsr     sound_gold_comes
.done:  movem.l (sp)+,d0-d1
        rts

spawn_hole:
        movem.l d0-d1,-(sp)
        moveq   #G_HOLE,d1
        bsr     spawn
        move.w  d0,hole_cell
        bsr     sound_hole
        movem.l (sp)+,d0-d1
        rts

; Cell D0 to be drawn again
mark:   move.l  a0,-(sp)
        lea     dirty,a0
        st      (a0,d0.w)
        st      changed
        move.l  (sp)+,a0
        rts

; The comet's cells whose look changes as it moves: near its head (their colours), near its end
; (narrower)
mark_comet:
        movem.l d0-d1,-(sp)
        moveq   #0,d1
.near:  cmp.w   len,d1
        bhs.s   .far
        bsr     seg_cell
        bsr     mark
        addq.w  #1,d1
        cmp.w   #7,d1
        blo.s   .near
.far:   move.w  len,d1
        subq.w  #4,d1
        bpl.s   .end
        moveq   #0,d1
.end:   cmp.w   len,d1
        bhs.s   .done
        bsr     seg_cell
        bsr     mark
        addq.w  #1,d1
        bra.s   .end
.done:  movem.l (sp)+,d0-d1
        rts

; → D0: the cell at the comet's end
tail_cell:
        move.l  d1,-(sp)
        move.w  len,d1
        subq.w  #1,d1
        bsr     seg_cell
        move.l  (sp)+,d1
        rts

; A cell on: the turn pressed first taken; its end follows (unless it grows); what it meets: a
; star eaten, the wormhole entered, the edge, a rock or its trail the end of it
step:   movem.l d0-d4/a0-a1,-(sp)
        tst.w   qn
        beq.s   .way
        move.w  queue,dir
        move.w  queue+2,queue
        subq.w  #1,qn
.way:   moveq   #0,d1                           ; the cell ahead
        move.w  head,d1
        add.w   d1,d1
        lea     body,a0
        move.w  (a0,d1.w),d1
        divu.w  #COLS,d1                        ; D1 its row, D2 its column
        move.l  d1,d2
        swap    d2
        move.w  dir,d3
        add.w   d3,d3
        lea     dxs,a1
        add.w   (a1,d3.w),d2
        lea     dys,a1
        add.w   (a1,d3.w),d1
        cmp.w   #COLS,d2                        ; (off the field: −1 is above COLS too)
        bhs     .crash
        cmp.w   #ROWS,d1
        bhs     .crash
        mulu.w  #COLS,d1
        add.w   d2,d1                           ; D1 the cell ahead
        tst.w   grow                            ; the end follows, or stays as it grows
        beq.s   .follow
        subq.w  #1,grow
        addq.w  #1,len
        bra.s   .ahead
.follow:
        bsr     tail_cell
        lea     grid,a0
        clr.b   (a0,d0.w)
        bsr     mark
.ahead: lea     grid,a0
        move.b  (a0,d1.w),d4                    ; what is there
        cmp.b   #G_ROCK,d4
        beq.s   .crash
        cmp.b   #G_COMET,d4
        beq.s   .crash
        move.w  head,d0                         ; the head there
        addq.w  #1,d0
        and.w   #RING-1,d0
        move.w  d0,head
        add.w   d0,d0
        lea     body,a1
        move.w  d1,(a1,d0.w)
        cmp.b   #G_HOLE,d4
        beq.s   .hole
        move.b  #G_COMET,(a0,d1.w)
        cmp.b   #G_STAR,d4
        bne.s   .notstar
        bsr     eat_star
        bra.s   .moved
.notstar:
        cmp.b   #G_GOLD,d4
        bne.s   .moved
        bsr     eat_gold
.moved: bsr     mark_comet
        bra.s   .done
.hole:  move.w  #S_ENTERING,state               ; (the wormhole stays: the comet goes into it)
        clr.w   move_t
        bsr     mark_comet
        bsr     sound_enter
        bra.s   .done
.crash: move.w  #S_CRASHED,state
        move.w  #70,timer
        moveq   #0,d1
        bsr     seg_cell
        bsr     mark
        bsr     sound_crash
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; A star eaten: its points, the trail longer; the tenth opens the wormhole, else another star (and
; now and then a golden one)
eat_star:
        movem.l d0-d1,-(sp)
        moveq   #10,d1
        bsr     level_points
        addq.w  #GROW,grow
        addq.w  #1,got
        move.w  #-1,star_cell
        bsr     sound_star
        cmp.w   #STARS,got
        blo.s   .more
        bsr     spawn_hole
        bra.s   .done
.more:  bsr     spawn_star
        tst.w   gold_t
        bne.s   .done
        bsr     random
        and.w   #3,d0
        bne.s   .done
        bsr     spawn_gold
.done:  movem.l (sp)+,d0-d1
        rts

eat_gold:
        move.l  d1,-(sp)
        moveq   #50,d1
        bsr     level_points
        addq.w  #1,grow
        clr.w   gold_t
        move.w  #-1,gold_cell
        bsr     sound_gold
        move.l  (sp)+,d1
        rts

; D1 points times the level
level_points:
        movem.l d0-d1,-(sp)
        move.w  level,d0
        addq.w  #1,d0
        mulu.w  d0,d1
        add.l   d1,score
        movem.l (sp)+,d0-d1
        rts

; A cell of the comet into the wormhole; the last of it through: the next level, another comet
enter_step:
        movem.l d0-d1/a0,-(sp)
        cmp.w   #1,len
        bls.s   .through
        bsr     tail_cell
        lea     grid,a0
        clr.b   (a0,d0.w)
        bsr     mark
        subq.w  #1,len
        bsr     mark_comet
        bra.s   .done
.through:
        moveq   #100,d1                         ; a bonus, another comet
        bsr     level_points
        cmp.w   #MAX_LIVES,lives
        bhs.s   .next
        addq.w  #1,lives
.next:  addq.w  #1,level
        bsr     start_level
        bsr     sound_level
.done:  movem.l (sp)+,d0-d1/a0
        rts

; After a crash: the comet at the start again, or the end
crashed:
        subq.w  #1,lives
        beq.s   .over
        bsr     reset_comet
        move.w  #S_READY,state
        rts
.over:  move.w  #S_OVER,state
        move.l  score,d0
        cmp.l   keep+K_BEST,d0
        bls.s   .sound
        move.l  d0,keep+K_BEST
        move.w  #1,new_best
.sound: bra     sound_over

; Each frame's changes that are not the comet's, while it moves (anim: what is drawn the same,
; whatever is drawn again, while it waits): the star twinkles, the golden one goes (blinking at its
; end), the wormhole turns
animate:
        movem.l d0/a0,-(sp)
        addq.w  #1,anim
        move.w  anim,d0
        and.w   #15,d0
        bne.s   .gold
        move.w  star_cell,d0
        bmi.s   .gold
        bsr     mark
.gold:  tst.w   gold_t
        beq.s   .hole
        subq.w  #1,gold_t
        bne.s   .blink
        move.w  gold_cell,d0                    ; gone
        lea     grid,a0
        clr.b   (a0,d0.w)
        bsr     mark
        move.w  #-1,gold_cell
        bra.s   .hole
.blink: cmp.w   #GOLD_BLINK,gold_t
        bhi.s   .hole
        move.w  gold_cell,d0                    ; (blinking: drawn each frame)
        bsr     mark
.hole:  move.w  anim,d0
        and.w   #3,d0
        bne.s   .done
        move.w  hole_cell,d0
        bmi.s   .done
        bsr     mark
.done:  movem.l (sp)+,d0/a0
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; D1 = 1 with its window in front (another in front pauses it)
tick:   addq.w  #1,phase
        move.w  state,d0
        cmp.w   #S_MOVING,d0
        beq.s   .moving
        cmp.w   #S_ENTERING,d0
        beq.s   .entering
        cmp.w   #S_CRASHED,d0
        beq.s   .crashed
        bra.s   .shown
.moving:
        tst.l   d1
        bne.s   .front
        move.w  d0,paused_from                  ; (another window in front: paused)
        move.w  #S_PAUSED,state
        bra     redraw
.front: bsr     animate
        addq.w  #1,move_t
        move.w  move_t,d0
        cmp.w   speed,d0
        blo.s   .shown
        clr.w   move_t
        bsr     step
        bra.s   .shown
.entering:
        bsr     animate
        addq.w  #1,move_t
        cmp.w   #ENTER_STEP,move_t
        blo.s   .shown
        clr.w   move_t
        bsr     enter_step
        bra.s   .shown
.crashed:
        move.w  phase,d0                        ; (its head flashes)
        and.w   #3,d0
        bne.s   .wait
        moveq   #0,d1
        bsr     seg_cell
        bsr     mark
.wait:  subq.w  #1,timer
        bne.s   .shown
        bsr     crashed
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

; Keys pressed: the arrows steer, P pauses, N or Return again
key:    tst.l   d1
        beq.s   .key
        or.b    #$20,d1                         ; (letters as small ones)
        move.w  state,d0
        cmp.b   #'p',d1
        beq     .pause
        cmp.b   #'n',d1
        beq     .again
        bra     none
.key:   move.w  state,d0
        cmp.w   #KEY_RETURN,d2
        bne.s   .notret
        cmp.w   #S_OVER,d0
        beq     .again
        cmp.w   #S_PAUSED,d0
        beq     .pause
        bra     none
.notret:
        moveq   #0,d3                           ; an arrow: its way
        cmp.w   #KEY_RIGHT,d2
        beq.s   .turn
        moveq   #1,d3
        cmp.w   #KEY_DOWN,d2
        beq.s   .turn
        moveq   #2,d3
        cmp.w   #KEY_LEFT,d2
        beq.s   .turn
        moveq   #3,d3
        cmp.w   #KEY_UP,d2
        bne     none
.turn:  cmp.w   #S_READY,d0
        bne.s   .queued
        move.w  dir,d4                          ; waiting: off any way but back into itself, at once
        eor.w   #2,d4
        cmp.w   d4,d3
        beq     none
        move.w  d3,queue
        move.w  #1,qn
        move.w  #S_MOVING,state
        move.w  speed,move_t
        bra     redraw
.queued:
        cmp.w   #S_MOVING,d0
        bne     none
        move.w  dir,d4                          ; (the way it goes, or the last turn pressed)
        tst.w   qn
        beq.s   .last
        lea     queue,a0
        move.w  qn,d4
        add.w   d4,d4
        move.w  -2(a0,d4.w),d4
.last:  cmp.w   d4,d3                           ; the same way, or back into itself: nothing
        beq     none
        eor.w   #2,d4
        cmp.w   d4,d3
        beq     none
        cmp.w   #2,qn                           ; (two pressed ahead at most)
        bhs     none
        lea     queue,a0
        move.w  qn,d4
        add.w   d4,d4
        move.w  d3,(a0,d4.w)
        addq.w  #1,qn
        bra     none
.pause: cmp.w   #S_PAUSED,d0
        beq.s   .resume
        cmp.w   #S_MOVING,d0
        beq.s   .stop
        cmp.w   #S_ENTERING,d0
        bne     none
.stop:  move.w  d0,paused_from
        move.w  #S_PAUSED,state
        bra     redraw
.resume:
        move.w  paused_from,state
        bra     redraw
.again: cmp.w   #S_OVER,d0
        bne     none
        bsr     new_game
        bra     redraw

; A click: on again if paused
press:  cmp.w   #S_PAUSED,state
        bne     none
        move.w  paused_from,state
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

; All of it drawn again when something new is shown (a level, another state); else the cells
; marked, and the bar if what it shows changed
draw:   tst.w   full
        bne.s   .all
        move.w  state,d0
        cmp.w   drawn_state,d0
        bne.s   .all
        bsr     draw_changes
        bra     none
.all:   bsr     draw_all
        bra     none

draw_all:
        lea     frame_rects,a1                  ; the field, framed, the window round it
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
        bsr     draw_bar
        move.w  #1,segs_later                   ; each cell (the comet's after, from its ring)
        moveq   #0,d0
.cell:  bsr     draw_cell
        addq.w  #1,d0
        cmp.w   #CELLS,d0
        blo.s   .cell
        clr.w   segs_later
        move.w  len,d1                          ; the comet, from its end to its head
        subq.w  #1,d1
        bmi.s   .banner
.seg:   bsr     seg_cell
        bsr     draw_seg
        dbf     d1,.seg
.banner:
        bsr     draw_banner
        clr.w   full
        move.w  state,drawn_state
        bra.s   drawn

draw_changes:
        lea     dirty,a2
        moveq   #0,d0
.cell:  tst.b   (a2,d0.w)
        beq.s   .next
        bsr     draw_cell
.next:  addq.w  #1,d0
        cmp.w   #CELLS,d0
        blo.s   .cell
        bsr     bar_sum                         ; the bar, if what it shows changed
        cmp.l   drawn_sum,d0
        beq.s   drawn
        bsr     draw_bar
        ; (on into drawn)

; What was drawn, to be drawn over the next time: the bar's sum; no cell marked
drawn:  bsr     bar_sum
        move.l  d0,drawn_sum
        lea     dirty,a0
        move.w  #CELLS-1,d0
.clean: clr.b   (a0)+
        dbf     d0,.clean
        clr.b   changed
        rts

; → D0: a sum of what the bar shows (the score, the comets left, the stars gathered)
bar_sum:
        move.l  score,d0
        rol.l   #5,d0
        add.w   lives,d0
        rol.l   #5,d0
        add.w   got,d0
        rts

; Cell D0 drawn: space (a dim star in some), a rock, a star, a golden star, the wormhole, the comet
draw_cell:
        movem.l d0-d7/a0,-(sp)
        bsr     set_cell
        lea     grid,a0
        moveq   #0,d7
        move.b  (a0,d0.w),d7                    ; (what is there: kept past the ROM's calls)
        cmp.b   #G_ROCK,d7
        bne.s   .space
        bsr     draw_rock
        bra.s   .done
.space: bsr     draw_space
        cmp.b   #G_STAR,d7
        bne.s   .notstar
        bsr     draw_star
        bra.s   .done
.notstar:
        cmp.b   #G_GOLD,d7
        bne.s   .notgold
        bsr     draw_gold
        bra.s   .done
.notgold:
        cmp.b   #G_HOLE,d7
        bne.s   .nothole
        bsr     draw_hole
        bra.s   .done
.nothole:
        cmp.b   #G_COMET,d7
        bne.s   .done
        tst.w   segs_later
        bne.s   .done
        move.w  cc,d0
        bsr     comet_dist                      ; → D1
        bmi.s   .done
        bsr     draw_seg
.done:  movem.l (sp)+,d0-d7/a0
        rts

; Cell D0 the one drawn: cc, its top left cx, cy
set_cell:
        movem.l d0-d1,-(sp)
        move.w  d0,cc
        moveq   #0,d1
        move.w  d0,d1
        divu.w  #COLS,d1                        ; its row, its column
        move.w  d1,d0
        mulu.w  #CELL,d0
        add.w   #FIELD_Y,d0
        move.w  d0,cy
        swap    d1
        mulu.w  #CELL,d1
        add.w   #FIELD_X,d1
        move.w  d1,cx
        movem.l (sp)+,d0-d1
        rts

; A fill in the cell: D1, D2 from its top left, D3 × D4, colour D5
rfill:  movem.l d1-d2,-(sp)
        add.w   cx,d1
        add.w   cy,d2
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d2
        rts

; Space: dark, a dim star in one cell in eleven
draw_space:
        movem.l d0-d5,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        moveq   #CELL,d3
        moveq   #CELL,d4
        moveq   #C_FIELD,d5
        bsr     rfill
        moveq   #0,d0
        move.w  cc,d0
        mulu.w  #37,d0
        divu.w  #11,d0
        swap    d0
        tst.w   d0
        bne.s   .done
        moveq   #0,d1                           ; (where in it)
        move.w  cc,d1
        mulu.w  #7,d1
        divu.w  #10,d1
        swap    d1
        addq.w  #1,d1
        moveq   #0,d2
        move.w  cc,d2
        mulu.w  #3,d2
        divu.w  #10,d2
        swap    d2
        addq.w  #1,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_STARDIM,d5
        bsr     rfill
.done:  movem.l (sp)+,d0-d5
        rts

; A rock: its edges light above and at the left, dark below and at the right, where it ends (rocks
; side by side one), a crater
draw_rock:
        movem.l d0-d7,-(sp)
        moveq   #0,d6
        move.w  cc,d6
        divu.w  #COLS,d6                        ; D6 its row …
        move.l  d6,d7
        swap    d7                              ; … D7 its column
        moveq   #0,d1
        moveq   #0,d2
        moveq   #CELL,d3
        moveq   #CELL,d4
        move.l  #C_ROCK,d5
        bsr     rfill
        move.l  #C_ROCKLIGHT,d5
        moveq   #1,d4                           ; above
        tst.w   d6
        beq.s   .top
        move.w  cc,d0
        sub.w   #COLS,d0
        bsr     rock_at
        beq.s   .notop
.top:   bsr     rfill
.notop: moveq   #1,d3                           ; at the left
        moveq   #CELL,d4
        tst.w   d7
        beq.s   .left
        move.w  cc,d0
        subq.w  #1,d0
        bsr     rock_at
        beq.s   .noleft
.left:  bsr     rfill
.noleft:
        move.l  #C_ROCKDARK,d5                  ; below
        moveq   #CELL-1,d2
        moveq   #CELL,d3
        moveq   #1,d4
        cmp.w   #ROWS-1,d6
        beq.s   .bottom
        move.w  cc,d0
        add.w   #COLS,d0
        bsr     rock_at
        beq.s   .nobottom
.bottom:
        bsr     rfill
.nobottom:
        moveq   #CELL-1,d1                      ; at the right
        moveq   #0,d2
        moveq   #1,d3
        moveq   #CELL,d4
        cmp.w   #COLS-1,d7
        beq.s   .right
        move.w  cc,d0
        addq.w  #1,d0
        bsr     rock_at
        beq.s   .noright
.right: bsr     rfill
.noright:
        moveq   #5,d0                           ; a crater (modulo 7, not 6: else the same in each
        moveq   #3,d6                           ; cell of a column, COLS apart)
        bsr     cell_spot
        moveq   #2,d3
        moveq   #2,d4
        bsr     rfill
        move.l  #C_ROCKLIGHT,d5                 ; and a light speck
        moveq   #11,d0
        moveq   #13,d6
        bsr     cell_spot
        moveq   #1,d3
        moveq   #1,d4
        bsr     rfill
        movem.l (sp)+,d0-d7
        rts

; → D1, D2: a spot in the cell (2 to 8 from its top left), from its number times D0 and D6
cell_spot:
        moveq   #0,d1
        move.w  cc,d1
        mulu.w  d0,d1
        divu.w  #7,d1
        swap    d1
        addq.w  #2,d1
        moveq   #0,d2
        move.w  cc,d2
        mulu.w  d6,d2
        divu.w  #7,d2
        swap    d2
        addq.w  #2,d2
        rts

; Z set if cell D0 is a rock
rock_at:
        move.l  a0,-(sp)
        lea     grid,a0
        cmp.b   #G_ROCK,(a0,d0.w)
        move.l  (sp)+,a0                        ; (the flags as they are)
        rts

; A star: a cross of light, its arms long and short by turns
draw_star:
        movem.l d1-d5,-(sp)
        move.l  #C_STARARM,d5
        moveq   #3,d1
        moveq   #5,d2
        moveq   #6,d3
        moveq   #2,d4
        btst    #4,anim+1
        beq.s   .short
        moveq   #2,d1
        moveq   #8,d3
.short: bsr     rfill
        exg     d1,d2
        exg     d3,d4
        bsr     rfill
        moveq   #5,d1
        moveq   #5,d2
        moveq   #2,d3
        moveq   #2,d4
        move.l  #C_WHITE,d5
        bsr     rfill
        movem.l (sp)+,d1-d5
        rts

; A golden star, larger; blinking at its end
draw_gold:
        cmp.w   #GOLD_BLINK,gold_t
        bhi.s   .shown
        btst    #3,gold_t+1
        bne.s   .done
.shown: movem.l d1-d5,-(sp)
        move.l  #C_GOLD,d5
        moveq   #1,d1
        moveq   #5,d2
        moveq   #10,d3
        moveq   #2,d4
        bsr     rfill
        exg     d1,d2
        exg     d3,d4
        bsr     rfill
        move.l  #C_GOLDLIGHT,d5
        moveq   #4,d1
        moveq   #4,d2
        moveq   #4,d3
        moveq   #4,d4
        bsr     rfill
        move.l  #C_WHITE,d5
        moveq   #5,d1
        moveq   #5,d2
        moveq   #2,d3
        moveq   #2,d4
        bsr     rfill
        movem.l (sp)+,d1-d5
.done:  rts

; The wormhole: three rings, their colours turning inwards
draw_hole:
        movem.l d0-d5/a0,-(sp)
        moveq   #0,d0
        move.w  anim,d0
        lsr.w   #2,d0
        divu.w  #3,d0
        swap    d0
        lea     hole_colours,a0
        add.w   d0,a0
        moveq   #0,d5
        move.b  (a0),d5                         ; the outer ring
        moveq   #2,d1
        moveq   #1,d2
        moveq   #8,d3
        moveq   #10,d4
        bsr     rfill
        moveq   #1,d1
        moveq   #2,d2
        moveq   #10,d3
        moveq   #8,d4
        bsr     rfill
        move.b  1(a0),d5                        ; the middle one
        moveq   #4,d1
        moveq   #3,d2
        moveq   #4,d3
        moveq   #6,d4
        bsr     rfill
        moveq   #3,d1
        moveq   #4,d2
        moveq   #6,d3
        moveq   #4,d4
        bsr     rfill
        move.b  2(a0),d5                        ; the inner one
        moveq   #5,d1
        moveq   #5,d2
        moveq   #2,d3
        moveq   #2,d4
        bsr     rfill
        movem.l (sp)+,d0-d5/a0
        rts

; The comet's cell D0, D1 cells from its head: the head white in a light glow (red while it
; flashes after a crash), the trail after it yellow, orange, then red, narrower at its end; each
; joined to the cells before and after it by half a cell
draw_seg:
        movem.l d0-d7/a0,-(sp)
        bsr     set_cell
        move.w  d1,d7                           ; D7 how far from the head
        bne.s   .trail
        cmp.w   #S_ENTERING,state               ; (the head in the wormhole: the hole shows)
        beq     .done
.trail: moveq   #10,d6                          ; D6 its size, D5 its colour
        moveq   #0,d5
        move.w  len,d0
        subq.w  #1,d0
        sub.w   d7,d0                           ; (how far from its end)
        tst.w   d7
        beq.s   .whole
        cmp.w   #3,d0
        bhs.s   .whole
        lea     taper_colours,a0
        move.b  (a0,d0.w),d5
        add.w   d0,d0
        moveq   #4,d6
        add.w   d0,d6
        bra.s   .sized
.whole: cmp.w   #6,d7
        bhs.s   .far
        lea     trail_colours,a0
        move.b  (a0,d7.w),d5
        bra.s   .sized
.far:   move.l  #C_TRAIL,d5
.sized: tst.w   d7                              ; (crashed: its head flashes red)
        bne.s   .joins
        cmp.w   #S_CRASHED,state
        bne.s   .joins
        btst    #2,phase+1
        beq.s   .joins
        move.l  #C_TRAIL,d5
.joins: tst.w   d7                              ; joined to the one before it …
        beq.s   .after
        move.w  d7,d1
        subq.w  #1,d1
        bsr     seg_cell
        bsr     join
.after: move.w  d7,d1                           ; … and the one after it
        addq.w  #1,d1
        cmp.w   len,d1
        bhs.s   .body
        bsr     seg_cell
        bsr     join
.body:  moveq   #CELL,d1                        ; itself: round, D6 across
        sub.w   d6,d1
        lsr.w   #1,d1
        move.w  d1,d2
        addq.w  #1,d1
        move.w  d6,d3
        subq.w  #2,d3
        move.w  d6,d4
        bsr     rfill
        subq.w  #1,d1
        addq.w  #1,d2
        move.w  d6,d3
        move.w  d6,d4
        subq.w  #2,d4
        bsr     rfill
        tst.w   d7
        bne.s   .done
        move.l  #C_WHITE,d5                     ; the head's white heart
        moveq   #4,d1
        moveq   #3,d2
        moveq   #4,d3
        moveq   #6,d4
        bsr     rfill
        moveq   #3,d1
        moveq   #4,d2
        moveq   #6,d3
        moveq   #4,d4
        bsr     rfill
.done:  movem.l (sp)+,d0-d7/a0
        rts

; From the cell's middle toward its neighbour D0 (beside it, above or below), D6 across, colour D5
join:   movem.l d0-d4,-(sp)
        sub.w   cc,d0                           ; which way
        moveq   #CELL,d1
        sub.w   d6,d1
        lsr.w   #1,d1                           ; (D6 across, in the middle)
        cmp.w   #1,d0
        beq.s   .right
        cmp.w   #-1,d0
        beq.s   .left
        tst.w   d0
        bmi.s   .up
        moveq   #CELL/2,d2                      ; below
        move.w  d6,d3
        moveq   #CELL/2,d4
        bra.s   .fill
.up:    moveq   #0,d2
        move.w  d6,d3
        moveq   #CELL/2,d4
        bra.s   .fill
.right: move.w  d1,d2
        moveq   #CELL/2,d1
        moveq   #CELL/2,d3
        move.w  d6,d4
        bra.s   .fill
.left:  move.w  d1,d2
        moveq   #0,d1
        moveq   #CELL/2,d3
        move.w  d6,d4
.fill:  bsr     rfill
        movem.l (sp)+,d0-d4
        rts

; Over the field: the score, the best, the level, the stars gathered, the comets left
draw_bar:
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        moveq   #FIELD_Y-2,d4
        moveq   #C_SPACE,d5
        rom     ROM_GFXFILL
        moveq   #FIELD_X,d1
        lea     txt_score,a0
        move.l  score,d0
        bsr     stat
        move.l  #FIELD_X+92,d1
        lea     txt_best,a0
        move.l  keep+K_BEST,d0
        bsr     stat
        move.l  #FIELD_X+180,d1
        lea     txt_level,a0
        moveq   #0,d0
        move.w  level,d0
        addq.l  #1,d0
        bsr     stat
        lea     line_buf,a1                     ; the stars: "3/10"
        moveq   #0,d0
        move.w  got,d0
        bsr     put_num
        move.b  #'/',(a1)+
        moveq   #STARS,d0
        bsr     put_num
        move.l  #FIELD_X+240,d1
        lea     txt_stars,a0
        bsr     stat_text
        move.w  lives,d7                        ; a small comet for each one left, from the right
        subq.w  #1,d7
        bmi.s   .done
        move.l  #FIELD_X+FIELD_W-6,d1
.life:  moveq   #6,d2
        moveq   #5,d3
        moveq   #5,d4
        move.l  #C_HEAD,d5
        rom     ROM_GFXFILL
        sub.l   #9,d1
        dbf     d7,.life
.done:  rts

; Its name A0 at x D1 (dim), the number D0 after it (white)
stat:   movem.l d0-d1/a1,-(sp)
        lea     line_buf,a1
        bsr     put_num
        movem.l (sp)+,d0-d1/a1
        ; (on into stat_text)

; Its name A0 at x D1 (dim), the text in line_buf after it (white)
stat_text:
        movem.l d0-d4,-(sp)
        moveq   #4,d2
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

; Over the field, above or below where the comet starts: what to do, paused, the end
draw_banner:
        move.w  state,d0
        cmp.w   #S_READY,d0
        bne.s   .notready
        lea     line_buf,a1                     ; "Level 3: Four Moons"
        lea     txt_levelis,a0
        bsr     append
        moveq   #0,d0
        move.w  level,d0
        addq.l  #1,d0
        bsr     put_num
        move.b  #':',(a1)+
        move.b  #' ',(a1)+
        move.w  level,d0
        and.w   #LEVELS-1,d0
        lea     level_names,a0
.name:  subq.w  #1,d0
        bmi.s   .named
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .name
.named: bsr     append
        lea     line_buf,a0
        lea     txt_ready,a1
        bra.s   .show
.notready:
        cmp.w   #S_PAUSED,d0
        bne.s   .notpaused
        lea     txt_paused,a0
        lea     txt_paused2,a1
        bra.s   .show
.notpaused:
        cmp.w   #S_OVER,d0
        bne     .done
        lea     txt_over,a0
        lea     txt_over2,a1
        tst.w   new_best
        beq.s   .show
        lea     txt_newbest,a1
.show:  movem.l a0-a1,-(sp)
        bsr     level_data                      ; (its start's row: in the field's upper half, the
        move.l  #FIELD_Y+150,d7                ; banner below it, else above)
        cmp.b   #ROWS/2,1(a1)
        blo.s   .low
        moveq   #FIELD_Y+40,d7
.low:   movem.l (sp),a0-a1
        moveq   #FIELD_X,d1
        move.l  d7,d2
        move.l  #FIELD_W,d3
        moveq   #40,d4
        moveq   #C_BAND,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,a0-a1
        move.l  a1,-(sp)
        moveq   #STYLE_BOLD,d1
        bsr     centred
        move.l  d7,d2
        addq.l  #6,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,a0
        moveq   #0,d1
        bsr     centred
        move.l  d7,d2
        add.l   #22,d2
        move.l  #C_DIMTEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; → D1: the x at which the text A0, in style D1, stands in the field's middle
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

sound_star:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_SINE,d1
        move.l  #84<<16,d2
        moveq   #18,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_gold_comes:
        movem.l d0-d3/a0,-(sp)
        moveq   #29,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #96<<16,d2
        moveq   #12,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_gold:
        movem.l d0-d3/a0,-(sp)
        moveq   #29,d0
        moveq   #WAVE_PULSE,d1
        move.l  #91<<16,d2
        moveq   #18,d3
        bsr     blip
        move.l  #300<<16,AUD_DECAY(a0)
        moveq   #30,d0
        move.l  #96<<16,d2
        bsr     blip
        move.l  #300<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_hole:
        movem.l d0-d3/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_SINE,d1
        move.l  #55<<16,d2
        moveq   #24,d3
        bsr     blip
        move.l  #700<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_enter:
        movem.l d0-d3/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #72<<16,d2
        moveq   #20,d3
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_level:
        movem.l d0-d3/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_PULSE,d1
        move.l  #84<<16,d2
        moveq   #20,d3
        bsr     blip
        move.l  #500<<16,AUD_DECAY(a0)
        moveq   #29,d0
        move.l  #88<<16,d2
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        moveq   #30,d0
        move.l  #91<<16,d2
        bsr     blip
        move.l  #700<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_crash:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_NOISE,d1
        move.l  #48<<16,d2
        moveq   #26,d3
        bsr     blip
        move.l  #700<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_over:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_SAW,d1
        move.l  #38<<16,d2
        moveq   #26,d3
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

; The text A0 at A1 (its 0 too), A1 left at that 0
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

        data

; The four ways: right, down, left, up (each one's opposite: its number eor 2)
deltas: dc.w    1,COLS,-1,-COLS
dxs:    dc.w    1,0,-1,0
dys:    dc.w    0,1,0,-1

; The frames a cell takes, by level
speeds: dc.b    9,8,8,7,7,6,6,5,5,5,4,4,4,4,3,3

; The trail's colours: from the head on, then at its end (the cube's numbers)
trail_colours:
        dc.b    C_HEAD,253,251,246,241,236
taper_colours:
        dc.b    137,167,201
; The wormhole's three, turning (twice over: any three in a row)
hole_colours:
        dc.b    140,175,250,140,175
        even

; The window round the field, the frame and the field: x, y, width, height, colour, −1 after (the
; bar over it draw_bar fills)
frame_rects:
        dc.w    0,FIELD_Y-2,FIELD_X-2,H-FIELD_Y+2,C_SPACE
        dc.w    FIELD_X+FIELD_W+2,FIELD_Y-2,W-FIELD_X-FIELD_W-2,H-FIELD_Y+2,C_SPACE
        dc.w    FIELD_X-2,FIELD_Y+FIELD_H+2,FIELD_W+4,H-FIELD_Y-FIELD_H-2,C_SPACE
        dc.w    FIELD_X-2,FIELD_Y-2,FIELD_W+4,2,C_FRAME
        dc.w    FIELD_X-2,FIELD_Y+FIELD_H,FIELD_W+4,2,C_FRAME
        dc.w    FIELD_X-2,FIELD_Y,2,FIELD_H,C_FRAME
        dc.w    FIELD_X+FIELD_W,FIELD_Y,2,FIELD_H,C_FRAME
        dc.w    -1

; The levels: where the comet starts (x, y, its way), how many rocks, then each one's x, y, width,
; height (tools: scratch levels.py checks them)
levels:
        dc.b    8,10,0,0                        ; Open Space
        dc.b    6,10,0,2, 4,5,22,1, 4,14,22,1   ; Asteroid Belt
        dc.b    6,10,0,5, 5,3,3,3, 22,3,3,3, 5,14,3,3, 22,14,3,3, 14,9,2,2 ; Four Moons
        dc.b    5,10,0,4, 10,0,1,8, 10,12,1,8, 19,0,1,8, 19,12,1,8 ; The Gate
        dc.b    6,16,0,4, 14,1,2,7, 14,12,2,7, 2,9,9,2, 19,9,9,2 ; Crossroads
        dc.b    4,2,0,3, 0,5,24,1, 6,10,24,1, 0,15,24,1 ; Comet Alley
        dc.b    8,10,0,16, 4,3,1,1, 10,2,2,1, 17,4,1,1, 25,3,1,2, 7,7,1,1, 14,6,2,1, 21,8,1,1, 27,7,1,1
        dc.b    3,13,1,1, 12,13,1,2, 18,14,2,1, 24,12,1,1, 6,17,1,1, 15,17,1,1, 22,18,2,1, 28,15,1,1 ; Scattered Rocks
        dc.b    8,1,0,7, 4,3,22,1, 4,16,22,1, 4,4,1,5, 4,11,1,5, 25,4,1,5, 25,11,1,5, 12,8,6,4 ; The Ring

level_names:
        dc.b    "Open Space",0
        dc.b    "Asteroid Belt",0
        dc.b    "Four Moons",0
        dc.b    "The Gate",0
        dc.b    "Crossroads",0
        dc.b    "Comet Alley",0
        dc.b    "Scattered Rocks",0
        dc.b    "The Ring",0

title:          dc.b    "Comet Trail",0
txt_score:      dc.b    "SCORE",0
txt_best:       dc.b    "BEST",0
txt_level:      dc.b    "LEVEL",0
txt_stars:      dc.b    "STARS",0
txt_levelis:    dc.b    "Level ",0
txt_ready:      dc.b    "The arrows steer the comet",0
txt_paused:     dc.b    "Paused",0
txt_paused2:    dc.b    "P, Return or a click: on",0
txt_over:       dc.b    "The comet is gone",0
txt_over2:      dc.b    "N: another game",0
txt_newbest:    dc.b    "Best yet! N: again",0
        even
icon_pic:       incbin  "comettrail_icon.bin"

        bss

K_BEST          equ     4                       ; in the keep block (no file before): the best score

keep:           ds.b    APP_KEEPSIZE
seed:           ds.l    1
score:          ds.l    1
drawn_sum:      ds.l    1                       ; what the bar showed (bar_sum)
state:          ds.w    1
paused_from:    ds.w    1
timer:          ds.w    1
level:          ds.w    1                       ; (from 0)
lives:          ds.w    1                       ; comets left, the one in play too
speed:          ds.w    1                       ; frames a cell
move_t:         ds.w    1
dir:            ds.w    1                       ; the way it goes (deltas) …
qn:             ds.w    1                       ; … and the turns pressed ahead
queue:          ds.w    2
head:           ds.w    1                       ; the comet: its head in the ring …
len:            ds.w    1                       ; … its cells …
grow:           ds.w    1                       ; … and how many more it is to have
got:            ds.w    1                       ; stars gathered this level
star_cell:      ds.w    1                       ; where the star is (−1 none) …
gold_cell:      ds.w    1                       ; … the golden one …
gold_t:         ds.w    1                       ; … (frames it stays yet) …
hole_cell:      ds.w    1                       ; … the wormhole
phase:          ds.w    1                       ; frames (the crashed head's flashing)
anim:           ds.w    1                       ; frames moved, for what twinkles and turns
new_best:       ds.w    1
full:           ds.w    1                       ; 1: all of it drawn the next time …
drawn_state:    ds.w    1                       ; … else what changed since the state drawn
segs_later:     ds.w    1                       ; (drawing it all: the comet after the cells)
cc:             ds.w    1                       ; the cell drawn: its number …
cx:             ds.w    1                       ; … its top left
cy:             ds.w    1
changed:        ds.w    1                       ; (a cell marked)
grid:           ds.b    CELLS                   ; what each cell holds (G_…)
dirty:          ds.b    CELLS                   ; each to be drawn again
body:           ds.w    RING                    ; the comet's cells, its head at head
num_buf:        ds.b    16
line_buf:       ds.b    64
        even
