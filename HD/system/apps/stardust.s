; Stardust: blocks of star dust falling into a well, a row filled flares and is gone; a game, an
; app (see the manual's Apps).
;
; Left and Right move the falling piece (held: on and on), Up or X turns it, Z the other way,
; Down lets it fall faster, Space drops it at once. A row filled flares up and goes, the rows above
; falling in; more at once score more. Every twelfth piece is a comet: where it lands, its row
; bursts, filled or not. Ten rows a level, each faster. P pauses (as does another window in
; front), N or Return after the end starts again. The best score is kept with the window.
;
; Build:  rmac -p -m68040 -i../../../sdk -o stardust.app stardust.s

        include "nova68.i"

CELL            equ     13
COLS            equ     10
ROWS            equ     22                      ; the top two hidden: where pieces come in
SHOWN           equ     20
PAD             equ     8
WELL_X          equ     PAD
WELL_Y          equ     PAD
WELL_W          equ     (COLS*CELL)
WELL_H          equ     (SHOWN*CELL)
PANEL_X         equ     (WELL_X+WELL_W+14)
PANEL_W         equ     140
W               equ     (PANEL_X+PANEL_W+PAD)
H               equ     (WELL_Y+WELL_H+PAD)
COMET           equ     7                       ; (the eighth piece)
COMET_EVERY     equ     12
FLASH           equ     18                      ; frames a filled row flares
DAS             equ     10                      ; frames held before a move goes on …
ARR             equ     3                       ; … and then one every so many

S_PLAYING       equ     0
S_CLEARING      equ     1                       ; rows flaring
S_PAUSED        equ     2
S_OVER          equ     3

; The colour cube's numbers (76 + r·30 + g·5 + b, worked out: rmac reads + and * left to right)
C_WHITE         equ     255                     ; (white in every look)
C_SPACE         equ     77
C_WELL          equ     76
C_GRIDLINE      equ     77                      ; (0, 0, 1)
C_FRAME         equ     119
C_STARDIM       equ     149
C_DIMTEXT       equ     155
C_GHOST         equ     89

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
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   tst.l   d1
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
        movem.l d0/a0,-(sp)
        lea     well,a0
        move.w  #(COLS*ROWS)-1,d0
.clr:   clr.b   (a0)+
        dbf     d0,.clr
        clr.l   score
        clr.w   lines
        clr.w   level
        clr.w   bag_n
        clr.w   since_comet
        clr.w   new_best
        move.w  #S_PLAYING,state
        bsr     draw_piece_from_bag
        move.w  d0,next
        bsr     spawn
        movem.l (sp)+,d0/a0
        rts

; The next piece falls in at the top (the one after it chosen); none fits: the end
spawn:  movem.l d0,-(sp)
        move.w  next,piece
        addq.w  #1,since_comet                  ; every so many: a comet
        cmp.w   #COMET_EVERY,since_comet
        blo.s   .bag
        clr.w   since_comet
        move.w  #COMET,next
        bra.s   .placed
.bag:   bsr     draw_piece_from_bag
        move.w  d0,next
.placed:
        clr.w   rot
        move.w  #3,px
        clr.w   py
        clr.w   fall_t
        bsr     fits
        beq.s   .done
        move.w  #S_OVER,state                   ; no room: the end
        bsr     keep_best
        bsr     sound_over
.done:  movem.l (sp)+,d0
        rts

; → D0: the next of a shuffled seven (a new seven when they are used)
draw_piece_from_bag:
        movem.l d1-d3/a0,-(sp)
        lea     bag,a0
        tst.w   bag_n
        bne.s   .take
        moveq   #6,d1                           ; 0–6, shuffled
.fill:  move.b  d1,(a0,d1.w)
        dbf     d1,.fill
        moveq   #6,d3
.shuf:  bsr     random
        moveq   #0,d2
        move.w  d3,d2
        addq.l  #1,d2
        divul.l d2,d1:d0                        ; (D1 the one swapped with)
        move.b  (a0,d3.w),d2
        move.b  (a0,d1.w),(a0,d3.w)
        move.b  d2,(a0,d1.w)
        subq.w  #1,d3
        bne.s   .shuf
        move.w  #7,bag_n
.take:  subq.w  #1,bag_n
        moveq   #0,d0
        move.w  bag_n,d1
        move.b  (a0,d1.w),d0
        movem.l (sp)+,d1-d3/a0
        rts

; → D0: a random long (xorshift)
random: move.l  seed,d0
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,d1
        moveq   #17,d2
        lsr.l   d2,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,seed
        rts

; → D0: the shape (16 bits, rows of 4 from the top) of piece, rot
shape:  move.w  piece,d0
        lsl.w   #3,d0
        add.w   rot,d0
        add.w   rot,d0
        lea     shapes,a0
        move.w  (a0,d0.w),d0
        rts

; Z set if the piece fits at px, py with rot (inside the well, on no block)
fits:   movem.l d0-d5/a0-a1,-(sp)
        bsr     shape
        lea     well,a1
        moveq   #0,d4                           ; the row in the shape
.row:   moveq   #0,d5                           ; the column
.col:   btst    #15,d0
        beq.s   .next
        move.w  px,d1
        add.w   d5,d1
        bmi.s   .no
        cmp.w   #COLS,d1
        bge.s   .no
        move.w  py,d2
        add.w   d4,d2
        cmp.w   #ROWS,d2
        bge.s   .no
        mulu.w  #COLS,d2
        add.w   d1,d2
        tst.b   (a1,d2.w)
        bne.s   .no
.next:  add.w   d0,d0
        addq.w  #1,d5
        cmp.w   #4,d5
        blo.s   .col
        addq.w  #1,d4
        cmp.w   #4,d4
        blo.s   .row
        moveq   #0,d0                           ; (Z set)
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; Moved by D0 columns → Z set if it could be
move_x: add.w   d0,px
        bsr     fits
        beq.s   .ok
        sub.w   d0,px
        moveq   #1,d0
        rts
.ok:    bsr     sound_move
        moveq   #0,d0
        rts

; Turned (D0 = 1 clockwise, 3 the other way): pushed aside a column or two if it must be
turn:   movem.l d0-d2/a0,-(sp)
        move.w  rot,d2
        add.w   d0,rot
        and.w   #3,rot
        lea     kicks,a0
.kick:  move.b  (a0)+,d1
        cmp.b   #99,d1
        beq.s   .back
        ext.w   d1
        add.w   d1,px
        bsr     fits
        beq.s   .ok
        sub.w   d1,px
        bra.s   .kick
.back:  move.w  d2,rot                          ; (no room: as it was)
        bra.s   .done
.ok:    bsr     sound_turn
.done:  movem.l (sp)+,d0-d2/a0
        rts

; One row down → Z set if it could; else it lands
fall:   addq.w  #1,py
        bsr     fits
        beq.s   .ok
        subq.w  #1,py
        bsr     land
        moveq   #1,d0
        rts
.ok:    moveq   #0,d0
        rts

; The piece set into the well: rows filled (or a comet's row) flare, then go; the next comes in
land:   movem.l d0-d6/a1,-(sp)
        bsr     shape
        lea     well,a1
        move.w  piece,d6
        addq.w  #1,d6                           ; (its colour: piece + 1)
        moveq   #0,d4
.row:   moveq   #0,d5
.col:   btst    #15,d0
        beq.s   .next
        move.w  py,d2
        add.w   d4,d2
        move.w  d2,land_row
        mulu.w  #COLS,d2
        add.w   px,d2
        add.w   d5,d2
        move.b  d6,(a1,d2.w)
.next:  add.w   d0,d0
        addq.w  #1,d5
        cmp.w   #4,d5
        blo.s   .col
        addq.w  #1,d4
        cmp.w   #4,d4
        blo.s   .row
        lea     flaring,a1                      ; the rows filled
        moveq   #0,d3
        moveq   #0,d2
.rows:  bsr     row_full
        seq     (a1,d2.w)
        bne.s   .counted
        addq.w  #1,d3
.counted:
        addq.w  #1,d2
        cmp.w   #ROWS,d2
        blo.s   .rows
        cmp.w   #COMET,piece                    ; a comet: its row bursts, filled or not
        bne.s   .scored
        move.w  land_row,d2
        tst.b   (a1,d2.w)
        bne.s   .burst
        st      (a1,d2.w)
        addq.w  #1,d3
.burst: bsr     sound_comet
.scored:
        tst.w   d3
        beq.s   .none
        move.w  d3,cleared
        move.w  #S_CLEARING,state
        move.w  #FLASH,flash_t
        bsr     sound_rows
        bra.s   .done
.none:  bsr     sound_land
        bsr     spawn
.done:  movem.l (sp)+,d0-d6/a1
        rts

; Z set if row D2 is filled
row_full:
        movem.l d0-d1/a0,-(sp)
        lea     well,a0
        move.w  d2,d0
        mulu.w  #COLS,d0
        add.w   d0,a0
        moveq   #COLS-1,d1
.each:  tst.b   (a0)+
        beq.s   .no
        dbf     d1,.each
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The rows that flared gone, those above fallen in; the score, the level; the next piece
clear_rows:
        movem.l d0-d4/a0-a2,-(sp)
        lea     flaring,a2
        moveq   #ROWS-1,d2                      ; from the bottom up: D3 where it goes
        moveq   #ROWS-1,d3
.row:   tst.b   (a2,d2.w)
        bne.s   .gone
        cmp.w   d2,d3
        beq.s   .kept
        lea     well,a0                         ; (moved down)
        move.w  d2,d0
        mulu.w  #COLS,d0
        add.w   d0,a0
        lea     well,a1
        move.w  d3,d0
        mulu.w  #COLS,d0
        add.w   d0,a1
        moveq   #COLS-1,d0
.cp:    move.b  (a0)+,(a1)+
        dbf     d0,.cp
.kept:  subq.w  #1,d3
.gone:  dbf     d2,.row
.top:   tst.w   d3                              ; the rows left at the top: empty
        bmi.s   .cleared
        lea     well,a1
        move.w  d3,d0
        mulu.w  #COLS,d0
        add.w   d0,a1
        moveq   #COLS-1,d0
.clr:   clr.b   (a1)+
        dbf     d0,.clr
        subq.w  #1,d3
        bra.s   .top
.cleared:
        lea     flaring,a2
        moveq   #ROWS-1,d0
.unflare:
        clr.b   (a2)+
        dbf     d0,.unflare
        moveq   #0,d0                           ; the score: rows² × 50 × (level + 1)
        move.w  cleared,d0
        add.w   d0,lines
        mulu.w  d0,d0
        mulu.w  #50,d0
        moveq   #0,d1
        move.w  level,d1
        addq.l  #1,d1
        mulu.l  d1,d0
        add.l   d0,score
        moveq   #0,d0                           ; a level each ten rows
        move.w  lines,d0
        divu.w  #10,d0
        cmp.w   #20,d0
        bls.s   .lv
        moveq   #20,d0
.lv:    cmp.w   level,d0
        beq.s   .same
        move.w  d0,level
        bsr     sound_level
.same:  move.w  #S_PLAYING,state
        bsr     spawn
        movem.l (sp)+,d0-d4/a0-a2
        rts

; The score kept if it is the best
keep_best:
        move.l  d0,-(sp)
        move.l  score,d0
        cmp.l   keep+K_BEST,d0
        bls.s   .done
        move.l  d0,keep+K_BEST
        move.w  #1,new_best
.done:  move.l  (sp)+,d0
        rts

; → D0: the frames a row takes to fall at this level
speed:  moveq   #0,d0
        move.w  level,d0
        lea     speeds,a0
        move.b  (a0,d0.w),d0
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; D1 = 1 with its window in front: the keys held read, the piece falls; another in front pauses it
tick:   move.w  state,d0
        cmp.w   #S_CLEARING,d0
        bne.s   .notclear
        subq.w  #1,flash_t                      ; rows flaring: then gone
        bne     redraw
        bsr     clear_rows
        bra     redraw
.notclear:
        cmp.w   #S_PLAYING,d0
        bne     none
        tst.l   d1
        bne.s   .front
        move.w  #S_PAUSED,state                 ; (another window in front: paused)
        bra     redraw
.front: clr.w   changed
        moveq   #KEY_LEFT,d0                    ; Left and Right: a step, then on and on
        lea     held_left,a0
        bsr     held
        beq.s   .noleft
        moveq   #-1,d0
        bsr     move_x
        bne.s   .noleft
        move.w  #1,changed
.noleft:
        moveq   #KEY_RIGHT,d0
        lea     held_right,a0
        bsr     held
        beq.s   .noright
        moveq   #1,d0
        bsr     move_x
        bne.s   .noright
        move.w  #1,changed
.noright:
        bsr     speed                           ; → D0 (Down held: every other frame)
        moveq   #KEY_DOWN,d1
        bsr     key_down
        beq.s   .gravity
        moveq   #2,d0
.gravity:
        addq.w  #1,fall_t
        cmp.w   fall_t,d0
        bhi.s   .shown
        clr.w   fall_t
        bsr     fall
        move.w  #1,changed
.shown: tst.w   changed
        bne     redraw
        bra     none

; Key D0 held (its counter at A0): Z clear when it acts now (pressed, or held long enough)
held:   move.l  d1,-(sp)
        move.l  d0,d1
        bsr     key_down
        bne.s   .down
        clr.w   (a0)
        bra.s   .no
.down:  addq.w  #1,(a0)
        cmp.w   #1,(a0)
        beq.s   .yes
        cmp.w   #DAS,(a0)
        blo.s   .no
        move.w  (a0),d1
        sub.w   #DAS,d1
        ext.l   d1
        divu.w  #ARR,d1
        swap    d1
        tst.w   d1
        bne.s   .no
.yes:   move.l  (sp)+,d1
        moveq   #1,d0                           ; (Z clear)
        rts
.no:    move.l  (sp)+,d1
        moveq   #0,d0                           ; (Z set)
        rts

; Z clear if key D1 is held now (the keyboard's own map)
key_down:
        movem.l d0-d1/a0,-(sp)
        lea     INP+INP_KEYS,a0
        move.w  d1,d0
        lsr.w   #3,d0
        and.w   #7,d1
        btst    d1,(a0,d0.w)
        movem.l (sp)+,d0-d1/a0
        rts

; Keys pressed: Up or X turns, Z the other way, Space drops it, P pauses, N or Return again
key:    tst.l   d1
        beq.s   .key
        or.b    #$20,d1                         ; (letters as small ones)
        move.w  state,d0
        cmp.b   #'p',d1
        beq     .pause
        cmp.b   #'n',d1
        beq     .again
        cmp.w   #S_PLAYING,d0
        bne     none
        cmp.b   #'x',d1
        beq.s   .turn
        cmp.b   #'z',d1
        beq.s   .back
        cmp.b   #' ',d1
        beq.s   .drop
        bra     none
.key:   move.w  state,d0
        cmp.w   #KEY_RETURN,d2
        bne.s   .notret
        cmp.w   #S_OVER,d0
        beq.s   .again
        cmp.w   #S_PAUSED,d0
        beq.s   .pause
        bra     none
.notret:
        cmp.w   #S_PLAYING,d0
        bne     none
        cmp.w   #KEY_UP,d2
        bne     none
.turn:  moveq   #1,d0
        bsr     turn
        bra     redraw
.back:  moveq   #3,d0
        bsr     turn
        bra     redraw
.drop:  moveq   #0,d1                           ; all the way down (two points a row)
.down:  addq.w  #1,py
        bsr     fits
        bne.s   .landed
        addq.l  #2,score
        bra.s   .down
.landed:
        subq.w  #1,py
        bsr     land
        bra     redraw
.pause: cmp.w   #S_PAUSED,d0
        beq.s   .resume
        cmp.w   #S_PLAYING,d0
        bne     none
        move.w  #S_PAUSED,state
        bra     redraw
.resume:
        move.w  #S_PLAYING,state
        bra     redraw
.again: cmp.w   #S_OVER,d0
        bne     none
        bsr     new_game
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   moveq   #0,d1                           ; space, a few stars in it
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        moveq   #C_SPACE,d5
        rom     ROM_GFXFILL
        lea     stars,a1
.star:  move.w  (a1)+,d1
        bmi.s   .stars
        move.w  (a1)+,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_STARDIM,d5
        rom     ROM_GFXFILL
        bra.s   .star
.stars: moveq   #WELL_X-2,d1                    ; the well: framed, dark, its columns faint
        moveq   #WELL_Y-2,d2
        move.l  #WELL_W+4,d3
        move.l  #WELL_H+4,d4
        moveq   #C_FRAME,d5
        rom     ROM_GFXFILL
        moveq   #WELL_X,d1
        moveq   #WELL_Y,d2
        move.l  #WELL_W,d3
        move.l  #WELL_H,d4
        moveq   #C_WELL,d5
        rom     ROM_GFXFILL
        moveq   #1,d7
.line:  move.l  d7,d1
        mulu.w  #CELL,d1
        add.l   #WELL_X-1,d1
        moveq   #WELL_Y,d2
        moveq   #1,d3
        move.l  #WELL_H,d4
        moveq   #C_GRIDLINE,d5
        rom     ROM_GFXFILL
        addq.w  #1,d7
        cmp.w   #COLS,d7
        blo.s   .line
        bsr     draw_well
        cmp.w   #S_OVER,state
        beq.s   .nopiece
        cmp.w   #S_CLEARING,state
        beq.s   .nopiece
        bsr     draw_ghost
        bsr     draw_falling
.nopiece:
        bsr     draw_panel
        bsr     draw_banner
        bra     none

; The blocks set in the well (the rows flaring white)
draw_well:
        moveq   #2,d6                           ; (the rows shown)
.row:   moveq   #0,d7
.col:   move.w  d6,d0
        mulu.w  #COLS,d0
        add.w   d7,d0
        lea     well,a0
        moveq   #0,d4
        move.b  (a0,d0.w),d4
        beq.s   .next
        lea     flaring,a0
        tst.b   (a0,d6.w)
        beq.s   .block
        moveq   #8,d4                           ; (flaring: white)
.block: move.w  d7,d0
        move.w  d6,d1
        bsr     block
.next:  addq.w  #1,d7
        cmp.w   #COLS,d7
        blo.s   .col
        addq.w  #1,d6
        cmp.w   #ROWS,d6
        blo.s   .row
        rts

; The falling piece
draw_falling:
        bsr     shape
        move.w  piece,d4
        addq.w  #1,d4
        move.w  py,d6
        bra     draw_shape

; Where it would land: its outline
draw_ghost:
        move.w  py,-(sp)
.down:  addq.w  #1,py
        bsr     fits
        beq.s   .down
        subq.w  #1,py
        move.w  py,d6
        move.w  (sp)+,py
        bsr     shape
        moveq   #-1,d4                          ; (an outline)
        bra     draw_shape

; Shape D0 at px, row D6, colour D4 (−1: an outline)
draw_shape:
        moveq   #0,d5                           ; the cell in the shape
.cell:  btst    #15,d0
        beq.s   .next
        movem.l d0/d5-d6,-(sp)
        move.w  d5,d1
        lsr.w   #2,d1
        add.w   d6,d1                           ; its row
        and.w   #3,d5
        add.w   px,d5
        move.w  d5,d0                           ; its column
        cmp.w   #2,d1
        blt.s   .hidden
        bsr     block
.hidden:
        movem.l (sp)+,d0/d5-d6
.next:  add.w   d0,d0
        addq.w  #1,d5
        cmp.w   #16,d5
        blo.s   .cell
        rts

; A block at column D0, row D1 (from the top, the hidden ones counted), colour D4 (1–8; −1 an outline)
block:  movem.l d0-d7,-(sp)
        mulu.w  #CELL,d0
        add.l   #WELL_X,d0
        subq.w  #2,d1
        mulu.w  #CELL,d1
        add.l   #WELL_Y,d1
        move.l  d0,d6
        move.l  d1,d7
        tst.w   d4
        bpl.s   .gem
        move.l  d6,d1                           ; an outline
        move.l  d7,d2
        moveq   #CELL-1,d3
        moveq   #CELL-1,d4
        moveq   #C_GHOST,d5
        rom     ROM_GFXFRAME
        bra.s   .done
.gem:   subq.w  #1,d4                           ; its three colours
        mulu.w  #3,d4
        lea     colours,a0
        add.w   d4,a0
        move.l  d6,d1                           ; its dark edge …
        move.l  d7,d2
        moveq   #CELL-1,d3
        moveq   #CELL-1,d4
        moveq   #0,d5
        move.b  2(a0),d5
        rom     ROM_GFXFILL
        moveq   #CELL-2,d3                      ; … its light one …
        moveq   #CELL-2,d4
        move.b  1(a0),d5
        rom     ROM_GFXFILL
        addq.l  #1,d1                           ; … itself …
        addq.l  #1,d2
        moveq   #CELL-3,d3
        moveq   #CELL-3,d4
        move.b  (a0),d5
        rom     ROM_GFXFILL
        addq.l  #2,d1                           ; … and a glint
        addq.l  #2,d2
        moveq   #2,d3
        moveq   #1,d4
        move.l  #C_WHITE,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7
        rts

; At the right: what comes next, the score, the rows, the level, the best; the keys
draw_panel:
        lea     txt_next,a0
        move.l  #PANEL_X,d1
        moveq   #PAD+2,d2
        move.l  #C_DIMTEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.w  next,d0                         ; the next piece, small, in a box
        lsl.w   #3,d0
        lea     shapes,a0
        move.w  (a0,d0.w),d0
        move.w  next,d4
        addq.w  #1,d4
        moveq   #0,d5
.cell:  btst    #15,d0
        beq.s   .nextc
        movem.l d0/d4-d5,-(sp)
        move.w  d5,d2
        lsr.w   #2,d2
        and.w   #3,d5
        move.l  #PANEL_X+4,d1
        mulu.w  #CELL,d5
        add.l   d5,d1
        mulu.w  #CELL,d2
        add.l   #PAD+18,d2
        bsr     small_block
        movem.l (sp)+,d0/d4-d5
.nextc: add.w   d0,d0
        addq.w  #1,d5
        cmp.w   #16,d5
        blo.s   .cell
        moveq   #PAD+76,d7                      ; the numbers, each under its name
        lea     txt_score,a0
        move.l  score,d0
        bsr     stat
        lea     txt_lines,a0
        moveq   #0,d0
        move.w  lines,d0
        bsr     stat
        lea     txt_level,a0
        moveq   #0,d0
        move.w  level,d0
        addq.l  #1,d0
        bsr     stat
        lea     txt_best,a0
        move.l  keep+K_BEST,d0
        bsr     stat
        lea     txt_keys1,a0                    ; the keys, dim
        move.l  #PANEL_X,d1
        move.l  #H-PAD-38,d2
        move.l  #C_DIMTEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_keys2,a0
        add.l   #12,d2
        rom     ROM_GFXTEXT
        lea     txt_keys3,a0
        add.l   #12,d2
        rom     ROM_GFXTEXT
        rts

; Its name A0 and the number D0 at y D7 (D7 moved on)
stat:   move.l  d0,-(sp)
        move.l  #PANEL_X,d1
        move.l  d7,d2
        move.l  #C_DIMTEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d0
        lea     line_buf,a1
        bsr     put_num
        lea     line_buf,a0
        move.l  #PANEL_X,d1
        move.l  d7,d2
        add.l   #12,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        add.l   #32,d7
        rts

; A block of colour D4 at D1, D2 (the next piece's)
small_block:
        movem.l d0-d5/a0,-(sp)
        subq.w  #1,d4
        mulu.w  #3,d4
        lea     colours,a0
        add.w   d4,a0
        moveq   #CELL-1,d3
        moveq   #CELL-1,d4
        moveq   #0,d5
        move.b  2(a0),d5
        rom     ROM_GFXFILL
        moveq   #CELL-2,d3
        moveq   #CELL-2,d4
        move.b  1(a0),d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #CELL-3,d3
        moveq   #CELL-3,d4
        move.b  (a0),d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d5/a0
        rts

; Over the well: paused, or the end
draw_banner:
        lea     txt_paused,a0
        lea     txt_paused2,a1
        cmp.w   #S_PAUSED,state
        beq.s   .show
        cmp.w   #S_OVER,state
        bne     .done
        lea     txt_over,a0
        lea     txt_over2,a1
        tst.w   new_best
        beq.s   .show
        lea     txt_newbest,a1
.show:  movem.l a0-a1,-(sp)
        moveq   #WELL_X,d1
        move.l  #WELL_Y+(WELL_H/2)-22,d2
        move.l  #WELL_W,d3
        moveq   #40,d4
        moveq   #C_FRAME,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,a0-a1
        move.l  a1,-(sp)
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  #WELL_W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        addq.l  #WELL_X,d1
        move.l  #WELL_Y+(WELL_H/2)-16,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #WELL_W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        addq.l  #WELL_X,d1
        move.l  #WELL_Y+(WELL_H/2),d2
        move.l  #C_WHITE,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; ── Sounds ──────────────────────────────────────────────────────────────────

sound_move:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #79<<16,d2
        moveq   #12,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_turn:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_SQUARE,d1
        move.l  #84<<16,d2
        moveq   #14,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_land:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_NOISE,d1
        move.l  #60<<16,d2
        moveq   #16,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_rows:
        movem.l d0-d3/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_SINE,d1
        move.l  #76<<16,d2
        moveq   #24,d3
        bsr     blip
        move.l  #400<<16,AUD_DECAY(a0)
        moveq   #29,d0
        move.l  #83<<16,d2
        bsr     blip
        move.l  #400<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_comet:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_NOISE,d1
        move.l  #48<<16,d2
        moveq   #28,d3
        bsr     blip
        move.l  #700<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_level:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_PULSE,d1
        move.l  #88<<16,d2
        moveq   #22,d3
        bsr     blip
        move.l  #300<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_over:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_SAW,d1
        move.l  #40<<16,d2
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

        data

; Each piece's four turns: 16 bits, rows of four from the top (the comet one block)
shapes: dc.w    $0F00,$2222,$00F0,$4444         ; the long one
        dc.w    $0660,$0660,$0660,$0660         ; the square
        dc.w    $4E00,$4640,$0E40,$4C40
        dc.w    $6C00,$4620,$06C0,$8C40
        dc.w    $C600,$2640,$0C60,$4C80
        dc.w    $8E00,$6440,$0E20,$44C0
        dc.w    $2E00,$4460,$0E80,$C440
        dc.w    $0400,$0400,$0400,$0400         ; the comet

; Pushed aside when turned against a wall or a block: tried in this order
kicks:  dc.b    0,-1,1,-2,2,99
        even

; Each piece's colours: itself, its light edge, its dark one (the colour cube's numbers)
colours:
        dc.b    100,165,89                      ; cyan
        dc.b    246,253,176                     ; gold
        dc.b    175,215,108                     ; violet
        dc.b    127,193,86                      ; green
        dc.b    232,243,136                     ; red
        dc.b    120,190,78                      ; blue
        dc.b    236,248,171                     ; orange
        dc.b    2,2,185                         ; the comet: white
        dc.b    2,2,2                           ; (a row flaring)
        even

; The frames a row takes to fall, by level
speeds: dc.b    48,40,33,27,22,18,15,12,10,8,7,6,5,5,4,4,3,3,2,2,1
        even

; A few stars in the space round the well: x.w, y.w, −1 after
stars:  dc.w    170,20, 200,44, 250,30, 280,70, 160,120, 230,150, 275,190, 190,230
        dc.w    260,250, 215,265, 4,40, 3,200, -1

title:          dc.b    "Stardust",0
txt_next:       dc.b    "NEXT",0
txt_score:      dc.b    "SCORE",0
txt_lines:      dc.b    "ROWS",0
txt_level:      dc.b    "LEVEL",0
txt_best:       dc.b    "BEST",0
txt_keys1:      dc.b    "Left Right  Up turns",0
txt_keys2:      dc.b    "Down faster  Space drops",0
txt_keys3:      dc.b    "P pauses",0
txt_paused:     dc.b    "Paused",0
txt_paused2:    dc.b    "P or Return: on",0
txt_over:       dc.b    "The well is full",0
txt_over2:      dc.b    "N: another game",0
txt_newbest:    dc.b    "Best yet! N: again",0
        even
icon_pic:       incbin  "stardust_icon.bin"

        bss

K_BEST          equ     4                       ; in the keep block (no file before): the best score

keep:           ds.b    APP_KEEPSIZE
seed:           ds.l    1
score:          ds.l    1
lines:          ds.w    1
level:          ds.w    1
state:          ds.w    1
piece:          ds.w    1
next:           ds.w    1
rot:            ds.w    1
px:             ds.w    1
py:             ds.w    1
fall_t:         ds.w    1
flash_t:        ds.w    1
cleared:        ds.w    1
land_row:       ds.w    1
bag_n:          ds.w    1
since_comet:    ds.w    1
new_best:       ds.w    1
changed:        ds.w    1
held_left:      ds.w    1
held_right:     ds.w    1
bag:            ds.b    8
well:           ds.b    COLS*ROWS
flaring:        ds.b    ROWS
num_buf:        ds.b    16
line_buf:       ds.b    32
        even
